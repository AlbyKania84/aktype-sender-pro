import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:localsend_app/provider/animation_provider.dart';
import 'package:refena_flutter/refena_flutter.dart';

const _tau = pi * 2;

double _clamp01(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);

double neonEaseOut(double v) => 1 - pow(1 - _clamp01(v), 3).toDouble();

/// A fixed pseudo random number in 0..1, so that every frame draws the same particles.
double neonSeed(int i) {
  final s = sin(i * 127.1 + 3.7) * 43758.5;
  return s - s.floorToDouble();
}

/// Glowing particles that are drawn in one batch.
class NeonDots {
  static ui.Image? _sprite;

  final _transforms = <double>[];
  final _colors = <int>[];

  static ui.Image get _image {
    return _sprite ??= () {
      final recorder = ui.PictureRecorder();
      final paint = Paint()
        ..shader = ui.Gradient.radial(
          const Offset(32, 32),
          32,
          const [Color(0xFFFFFFFF), Color(0xD0FFFFFF), Color(0x38FFFFFF), Color(0x00FFFFFF)],
          const [0, 0.17, 0.45, 1],
        );
      Canvas(recorder).drawRect(const Rect.fromLTWH(0, 0, 64, 64), paint);
      return recorder.endRecording().toImageSync(64, 64);
    }();
  }

  void add(double x, double y, double radius, Color color, double opacity) {
    if (opacity <= 0.01 || radius <= 0) {
      return;
    }
    _put(x, y, radius, color, opacity);
    // the white core
    _put(x, y, radius * 0.38, Colors.white, opacity);
  }

  void _put(double x, double y, double radius, Color color, double opacity) {
    _transforms.addAll([radius / 32, 0, x - radius, y - radius]);
    _colors.add(color.withValues(alpha: _clamp01(opacity)).toARGB32());
  }

  void flush(Canvas canvas) {
    if (_colors.isEmpty) {
      return;
    }
    final rects = Float32List(_colors.length * 4);
    for (var i = 0; i < _colors.length; i++) {
      rects[i * 4 + 2] = 64;
      rects[i * 4 + 3] = 64;
    }
    canvas.drawRawAtlas(
      _image,
      Float32List.fromList(_transforms),
      rects,
      Int32List.fromList(_colors),
      BlendMode.modulate,
      null,
      Paint()..blendMode = BlendMode.plus,
    );
    _transforms.clear();
    _colors.clear();
  }
}

/// Whether scenes may move: not if animations are off in the app or in the system.
bool neonAnimates(BuildContext context) => context.watch(animationProvider) && !MediaQuery.disableAnimationsOf(context);

/// Calls [paint] on every frame with the seconds since the first one.
/// Draws one still frame at [stillAt] if animations are off in the app or in the system.
class NeonCanvas extends StatefulWidget {
  final void Function(Canvas canvas, Size size, double seconds) paint;
  final double stillAt;

  const NeonCanvas({required this.paint, this.stillAt = 9, super.key});

  @override
  State<NeonCanvas> createState() => _NeonCanvasState();
}

class _NeonCanvasState extends State<NeonCanvas> with SingleTickerProviderStateMixin {
  final _seconds = ValueNotifier<double>(0);
  late final Ticker _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) => _seconds.value = elapsed.inMicroseconds / 1000000);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _seconds.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final animate = neonAnimates(context);
    if (animate && !_ticker.isActive) {
      _ticker.start(); // ignore: discarded_futures
    } else if (!animate && _ticker.isActive) {
      _ticker.stop();
    }
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _NeonPainter(widget.paint, _seconds, animate ? null : widget.stillAt),
      ),
    );
  }
}

class _NeonPainter extends CustomPainter {
  final void Function(Canvas canvas, Size size, double seconds) draw;
  final ValueNotifier<double> seconds;
  final double? still;

