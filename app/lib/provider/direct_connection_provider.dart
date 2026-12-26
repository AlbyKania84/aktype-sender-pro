import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:localsend_app/provider/device_info_provider.dart';
import 'package:localsend_app/provider/local_ip_provider.dart';
import 'package:localsend_app/provider/network/nearby_devices_provider.dart';
import 'package:localsend_app/provider/network/scan_facade.dart';
import 'package:localsend_app/util/native/channel/android_channel.dart' as android_channel;
import 'package:localsend_app/util/native/platform_check.dart';
import 'package:localsend_isolates/isolate.dart';
import 'package:logging/logging.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:refena_flutter/refena_flutter.dart';

final _logger = Logger('DirectConnection');

/// An interface needs a moment until it has an address.
const _settleTime = Duration(milliseconds: 1500);

/// The Wi-Fi of this phone, which other devices can join.
class Hotspot {
  final String ssid;
  final String password;

  const Hotspot({required this.ssid, required this.password});

  /// The text of a QR code that phones offer to join.
  String get qrData => 'WIFI:T:WPA;S:${_escape(ssid)};P:${_escape(password)};;';

  static String _escape(String s) => s.replaceAllMapped(RegExp(r'[\\;,":]'), (m) => '\\${m[0]}');
}

enum HotspotError { permission, failed }

class DirectConnectionState {
  final Hotspot? hotspot;
  final bool starting;
  final HotspotError? error;

  const DirectConnectionState({this.hotspot, this.starting = false, this.error});
}

/// Connects devices without a router: this phone opens a hotspot, or this device joins the one of another phone.
final directConnectionProvider = NotifierProvider<DirectConnectionService, DirectConnectionState>((ref) {
  return DirectConnectionService();
});

class DirectConnectionService extends Notifier<DirectConnectionState> {
  Timer? _refreshTimer;
  bool _networkChanged = false;
  List<String> _knownIps = [];

  @override
  DirectConnectionState init() => const DirectConnectionState();

  /// Follows the network of an Android phone. Other platforms have nothing to follow.
  Future<void> listen() async {
    if (!checkPlatform([TargetPlatform.android])) {
      return;
    }
    await ref.redux(localIpProvider).dispatchAsync(FetchLocalIpAction());
    _knownIps = ref.read(localIpProvider).localIps;
    android_channel.listenToDirectConnectionAndroid(
      onNetworkChanged: (rebound) => _scheduleRefresh(force: rebound),
      onHotspotStopped: () {
        state = const DirectConnectionState();
        _scheduleRefresh(force: true);
      },
    );
  }

  Future<void> startHotspot() async {
    if (state.starting) {
      return;
    }
    state = const DirectConnectionState(starting: true);

    // Up to Android 12, a hotspot needs the location permission.
    final permission = (ref.read(deviceInfoProvider).androidSdkInt ?? 0) >= 33 ? Permission.nearbyWifiDevices : Permission.location;
    try {
      if (!await permission.request().isGranted) {
        state = const DirectConnectionState(error: HotspotError.permission);
        return;
      }
      state = DirectConnectionState(hotspot: await android_channel.startHotspotAndroid());
      _scheduleRefresh(force: true);
    } catch (e) {
      _logger.warning('Starting the hotspot failed', e);
      state = const DirectConnectionState(error: HotspotError.failed);
    }
  }

  Future<void> stopHotspot() async {
    await android_channel.stopHotspotAndroid();
    state = const DirectConnectionState();
    _scheduleRefresh(force: true);
  }

  /// Several events arrive while the network changes. Only the last one leads to a new search.
  void _scheduleRefresh({required bool force}) {
    _networkChanged |= force;
    _refreshTimer?.cancel();
    _refreshTimer = Timer(_settleTime, () async {
      final force = _networkChanged;
      _networkChanged = false;
      await search(force: force);
    });
  }

  /// Searches for devices on the current network.
  /// Without [force], nothing happens if this device still has the same addresses.
  Future<void> search({bool force = true}) async {
    await ref.redux(localIpProvider).dispatchAsync(FetchLocalIpAction());
    final ips = ref.read(localIpProvider).localIps;
    if (!force && const SetEquality<String>().equals(ips.toSet(), _knownIps.toSet())) {
      return;
    }
    _knownIps = ips;

    // The multicast sockets still belong to the interfaces of the old network.
    ref.redux(parentIsolateProvider).dispatch(IsolateDiscoveryRestartAction());
    ref.redux(nearbyDevicesProvider).dispatch(ClearFoundDevicesAction());
    await ref.global.dispatchAsync(StartSmartScan());
  }
}
