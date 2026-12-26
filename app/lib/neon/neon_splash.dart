import 'package:flutter/material.dart';
import 'package:localsend_app/neon/aktype_logo.dart';
import 'package:localsend_app/neon/neon.dart';
import 'package:localsend_app/neon/neon_fx.dart';

/// Plays the logo animation once over [child] when the app starts. A tap skips it.
class NeonSplash extends StatefulWidget {
  final Widget child;

  const NeonSplash({required this.child, super.key});

  @override
  State<NeonSplash> createState() => _NeonSplashState();
}

class _NeonSplashState extends State<NeonSplash> with SingleTickerProviderStateMixin {
  static const _fadeStart = 0.87;

  late final _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 3300));
  bool _visible = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_visible || _controller.isAnimating) {
      return;
    }
    if (!neonAnimates(context)) {
      _visible = false;
      return;
    }
    // ignore: discarded_futures
    _controller.forward().whenComplete(() {
      if (mounted) {
        setState(() => _visible = false);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _skip() {
    if (_controller.value < _fadeStart) {
      // ignore: discarded_futures
      _controller.forward(from: _fadeStart);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (_visible)
          Positioned.fill(
            child: ExcludeSemantics(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _skip,
                child: FadeTransition(
                  opacity: _controller.drive(Tween(begin: 1.0, end: 0.0).chain(CurveTween(curve: const Interval(_fadeStart, 1)))),
                  child: ColoredBox(
                    color: Neon.ground,
                    child: NeonCanvas(
                      paint: (canvas, size, t) {
                        paintNeonDust(canvas, size, t, Neon.cyan);
                        paintAktypeLogo(canvas, size.center(Offset.zero), (size.shortestSide * 0.72).clamp(0, 420), t);
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