  _NeonPainter(this.draw, this.seconds, this.still) : super(repaint: seconds);

  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size, still ?? seconds.value);

  @override
  bool shouldRepaint(_NeonPainter oldDelegate) => true;
}

/// Slowly rising dust behind every scene.
void paintNeonDust(Canvas canvas, Size size, double t, Color color) {
  final dots = NeonDots();
  for (var i = 0; i < 40; i++) {
    final y = (neonSeed(i + 300) - t * 0.008 * (1 + neonSeed(i))) % 1;
    dots.add(
      neonSeed(i + 200) * size.width,
      y * size.height,
      1.2 + neonSeed(i + 400) * 2.4,
      i % 4 == 0 ? color : const Color(0xFF8F8BFF),
      0.2 + 0.3 * pow(sin(t + i), 2),
    );
  }
  dots.flush(canvas);
}

/// A radar with a rotating sweep. [radii] may form an ellipse.
void paintNeonRadar(Canvas canvas, Offset center, Size radii, Color color, double t, {double opacity = 1}) {
  final r = radii.width;
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.scale(1, radii.height / r);
  final angle = (t * 0.9) % _tau;

  canvas.save();
  canvas.rotate(angle);
  canvas.drawCircle(
    Offset.zero,
    r,
    Paint()
      ..shader = ui.Gradient.sweep(
        Offset.zero,
        [color.withValues(alpha: 0), color.withValues(alpha: 0), color.withValues(alpha: 0.3 * opacity)],
        const [0, 0.72, 1],
      ),
  );
  canvas.restore();

  final stroke = Paint()..style = PaintingStyle.stroke;
  for (final f in const [0.36, 0.68, 1.0]) {
    canvas.drawCircle(
      Offset.zero,
      r * f,
      stroke
        ..strokeWidth = 1
        ..color = color.withValues(alpha: 0.2 * opacity),
    );
  }
  for (var i = 0; i < 72; i++) {
    final a = i / 72 * _tau;
    final behind = (angle - a) % _tau;
    final o = 0.16 + 0.84 * max(0, 1 - behind / 1.7);
    final direction = Offset(cos(a), sin(a));
    canvas.drawLine(
      direction * (r + 5),
      direction * (r + (i % 6 == 0 ? 16 : 10)),
      stroke
        ..strokeWidth = 1.4
        ..color = color.withValues(alpha: o * opacity),
    );
  }
  for (var i = 0; i < 3; i++) {
    final u = (t * 0.28 + i / 3) % 1;
    canvas.drawCircle(
      Offset.zero,
      r * (0.2 + u * 0.8),
      stroke
        ..strokeWidth = 2
        ..color = color.withValues(alpha: (1 - u) * 0.5 * opacity),
    );
  }
  canvas.restore();
}

/// Dots that travel from [a] to [b] while nothing is being sent.
void paintNeonIdleLink(Canvas canvas, Offset a, Offset b, Color color, double t, int index) {
  final dots = NeonDots();
  for (var i = 0; i < 4; i++) {
    final u = (t * 0.22 + i / 4 + index * 0.13) % 1;
    final p = Offset.lerp(a, b, u)!;
    dots.add(p.dx, p.dy, 5, color, sin(u * pi) * 0.75);
  }
  dots.flush(canvas);
}

