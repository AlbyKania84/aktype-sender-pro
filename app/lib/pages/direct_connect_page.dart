import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/neon/neon.dart';
import 'package:localsend_app/pages/home_page.dart';
import 'package:localsend_app/pages/home_page_controller.dart';
import 'package:localsend_app/provider/direct_connection_provider.dart';
import 'package:localsend_app/util/native/channel/android_channel.dart' as android_channel;
import 'package:localsend_app/util/native/platform_check.dart';
import 'package:localsend_app/util/ui/snackbar.dart';
import 'package:localsend_app/widget/responsive_list_view.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';
import 'package:url_launcher/url_launcher.dart';

/// Connects devices over the hotspot of a phone, for networks that keep devices apart and for places without Wi-Fi.
class DirectConnectPage extends StatelessWidget {
  const DirectConnectPage();

  @override
  Widget build(BuildContext context) {
    final canHost = checkPlatform([TargetPlatform.android]);
    final state = context.ref.watch(directConnectionProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(t.directConnectPage.title),
      ),
      body: ResponsiveListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        children: [
          Text(t.directConnectPage.description, style: const TextStyle(color: Neon.muted)),
          const SizedBox(height: 24),
          if (canHost) ...[
            if (state.hotspot != null) _HotspotCard(state.hotspot!) else _StartCard(state),
            const SizedBox(height: 28),
          ],
          Text(canHost ? t.directConnectPage.join.title : t.directConnectPage.join.titleDesktop, style: Neon.title(20)),
          const SizedBox(height: 12),
          _Step(1, t.directConnectPage.join.step1),
          _Step(2, t.directConnectPage.join.step2),
          _Step(3, t.directConnectPage.join.step3),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (checkPlatform([TargetPlatform.windows]))
                OutlinedButton.icon(
                  onPressed: () async => launchUrl(Uri.parse('ms-settings:network-wifi')),
                  icon: const Icon(Icons.wifi),
                  label: Text(t.directConnectPage.openWifi),
                ),
              FilledButton.icon(
                onPressed: () async {
                  final ref = context.ref;
                  context.popUntilRoot();
                  ref.redux(homePageControllerProvider).dispatch(ChangeTabAction(HomeTab.send));
                  await ref.notifier(directConnectionProvider).search();
                },
                icon: const Icon(Icons.radar),
                label: Text(t.sendTab.scan),
              ),
            ],
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }
}

class _StartCard extends StatelessWidget {
  final DirectConnectionState state;

  const _StartCard(this.state);

  @override
  Widget build(BuildContext context) {
    return _Panel(
      children: [
        Text(t.directConnectPage.host.title, style: Neon.title(20)),
        const SizedBox(height: 6),
        Text(t.directConnectPage.host.description, style: const TextStyle(color: Neon.muted)),
        if (state.error != null) ...[
          const SizedBox(height: 14),
          Text(
            switch (state.error!) {
              HotspotError.permission => t.directConnectPage.host.errorPermission,
              HotspotError.failed => t.directConnectPage.host.errorFailed,
            },
            style: const TextStyle(color: Neon.amber),
          ),
        ],
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: state.starting ? null : () async => context.ref.notifier(directConnectionProvider).startHotspot(),
          icon: const Icon(Icons.wifi_tethering),
          label: Text(state.starting ? t.directConnectPage.host.starting : t.directConnectPage.host.start),
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: () async => android_channel.openHotspotSettingsAndroid(),
          child: Text(t.directConnectPage.host.openSettings),
        ),
      ],
    );
  }
}

class _HotspotCard extends StatelessWidget {
  final Hotspot hotspot;

  const _HotspotCard(this.hotspot);

  @override
  Widget build(BuildContext context) {
    return _Panel(
      children: [
        Text(t.directConnectPage.host.running, style: Neon.title(20, color: Neon.cyan)),
        const SizedBox(height: 6),
        Text(t.directConnectPage.host.scanCode, style: const TextStyle(color: Neon.muted)),
        const SizedBox(height: 18),
        Center(
          // Many cameras only read a dark code on a light ground.
          child: Container(
            width: 220,
            height: 220,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: PrettyQrView.data(
              errorCorrectLevel: QrErrorCorrectLevel.M,
              data: hotspot.qrData,
              decoration: const PrettyQrDecoration(
                shape: PrettyQrSmoothSymbol(roundFactor: 0, color: Neon.ground),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        _Credential(label: t.directConnectPage.host.network, value: hotspot.ssid),
        _Credential(label: t.directConnectPage.host.password, value: hotspot.password),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () async => context.ref.notifier(directConnectionProvider).stopHotspot(),
          icon: const Icon(Icons.portable_wifi_off),
          label: Text(t.directConnectPage.host.stop),
        ),
      ],
    );
  }
}

class _Credential extends StatelessWidget {
  final String label;
  final String value;

  const _Credential({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: Neon.muted, fontSize: 13)),
              SelectableText(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        IconButton(
          tooltip: t.general.copy,
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: value));
            if (context.mounted) {
              context.showSnackBar(t.general.copiedToClipboard);
            }
          },
          icon: const Icon(Icons.copy),
        ),
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  final List<Widget> children;

  const _Panel({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Neon.panel,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _Step extends StatelessWidget {
  final int number;
  final String text;

  const _Step(this.number, this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 26,
            child: Text('$number', style: Neon.title(17, color: Neon.cyan)),
          ),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
