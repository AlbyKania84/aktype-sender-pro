import 'dart:math';

import 'package:collection/collection.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:localsend_app/config/theme.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/cross_file.dart';
import 'package:localsend_app/model/send_mode.dart';
import 'package:localsend_app/neon/aktype_logo.dart';
import 'package:localsend_app/neon/neon.dart';
import 'package:localsend_app/neon/neon_fx.dart';
import 'package:localsend_app/pages/device_details_page.dart';
import 'package:localsend_app/pages/direct_connect_page.dart';
import 'package:localsend_app/pages/selected_files_page.dart';
import 'package:localsend_app/pages/tabs/send_tab_vm.dart';
import 'package:localsend_app/pages/troubleshoot_page.dart';
import 'package:localsend_app/provider/animation_provider.dart';
import 'package:localsend_app/provider/device_info_provider.dart';
import 'package:localsend_app/provider/file_transfer_provider.dart';
import 'package:localsend_app/provider/network/nearby_devices_provider.dart';
import 'package:localsend_app/provider/network/scan_facade.dart';
import 'package:localsend_app/provider/network/send_provider.dart';
import 'package:localsend_app/provider/selection/selected_sending_files_provider.dart';
import 'package:localsend_app/provider/settings_provider.dart';
import 'package:localsend_app/util/device_type_ext.dart';
import 'package:localsend_app/util/favorites.dart';
import 'package:localsend_app/util/native/file_picker.dart';
import 'package:localsend_app/util/native/platform_check.dart';
import 'package:localsend_app/widget/custom_icon_button.dart';
import 'package:localsend_app/widget/dialogs/add_file_dialog.dart';
import 'package:localsend_app/widget/dialogs/send_mode_help_dialog.dart';
import 'package:localsend_app/widget/file_thumbnail.dart';
import 'package:localsend_app/widget/list_tile/device_list_tile.dart';
import 'package:localsend_app/widget/list_tile/device_placeholder_list_tile.dart';
import 'package:localsend_app/widget/responsive_list_view.dart';
import 'package:localsend_app/widget/rotating_widget.dart';
import 'package:localsend_app/widget/tv_focus_ring.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:localsend_isolates/model/session_status.dart';
import 'package:localsend_isolates/util/file_size_helper.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

const _horizontalPadding = 15.0;
final pickerOptions = FilePickerOption.getOptionsForPlatform();

/// More devices do not fit on the radar without covering each other.
const _maxRadarDevices = 8;

class SendTab extends StatelessWidget {
  const SendTab();

