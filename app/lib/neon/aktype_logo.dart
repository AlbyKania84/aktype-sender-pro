import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:localsend_app/neon/neon.dart';
import 'package:localsend_app/neon/neon_fx.dart';

const _tau = pi * 2;

// The logo is drawn in the coordinates of the original 1024 px icon.
final _mark = [
  _path('M512 176L561 262L356.5 616H602L651.5 702H208.5Z'),
  _path('M678 176H776.5L644.5 406L815 702H716.5L546 406Z'),
  _path('M513.5 462L569.5 560H457.5Z'),
];
final _letters = [
  _path('M241 762H264L295.5 845H273L267.5 830.5H236.5L231.5 845H209ZM252 787L243 814H261.5Z'),
  _path('M336 762H357.5V796L384 762H410L378 801L413 845H385.5L357.5 810V845H336Z'),
  _path('M449.5 762H506V780H488V845H466.5V780H449.5Z'),
  _path('M542 762H567.5L582.5 784.5L597.5 762H623L593 804.5V845H571.5V804.5Z'),
  _path(
    'M662 762H697C715 762 725.5 774 725.5 790C725.5 806.5 715 817.5 697 817.5H683.5V845H662ZM683.5 779.5V800H692C699 800 702.5 796 702.5 789.75C702.5 783.5 699 779.5 692 779.5Z',
  ),
  _path('M767.5 762H815V780H789V794H813.5V812H789V827H815V845H767.5Z'),
];
final _outline = _mark.map((p) => p.computeMetrics().first).toList();
const _triangleCenter = Offset(513.5, 527);

/// Parses the absolute M, L, H, V, C and Z commands of an SVG path.
Path _path(String data) {
  final path = Path()..fillType = PathFillType.evenOdd;
  var x = 0.0;
  var y = 0.0;
  for (final match in RegExp('([MLHVCZ])([^MLHVCZ]*)').allMatches(data)) {
    final n = RegExp('[0-9.]+').allMatches(match[2]!).map((m) => double.parse(m[0]!)).toList();
    switch (match[1]) {
      case 'M':
        path.moveTo(x = n[0], y = n[1]);
      case 'L':
        path.lineTo(x = n[0], y = n[1]);
      case 'H':
        path.lineTo(x = n[0], y);
      case 'V':
        path.lineTo(x, y = n[0]);
      case 'C':
        path.cubicTo(n[0], n[1], n[2], n[3], x = n[4], y = n[5]);
      case 'Z':
        path.close();
    }
  }
  return path;
}

class _Particle {
  final Offset target;
  final double angle;
  final double distance;
  final double delay;
  final double radius;
  final Color color;

  const _Particle(this.target, this.angle, this.distance, this.delay, this.radius, this.color);
}

final _particles = [
  for (final (k, count) in const [150, 130, 46].indexed)
    for (var i = 0; i < count; i++)
      _Particle(
        _outline[k].getTangentForOffset(_outline[k].length * i / count)!.position,
        neonSeed(i + k * 500) * _tau,
        520 + neonSeed(i + k * 700) * 420,
        neonSeed(i + k * 900) * 0.55,
        6 + neonSeed(i * 3 + k) * 13,
        k == 2 ? Neon.red : [Neon.cyan, ...Neon.devices][i % 5],
      ),
];

double _clamp01(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);

