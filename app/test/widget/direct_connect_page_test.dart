import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/pages/direct_connect_page.dart';
import 'package:localsend_app/provider/direct_connection_provider.dart';
import 'package:localsend_app/util/native/channel/android_channel.dart' as android_channel;
import 'package:refena_flutter/refena_flutter.dart';

void main() {
  test('Should escape the special characters of a Wi-Fi code', () {
    const hotspot = Hotspot(ssid: r'a;b,c:d"e\f', password: '12345678');
    expect(hotspot.qrData, r'WIFI:T:WPA;S:a\;b\,c\:d\"e\\f;P:12345678;;');
  });

  test('Should map the calls of the Android channel', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('org.localsend.localsend_app/localsend');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async => {'ssid': 'AndroidShare_1', 'password': 'secret123'});

    final hotspot = await android_channel.startHotspotAndroid();
    expect((hotspot.ssid, hotspot.password), ('AndroidShare_1', 'secret123'));

    final events = <Object>[];
    android_channel.listenToDirectConnectionAndroid(onNetworkChanged: events.add, onHotspotStopped: () => events.add('stopped'));
    for (final call in [const MethodCall('networkChanged', true), const MethodCall('hotspotStopped')]) {
      await messenger.handlePlatformMessage(channel.name, channel.codec.encodeMethodCall(call), (_) {});
    }
    expect(events, [true, 'stopped']);
  });

  testWidgets('Should show the code and the password of the running hotspot', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await _pump(
      tester,
      const DirectConnectionState(
        hotspot: Hotspot(ssid: 'AndroidShare_1', password: 'secret123'),
      ),
    );
    expect(find.text('AndroidShare_1'), findsOneWidget);
    expect(find.text('secret123'), findsOneWidget);
    expect(find.text(t.directConnectPage.host.stop), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Should explain why the hotspot did not start', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await _pump(tester, const DirectConnectionState(error: HotspotError.failed));
    expect(find.text(t.directConnectPage.host.errorFailed), findsOneWidget);
    expect(find.text(t.directConnectPage.host.start), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Should only offer to join a hotspot on a computer', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    await _pump(tester, const DirectConnectionState());
    expect(find.text(t.directConnectPage.host.start), findsNothing);
    expect(find.text(t.directConnectPage.openWifi), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });
}

Future<void> _pump(WidgetTester tester, DirectConnectionState state) async {
  tester.view.physicalSize = const Size(412, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RefenaScope(
      overrides: [directConnectionProvider.overrideWithNotifier((_) => _FakeService(state))],
      child: TranslationProvider(child: const MaterialApp(home: DirectConnectPage())),
    ),
  );
}

class _FakeService extends DirectConnectionService {
  final DirectConnectionState _state;

  _FakeService(this._state);

  @override
  DirectConnectionState init() => _state;
}
