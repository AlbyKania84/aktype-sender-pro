import 'package:flutter/material.dart';
import 'package:localsend_app/neon/neon.dart';
import 'package:localsend_app/neon/neon_fx.dart';
import 'package:localsend_app/util/device_type_ext.dart';
import 'package:localsend_isolates/model/device.dart';

enum NeonTransferPhase { waiting, sending, finished, failed }

/// This device at the bottom, the other one at the top and the transfer as strands of light between them.
class NeonTransferStage extends StatefulWidget {
  final Device me;
  final Device other;
  final String otherName;
  final NeonTransferPhase phase;

  /// Whether the data flows from [other] to [me].
  final bool receiving;

  /// From 0 to 1.
  final double progress;

  const NeonTransferStage({
    required this.me,
    required this.other,
    required this.otherName,
    required this.phase,
    required this.receiving,
    required this.progress,
    super.key,
  });

  @override
  State<NeonTransferStage> createState() => _NeonTransferStageState();
}

class _NeonTransferStageState extends State<NeonTransferStage> {
  static const _nodeSize = 60.0;

  /// The time of the scene at which the transfer finished.
  double? _finishedAt;

  @override
  Widget build(BuildContext context) {
    final color = Neon.of(widget.other);
    final phase = widget.phase;
    final animates = neonAnimates(context);
    if (phase != NeonTransferPhase.finished) {
      _finishedAt = null;
    }

    return TweenAnimationBuilder<double>(
      tween: Tween(end: widget.progress.clamp(0, 1)),
      duration: const Duration(milliseconds: 300),
      builder: (context, progress, _) {
        return Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: NeonCanvas(
                paint: (canvas, size, t) {
                  final top = Offset(size.width / 2, _nodeSize / 2 + 4);
                  final bottom = Offset(size.width / 2, size.height - _nodeSize / 2 - 26);
                  paintNeonDust(canvas, size, t, color);
                  if (phase == NeonTransferPhase.finished) {
                    _finishedAt ??= t;
                    paintNeonBurst(canvas, size.center(const Offset(0, -10)), 58, color, Neon.cyan, animates ? t - _finishedAt! : 3);
                    return;
                  }
                  paintNeonHelix(
                    canvas,
                    a: widget.receiving ? top : bottom,
                    b: widget.receiving ? bottom : top,
                    from: widget.receiving ? color : Neon.cyan,
                    to: widget.receiving ? Neon.cyan : color,
                    progress: phase == NeonTransferPhase.sending ? progress : 0,
                    amplitude: (size.width * 0.26).clamp(40, 120),
                    t: phase == NeonTransferPhase.failed ? 0 : t,
                  );
                },
              ),
            ),
            Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  children: [
                    const Expanded(child: SizedBox()),
                    Hero(
                      tag: 'device-${widget.other.ip}',
                      child: NeonNode(icon: widget.other.deviceType.icon, color: color, size: _nodeSize),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(start: 14),
                        child: Text(widget.otherName, style: Neon.title(17), maxLines: 2, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  NeonNode(icon: widget.me.deviceType.icon, color: Neon.cyan, size: _nodeSize, circle: true),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 20,
                    child: Text(
                      widget.me.alias,
                      style: const TextStyle(color: Neon.muted, fontSize: 13),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            if (phase == NeonTransferPhase.sending)
              Transform.translate(
                offset: const Offset(0, -10),
                child: DecoratedBox(
                  // keeps the number readable on top of the strands
                  decoration: const BoxDecoration(
                    gradient: RadialGradient(colors: [Color(0xF207060E), Color(0xC807060E), Color(0x0007060E)], stops: [0, 0.55, 1]),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 24),
                    child: Text.rich(
                      TextSpan(
                        text: '${(progress * 100).floor()}',
                        children: [
                          TextSpan(
                            text: '%',
                            style: Neon.title(24, color: Neon.muted),
                          ),
                        ],
                      ),
                      style: Neon.title(54, weight: FontWeight.w700),
                      textScaler: TextScaler.noScaling,
                    ),
                  ),
                ),
              )
            else if (phase == NeonTransferPhase.finished)
              Transform.translate(
                offset: const Offset(0, -10),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 550),
                  curve: Curves.easeOutBack,
                  builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
                  child: NeonNode(icon: Icons.check_rounded, color: color, size: 84, circle: true),
                ),
              ),
          ],
        );
      },
    );
  }
}