  @override
  Widget build(BuildContext context) {
    return ViewModelBuilder(
      provider: (ref) => sendTabVmProvider,
      init: (context) async => context.global.dispatchAsync(SendTabInitAction(context)), // ignore: discarded_futures
      builder: (context, vm) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final roomForRadar = constraints.maxHeight >= 520 && MediaQuery.textScalerOf(context).scale(10) <= 13;
            if (!roomForRadar || vm.nearbyDevices.length > _maxRadarDevices) {
              return _SendTabList(vm);
            }
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Header(vm),
                    Expanded(child: _Radar(vm)),
                    _SelectionTray(vm.selectedFiles),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// The devices as a list, for small windows, large text and many devices.
class _SendTabList extends StatelessWidget {
  final SendTabVm vm;

  const _SendTabList(this.vm);

  @override
  Widget build(BuildContext context) {
    return ResponsiveListView(
      padding: EdgeInsets.zero,
      children: [
        _Header(vm),
        _SelectionTray(vm.selectedFiles),
        const SizedBox(height: 10),
        if (vm.nearbyDevices.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 10, left: _horizontalPadding, right: _horizontalPadding),
            child: Opacity(
              opacity: 0.3,
              child: DevicePlaceholderListTile(),
            ),
          ),
        ...vm.nearbyDevices.map((device) {
          final favoriteEntry = vm.favoriteDevices.findDevice(device);
          return Padding(
            padding: const EdgeInsets.only(bottom: 10, left: _horizontalPadding, right: _horizontalPadding),
            child: _DeviceDropTarget(
              device: device,
              builder: (_) => vm.sendMode == SendMode.multiple
                  ? _MultiSendDeviceListTile(
                      device: device,
                      isFavorite: favoriteEntry != null,
                      nameOverride: favoriteEntry?.alias,
                      vm: vm,
                    )
                  : DeviceListTile(
                      device: device,
                      isFavorite: favoriteEntry != null,
                      nameOverride: favoriteEntry?.alias,
                      onDetailsTap: () async => await context.push(() => DeviceDetailsPage(device: device)),
                      onTap: () async => await vm.onTapDevice(context, device),
                    ),
            ),
          );
        }),
        if (vm.nearbyDevices.isEmpty) const _NoDevicesHint(),
        const SizedBox(height: 30),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  final SendTabVm vm;

  const _Header(this.vm);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(_horizontalPadding + 3, 14, 8, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const AktypeMark(),
              const SizedBox(width: 10),
              Expanded(
                child: Text(t.appName, style: Neon.title(17), maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              _ScanButton(
                ips: vm.localIps,
              ),
              Tooltip(
                message: t.sendTab.manualSending,
                child: CustomIconButton(
                  onPressed: () async => vm.onTapAddress(context),
                  child: const Icon(Icons.ads_click),
                ),
              ),
              Tooltip(
                message: t.dialogs.favoriteDialog.title,
                child: CustomIconButton(
                  onPressed: () async => await vm.onTapFavorite(context),
                  child: const Icon(Icons.favorite),
                ),
              ),
              _SendModeButton(
                onSelect: (mode) async => vm.onTapSendMode(context, mode),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(t.sendTab.nearbyDevices, style: Neon.title(28)),
          if (vm.nearbyDevices.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              checkPlatformIsDesktop() ? t.sendTab.radarHintDesktop : t.sendTab.radarHint,
              style: const TextStyle(color: Neon.muted),
            ),
          ],
        ],
      ),
    );
  }
}

class _NoDevicesHint extends StatelessWidget {
  const _NoDevicesHint();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 30),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            t.sendTab.help,
            style: const TextStyle(color: Neon.muted),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            alignment: WrapAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: () async => context.push(() => const DirectConnectPage()),
                icon: const Icon(Icons.wifi_tethering),
                label: Text(t.directConnectPage.title),
              ),
              TextButton(
                onPressed: () async => context.push(() => const TroubleshootPage()),
                child: Text(t.troubleshootPage.title),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// This device in the center and the nearby devices around it. A tap on a device sends the selected files.
class _Radar extends StatelessWidget {
  static const _slotSize = Size(108, 106);
  static const _nodeSize = 58.0;

  final SendTabVm vm;

  const _Radar(this.vm);

  @override
  Widget build(BuildContext context) {
    final ref = context.ref;
    final me = ref.watch(deviceFullInfoProvider);
    final devices = vm.nearbyDevices.toList();
    final sessions = vm.sendMode == SendMode.multiple
        ? [for (final device in devices) _watchSession(ref, device)]
        : List<_DeviceSession?>.filled(devices.length, null);

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final hintHeight = devices.isEmpty ? 130.0 : 0.0;
        final center = Offset(size.width / 2, (size.height - hintHeight) / 2);
        final radiusY = (center.dy - 24).clamp(80.0, 300.0);
        final radiusX = (size.width / 2 - 24).clamp(80.0, 300.0);
        final radii = Size(min(radiusX, radiusY * 1.4), min(radiusY, radiusX * 1.15));
        // The slots must stay inside of the available space.
        final orbit = Size(
          min(radii.width * 0.82, size.width / 2 - _slotSize.width / 2 - 4),
          min(radii.height * 0.8, center.dy - _slotSize.height / 2),
        );
        final positions = [
          for (var i = 0; i < devices.length; i++) center + _direction(i, devices.length).scale(orbit.width, orbit.height),
        ];

        return Stack(
          children: [
            Positioned.fill(
              child: NeonCanvas(
                paint: (canvas, size, t) {
                  paintNeonDust(canvas, size, t, Neon.cyan);
                  paintNeonRadar(canvas, center, radii, Neon.cyan, t);
                  for (final (i, position) in positions.indexed) {
                    final color = Neon.of(devices[i]);
                    final progress = sessions[i]?.progress;
                    if (progress == null) {
                      paintNeonIdleLink(canvas, center, position, color, t, i);
                    } else {
                      paintNeonHelix(canvas, a: center, b: position, from: Neon.cyan, to: color, progress: progress, amplitude: 11, t: t);
                    }
                  }
                },
              ),
            ),
            Positioned.fromRect(
              rect: Rect.fromCenter(center: center.translate(0, 12), width: 130, height: 100),
              child: Column(
                children: [
                  NeonNode(icon: me.deviceType.icon, color: Neon.cyan, size: 68, circle: true),
                  const SizedBox(height: 6),
                  Text(
                    me.alias == '-' ? t.sendTab.thisDevice : me.alias,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, shadows: _textHalo),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            for (final (i, device) in devices.indexed)
              AnimatedPositioned(
                key: ValueKey('${device.ip}-${device.signalingId}'),
                duration: const Duration(milliseconds: 450),
                curve: Curves.easeOutCubic,
                left: positions[i].dx - _slotSize.width / 2,
                // the node, not the slot, sits on the orbit
                top: positions[i].dy - _nodeSize / 2 - 4,
                width: _slotSize.width,
                height: _slotSize.height,
                child: _DeviceDropTarget(
                  device: device,
                  builder: (hovering) => AnimatedScale(
                    scale: hovering ? 1.25 : 1,
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOutCubic,
                    child: _RadarDevice(device: device, session: sessions[i], vm: vm),
                  ),
                ),
              ),
            if (devices.isEmpty)
              const Align(
                alignment: Alignment.bottomCenter,
                child: _NoDevicesHint(),
              ),
          ],
        );
      },
    );
  }

  /// Spreads [count] devices evenly around the center, starting at the top right.
  static Offset _direction(int index, int count) => Offset.fromDirection(-pi / 3.2 + index * 2 * pi / count);
}

/// Files that are dropped on a device are sent to it, see [droppedOnDeviceProvider].
class _DeviceDropTarget extends StatefulWidget {
  final Device device;
  final Widget Function(bool hovering) builder;

  const _DeviceDropTarget({required this.device, required this.builder});

  @override
  State<_DeviceDropTarget> createState() => _DeviceDropTargetState();
}

class _DeviceDropTargetState extends State<_DeviceDropTarget> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    return DropTarget(
      // A page on top of this one does not stop the drop events.
      enable: ModalRoute.of(context)?.isCurrent ?? true,
      onDragEntered: (_) => setState(() => _hovering = true),
      onDragExited: (_) => setState(() => _hovering = false),
      onDragDone: (_) => context.ref.notifier(droppedOnDeviceProvider).setState((_) => widget.device),
      child: widget.builder(_hovering),
    );
  }
}

const _textHalo = [Shadow(color: Neon.ground, blurRadius: 4), Shadow(color: Neon.ground, blurRadius: 10)];

class _RadarDevice extends StatelessWidget {
  final Device device;
  final _DeviceSession? session;
  final SendTabVm vm;

  const _RadarDevice({required this.device, required this.session, required this.vm});

  @override
  Widget build(BuildContext context) {
    final favorite = vm.favoriteDevices.findDevice(device);
    final color = Neon.of(device);
    final progress = session?.progress;
    final info = session?.info ?? (progress == null ? device.deviceModel : '${(progress * 100).floor()}%');
    const shape = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(20)));

    Future<void> openDetails() async => context.push(() => DeviceDetailsPage(device: device));

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        customBorder: shape,
        onTap: () async => vm.sendMode == SendMode.multiple ? vm.onTapDeviceMultiSend(context, device) : vm.onTapDevice(context, device),
        onLongPress: openDetails,
        onSecondaryTap: openDetails,
        child: TvFocusRing(
          shape: shape,
          child: Column(
            children: [
              const SizedBox(height: 4),
              Hero(
                tag: 'device-${device.ip}',
                child: NeonNode(icon: device.deviceType.icon, color: color, size: _Radar._nodeSize),
              ),
              const SizedBox(height: 5),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (favorite != null) ...[
                    Icon(Icons.favorite, size: 12, color: color),
                    const SizedBox(width: 3),
                  ],
                  Flexible(
                    child: Text(
                      favorite?.alias ?? device.alias,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.2, shadows: _textHalo),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              if (info != null)
                Text(
                  info,
                  style: TextStyle(fontSize: 11, height: 1.3, color: progress == null ? Neon.muted : color, shadows: _textHalo),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The selected files, or the ways to select some.
class _SelectionTray extends StatelessWidget {
  final List<CrossFile> files;

  const _SelectionTray(this.files);

  Future<void> _pick(BuildContext context, FilePickerOption option) async {
    await context.ref.global.dispatchAsync(PickFileAction(option: option, context: context));
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(_horizontalPadding, 6, _horizontalPadding, 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Neon.panel,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: files.isEmpty
          ? Row(
              children: [
                for (final option in pickerOptions)
                  Expanded(
                    child: _PickButton(option: option, onTap: () async => _pick(context, option)),
                  ),
              ],
            )
          : Row(
              children: [
                SmartFileThumbnail.fromCrossFile(files.first),
                const SizedBox(width: 12),
                Expanded(
                  child: InkWell(
                    onTap: () async => context.push(() => const SelectedFilesPage()),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.sendTab.selection.files(files: files.length),
                          style: Neon.title(16),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          t.sendTab.selection.size(size: files.fold(0, (prev, curr) => prev + curr.size).asReadableFileSize),
                          style: const TextStyle(color: Neon.muted, fontSize: 13),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  tooltip: t.general.edit,
                  onPressed: () async => context.push(() => const SelectedFilesPage()),
                  icon: const Icon(Icons.edit),
                ),
                IconButton(
                  tooltip: t.general.delete,
                  onPressed: () => context.redux(selectedSendingFilesProvider).dispatch(ClearSelectionAction()),
                  icon: const Icon(Icons.close),
                ),
                IconButton.filled(
                  tooltip: t.general.add,
                  onPressed: () async {
                    if (pickerOptions.length == 1) {
                      // open directly
                      await _pick(context, pickerOptions.first);
                      return;
                    }
                    await AddFileDialog.open(
                      context: context,
                      options: pickerOptions,
                    );
                  },
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
    );
  }
}

class _PickButton extends StatelessWidget {
  final FilePickerOption option;
  final VoidCallback onTap;

  const _PickButton({required this.option, required this.onTap});

  @override
  Widget build(BuildContext context) {
    const shape = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12)));
    return InkWell(
      customBorder: shape,
      onTap: onTap,
      child: TvFocusRing(
        shape: shape,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
          child: Column(
            children: [
              Icon(option.icon, color: Neon.cyan),
              const SizedBox(height: 5),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(option.label, maxLines: 1, style: const TextStyle(fontSize: 12.5)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A button that opens a popup menu to select [T].
/// This is used for the scan button and the send mode button.
class _CircularPopupButton<T> extends StatelessWidget {
  final String tooltip;
  final PopupMenuItemBuilder<T> itemBuilder;
  final PopupMenuItemSelected<T>? onSelected;
  final Widget child;

  const _CircularPopupButton({
    required this.tooltip,
    required this.onSelected,
    required this.itemBuilder,
    required this.child,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return TvFocusRing.around(
      shape: const StadiumBorder(),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9999),
        child: Material(
          type: MaterialType.transparency,
          child: DividerTheme(
            data: DividerThemeData(
              color: Theme.of(context).brightness == Brightness.light ? Colors.teal.shade100 : Colors.grey.shade700,
            ),
            child: PopupMenuButton(
              offset: const Offset(0, 40),
              onSelected: onSelected,
              tooltip: tooltip,
              itemBuilder: itemBuilder,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// The scan button that uses [_CircularPopupButton].
class _ScanButton extends StatelessWidget {
  final List<String> ips;

  const _ScanButton({
    required this.ips,
  });

  @override
  Widget build(BuildContext context) {
    final (scanningFavorites, scanningIps) = context.ref.watch(nearbyDevicesProvider.select((s) => (s.runningFavoriteScan, s.runningIps)));
    final animations = context.ref.watch(animationProvider);

    final spinning = (scanningFavorites || scanningIps.isNotEmpty) && animations;
    final iconColor = !animations && scanningIps.isNotEmpty ? Theme.of(context).colorScheme.warning : null;

    if (ips.length <= StartSmartScan.maxInterfaces) {
      return Tooltip(
        message: t.sendTab.scan,
        child: RotatingWidget(
          duration: const Duration(seconds: 2),
          spinning: spinning,
          reverse: true,
          child: CustomIconButton(
            onPressed: () async {
              context.redux(nearbyDevicesProvider).dispatch(ClearFoundDevicesAction());
              await context.global.dispatchAsync(StartSmartScan());
            },
            child: Icon(Icons.sync, color: iconColor),
          ),
        ),
      );
    }

    return _CircularPopupButton(
      tooltip: t.sendTab.scan,
      onSelected: (ip) async {
        context.redux(nearbyDevicesProvider).dispatch(ClearFoundDevicesAction());
        await context.global.dispatchAsync(StartLegacySubnetScan(subnets: [ip]));
      },
      itemBuilder: (_) {
        return [
          ...ips.map(
            (ip) => PopupMenuItem(
              value: ip,
              padding: const EdgeInsets.only(left: 12, right: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _RotatingSyncIcon(ip),
                  const SizedBox(width: 10),
                  Text(ip),
                ],
              ),
            ),
          ),
        ];
      },
      child: RotatingWidget(
        duration: const Duration(seconds: 2),
        spinning: spinning,
        reverse: true,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(Icons.sync, color: iconColor),
        ),
      ),
    );
  }
}

/// A separate widget, so it gets the latest data from provider.
class _RotatingSyncIcon extends StatelessWidget {
  final String ip;

  const _RotatingSyncIcon(this.ip);

  @override
  Widget build(BuildContext context) {
    final scanningIps = context.ref.watch(nearbyDevicesProvider.select((s) => s.runningIps));
    return RotatingWidget(
      duration: const Duration(seconds: 2),
      spinning: scanningIps.contains(ip),
      reverse: true,
      child: const Icon(Icons.sync),
    );
  }
}

class _SendModeButton extends StatelessWidget {
  final void Function(SendMode mode) onSelect;

  const _SendModeButton({required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return _CircularPopupButton<int>(
      tooltip: t.sendTab.sendMode,
      onSelected: (mode) async {
        switch (mode) {
          case 0:
            onSelect(SendMode.single);
            break;
          case 1:
            onSelect(SendMode.multiple);
            break;
          case 2:
            onSelect(SendMode.link);
            break;
          case -1:
            await showDialog(context: context, builder: (_) => const SendModeHelpDialog());
            break;
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          value: 0,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Consumer(
                builder: (context, ref) {
                  final sendMode = ref.watch(settingsProvider.select((s) => s.sendMode));
                  return Visibility(
                    visible: sendMode == SendMode.single,
                    maintainSize: true,
                    maintainAnimation: true,
                    maintainState: true,
                    child: const Icon(Icons.check_circle),
                  );
                },
              ),
              const SizedBox(width: 10),
              Text(t.sendTab.sendModes.single),
            ],
          ),
        ),
        PopupMenuItem(
          value: 1,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Consumer(
                builder: (context, ref) {
                  final sendMode = ref.watch(settingsProvider.select((s) => s.sendMode));
                  return Visibility(
                    visible: sendMode == SendMode.multiple,
                    maintainSize: true,
                    maintainAnimation: true,
                    maintainState: true,
                    child: const Icon(Icons.check_circle),
                  );
                },
              ),
              const SizedBox(width: 10),
              Text(t.sendTab.sendModes.multiple),
            ],
          ),
        ),
        PopupMenuItem(
          value: 2,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Visibility(
                visible: false,
                maintainSize: true,
                maintainAnimation: true,
                maintainState: true,
                child: Icon(Icons.check_circle),
              ),
              const SizedBox(width: 10),
              Text(t.sendTab.sendModes.link),
            ],
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: -1,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Directionality(
                textDirection: TextDirection.ltr,
                child: Icon(Icons.help),
              ),
              const SizedBox(width: 10),
              Text(t.sendTab.sendModeHelp),
            ],
          ),
        ),
      ],
      child: const Padding(
        padding: EdgeInsets.all(8),
        child: Icon(Icons.settings),
      ),
    );
  }
}

typedef _DeviceSession = ({String? info, double progress});

/// The running or finished transfer to [device], if there is one.
_DeviceSession? _watchSession(WatchableRef ref, Device device) {
  final session = ref.watch(sendProvider).values.firstWhereOrNull((s) => s.target.ip == device.ip);
  if (session == null) {
    return null;
  }
  final files = session.files.values.where((f) => f.token != null);
  final transferNotifier = ref.watch(fileTransferProvider);
  final currBytes = files.fold<int>(
    0,
    (prev, curr) => prev + ((transferNotifier.getProgress(sessionId: session.sessionId, fileId: curr.file.id) * curr.file.size).round()),
  );
  final totalBytes = files.fold<int>(0, (prev, curr) => prev + curr.file.size);
  return (
    info: session.hashedFileCount < session.files.length
        ? t.sendPage.calculatingChecksum(curr: session.hashedFileCount, n: session.files.length)
        : session.status.humanString,
    progress: totalBytes == 0 ? 0 : currBytes / totalBytes,
  );
}

/// An advanced list tile which shows the progress of the file transfer.
class _MultiSendDeviceListTile extends StatelessWidget {
  final Device device;
  final bool isFavorite;
  final String? nameOverride;
  final SendTabVm vm;

  const _MultiSendDeviceListTile({
    required this.device,
    required this.isFavorite,
    required this.nameOverride,
    required this.vm,
  });

  @override
  Widget build(BuildContext context) {
    final session = _watchSession(context.ref, device);
    return DeviceListTile(
      device: device,
      info: session?.info,
      progress: session?.progress,
      isFavorite: isFavorite,
      nameOverride: nameOverride,
      onDetailsTap: () async => await context.push(() => DeviceDetailsPage(device: device)),
      onTap: () async => await vm.onTapDeviceMultiSend(context, device),
    );
  }
}

extension on SessionStatus {
  String? get humanString {
    switch (this) {
      case SessionStatus.waiting:
        return t.sendPage.waiting;
      case SessionStatus.recipientBusy:
        return t.sendPage.busy;
      case SessionStatus.declined:
        return t.sendPage.rejected;
      case SessionStatus.tooManyAttempts:
        return t.sendPage.tooManyAttempts;
      case SessionStatus.sending:
        return null;
      case SessionStatus.finished:
        return t.general.finished;
      case SessionStatus.finishedWithErrors:
        return t.progressPage.total.title.finishedError;
      case SessionStatus.canceledBySender:
        return t.progressPage.total.title.canceledSender;
      case SessionStatus.canceledByReceiver:
        return t.progressPage.total.title.canceledReceiver;
    }
  }
}