/// Forms the logo out of particles in about 2.5 seconds and then keeps it glowing.
void paintAktypeLogo(Canvas canvas, Offset center, double width, double t, {bool withText = true}) {
  final k = width / 640;
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.scale(k);
  canvas.translate(-512, withText ? -510 : -439);

  final dots = NeonDots();
  if (t < 2.5) {
    for (final p in _particles) {
      if (t < p.delay) {
        continue;
      }
      final u = neonEaseOut((t - p.delay) / 1.05);
      final angle = p.angle + (1 - u) * 2.6;
      final base = Offset.lerp(const Offset(512, 460), p.target, u)!;
      final opacity = t > 1.7 ? _clamp01((2.5 - t) / 0.8) : _clamp01((t - p.delay) * 4) * 0.95;
      for (var j = 0; j < 3; j++) {
        final a = angle + j * 0.05 * (1 - u);
        final point = base + Offset(cos(a), sin(a)) * ((1 - u) * p.distance * (1 + j * 0.04));
        dots.add(point.dx, point.dy, p.radius * (1 - j * 0.25), p.color, opacity * (1 - j * 0.32));
      }
    }
  }

  final stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round
    ..blendMode = BlendMode.plus;
  for (var i = 0; i < 3; i++) {
    final color = i == 2 ? Neon.red : Neon.cyan;
    final u = neonEaseOut((t - (i == 2 ? 1.25 : 0.55 + i * 0.12)) / (i == 2 ? 0.5 : 1.1));
    if (u <= 0) {
      continue;
    }
    final metric = _outline[i];
    final path = u < 1 ? metric.extractPath(0, metric.length * u) : _mark[i];
    for (final (w, o) in const [(34.0, 0.07), (18.0, 0.13), (8.0, 0.35)]) {
      canvas.drawPath(
        path,
        stroke
          ..strokeWidth = w
          ..color = color.withValues(alpha: o * (0.8 + 0.2 * sin(t * 2.2 + i))),
      );
    }
    if (u < 1) {
      final head = metric.getTangentForOffset(metric.length * u)!.position;
      dots.add(head.dx, head.dy, 58, color, 1);
    }
  }
  dots.flush(canvas);

  final fill = _clamp01((t - 1.5) / 0.5);
  final flicker = t < 2 && sin(t * 61) <= -0.35 ? 0.25 : 1.0;
  if (fill > 0) {
    final white = Paint()..color = Colors.white.withValues(alpha: fill * flicker);
    canvas.drawPath(_mark[0], white);
    canvas.drawPath(_mark[1], white);
  }
  final pop = _clamp01((t - 1.72) / 0.45);
  if (pop > 0) {
    final scale = t > 2.2 ? 1 + 0.045 * max(0, sin(t * 2.4)) : Curves.easeOutBack.transform(pop);
    canvas.save();
    canvas.translate(_triangleCenter.dx, _triangleCenter.dy);
    canvas.scale(scale);
    canvas.translate(-_triangleCenter.dx, -_triangleCenter.dy);
    canvas.drawPath(_mark[2], Paint()..color = Neon.red);
    canvas.restore();
  }

  final shock = _clamp01((t - 1.8) / 0.9);
  if (shock > 0 && shock < 1) {
    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(
        _triangleCenter,
        60 + neonEaseOut(shock) * (420 + i * 90),
        stroke
          ..strokeWidth = 16 * (1 - shock) + 1
          ..color = (i == 0 ? Neon.red : Neon.cyan).withValues(alpha: (1 - shock) * (0.7 - i * 0.18)),
      );
    }
  }

  if (t > 2.3) {
    dots.add(_triangleCenter.dx, _triangleCenter.dy, 150, Neon.red, 0.12 + 0.07 * sin(t * 2.4));
    for (var i = 0; i < 2; i++) {
      final metric = _outline[i];
      for (var j = 0; j < 12; j++) {
        final p = metric.getTangentForOffset(metric.length * ((t * 0.16 + i * 0.4 - j * 0.006) % 1))!.position;
        dots.add(p.dx, p.dy, 20 - j * 1.2, Neon.cyan, 0.75 * (1 - j / 12));
      }
    }
    dots.flush(canvas);
    final shine = ((t - 2.6) % 3.4) / 0.9;
    if (t > 2.6 && shine < 1) {
      final x = 150 + shine * 760;
      final paint = Paint()
        ..shader = ui.Gradient.linear(
          Offset(x - 90, 0),
          Offset(x + 90, 60),
          [Neon.cyan.withValues(alpha: 0), Neon.cyan.withValues(alpha: 0.85), Neon.cyan.withValues(alpha: 0)],
          const [0, 0.5, 1],
        );
      canvas.drawPath(_mark[0], paint);
      canvas.drawPath(_mark[1], paint);
    }
  }

  if (withText) {
    for (final (i, letter) in _letters.indexed) {
      final u = neonEaseOut((t - 1.95 - i * 0.08) / 0.45);
      if (u > 0) {
        canvas.drawPath(
          letter.shift(Offset(0, (1 - u) * 60)),
          Paint()..color = (u < 1 ? Neon.cyan : Colors.white).withValues(alpha: u),
        );
      }
    }
  }
  canvas.restore();
}

/// The still logo mark for headers.
class AktypeMark extends StatelessWidget {
  final double width;

  const AktypeMark({this.width = 34, super.key});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: Size(width, width * 0.868), painter: const _MarkPainter());
  }
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 606.5);
    canvas.translate(-208.5, -176);
    final glow = Paint()
      ..color = Neon.cyan.withValues(alpha: 0.6)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 40);
    canvas.drawPath(_mark[0], glow);
    canvas.drawPath(_mark[1], glow);
    canvas.drawPath(_mark[0], Paint()..color = Colors.white);
    canvas.drawPath(_mark[1], Paint()..color = Colors.white);
    canvas.drawPath(_mark[2], Paint()..color = Neon.red);
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) => false;
}