/// Three twisted strands of light from [a] to [b] that are lit up to [progress].
/// A [progress] of zero means that the other side has not answered yet.
void paintNeonHelix(
  Canvas canvas, {
  required Offset a,
  required Offset b,
  required Color from,
  required Color to,
  required double progress,
  required double amplitude,
  required double t,
}) {
  final delta = b - a;
  final length = max(1.0, delta.distance);
  final normal = Offset(-delta.dy, delta.dx) / length;
  final turns = length / 210;
  (Offset, double) at(double u, double phase) {
    final envelope = pow(max(0, sin(pi * _clamp01(u))), 0.75) * amplitude;
    final angle = u * turns * _tau - t * 2.1 + phase;
    return (a + delta * u + normal * (sin(angle) * envelope), cos(angle));
  }

  final steps = min(84, 24 + length ~/ 7);
  final glow = Paint()
    ..blendMode = BlendMode.plus
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 11;
  final line = Paint()
    ..blendMode = BlendMode.plus
    ..strokeCap = StrokeCap.round;
  for (var s = 0; s < 3; s++) {
    var last = at(0, s * _tau / 3).$1;
    for (var i = 1; i <= steps; i++) {
      final u = i / steps;
      final (point, depth) = at(u, s * _tau / 3);
      final z = (depth + 1) / 2;
      final lit = progress > 0 && u <= progress;
      final color = Color.lerp(from, to, u)!;
      final o = lit ? 0.3 + 0.7 * z : 0.12 + 0.1 * z;
      if (lit) {
        canvas.drawLine(last, point, glow..color = color.withValues(alpha: 0.13 * o));
      }
      canvas.drawLine(
        last,
        point,
        line
          ..color = color.withValues(alpha: o)
          ..strokeWidth = lit ? 1.2 + 1.6 * z : 1,
      );
      last = point;
    }
  }

  final dots = NeonDots();
  if (progress <= 0) {
    final u = (t * 0.5) % 1;
    final p = Offset.lerp(a, b, u)!;
    dots.add(p.dx, p.dy, 16, to, sin(u * pi));
  } else {
    for (var i = 0; i < (amplitude > 60 ? 54 : 22); i++) {
      final u = (neonSeed(i) + t * (0.16 + neonSeed(i + 90) * 0.2)) % 1;
      if (u > progress) {
        continue;
      }
      final p = at(u, neonSeed(i + 40) * _tau).$1;
      dots.add(p.dx, p.dy, 3 + neonSeed(i + 7) * 7, u < 0.5 ? from : to, 0.85);
    }
    if (progress < 1) {
      for (var s = 0; s < 3; s++) {
        final p = at(progress, s * _tau / 3).$1;
        dots.add(p.dx, p.dy, 20, to, 0.9);
      }
    }
  }
  dots.flush(canvas);
}

/// Sparks and rings that fly out of [center]. [t] is the time since the transfer finished.
void paintNeonBurst(Canvas canvas, Offset center, double radius, Color color, Color second, double t) {
  final e = neonEaseOut(t / 1.6);
  final dots = NeonDots();
  for (var i = 0; i < 80; i++) {
    final a = neonSeed(i) * _tau + t * 0.06;
    final r = radius * (0.5 + e * (0.3 + neonSeed(i + 20) * 1.5));
    dots.add(
      center.dx + cos(a) * r,
      center.dy + sin(a) * r,
      3 + neonSeed(i + 50) * 7,
      i % 3 == 0 ? second : color,
      0.25 + 0.75 * (1 - e) + 0.2 * sin(t * 2 + i),
    );
  }
  dots.flush(canvas);
  final stroke = Paint()
    ..style = PaintingStyle.stroke
    ..blendMode = BlendMode.plus;
  for (var i = 0; i < 3; i++) {
    final u = t / 1.4 - i * 0.16;
    if (u > 0 && u < 1) {
      canvas.drawCircle(
        center,
        radius * (0.5 + u * 2),
        stroke
          ..strokeWidth = 5 * (1 - u) + 1
          ..color = Color.lerp(color, second, i / 2)!.withValues(alpha: 1 - u),
      );
    }
  }
  for (var i = 0; i < 2; i++) {
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * (1.02 + i * 0.34)),
      t * 0.4 * (i == 0 ? 1 : -1),
      _tau * 0.82,
      false,
      stroke
        ..strokeWidth = 1.5
        ..color = (i == 0 ? color : second).withValues(alpha: 0.28 + 0.12 * sin(t * 1.6 + i)),
    );
  }
}
