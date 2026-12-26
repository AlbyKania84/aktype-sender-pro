import 'package:flutter/material.dart';
import 'package:localsend_isolates/model/device.dart';

/// Colors and fonts of the Aktype neon design.
abstract final class Neon {
  static const ground = Color(0xFF07060E);
  static const bar = Color(0xFF0D0B1C);
  static const panel = Color(0xFF14122A);
  static const raised = Color(0xFF2A2650);
  static const ink = Color(0xFFF3F1FF);
  static const muted = Color(0xFFB4B0D0);

  /// The color of this device.
  static const cyan = Color(0xFF2EF2FF);

  /// The triangle of the Aktype logo.
  static const red = Color(0xFFFF2338);
  static const amber = Color(0xFFFFB52E);

  static const display = 'ChakraPetch';
  static const body = 'IBMPlexSans';

  /// Colors of the other devices. Cyan is left out because it always means "this device".
  static const devices = [
    Color(0xFFFF3FA4),
    Color(0xFF9D7BFF),
    Color(0xFFB8FF3C),
    amber,
    Color(0xFF5B8CFF),
    Color(0xFFFF7A59),
  ];

  /// Color index by device id.
  static final _assigned = <String, int>{};

  /// The same device has the same color on every screen, and usually also after a restart.
  /// It only gets another one if a device that was seen earlier already has it.
  static Color of(Device device) {
    final id = device.fingerprint.isEmpty ? device.alias : device.fingerprint;
    final index = _assigned.putIfAbsent(id, () {
      var hash = 7;
      for (final unit in id.codeUnits) {
        hash = (hash * 31 + unit) & 0x3FFFFFFF;
      }
      final taken = _assigned.values.toSet();
      for (var i = 0; i < devices.length; i++) {
        final candidate = (hash + i) % devices.length;
        if (!taken.contains(candidate)) {
          return candidate;
        }
      }
      return hash % devices.length;
    });
    return devices[index];
  }

  /// A dark fill that carries a hint of [color].
  static Color fill(Color color) => Color.lerp(ground, color, 0.15)!;

  static TextStyle title(double size, {FontWeight weight = FontWeight.w600, Color? color}) {
    return TextStyle(fontFamily: display, fontSize: size, fontWeight: weight, height: 1.15, color: color);
  }
}

/// The glowing symbol of a device: a circle for this device, a rounded square for the others.
class NeonNode extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  final bool circle;

  const NeonNode({required this.icon, required this.color, this.size = 60, this.circle = false, super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Neon.fill(color),
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(size / 3),
        border: Border.all(color: color, width: 2),
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: size * 0.45)],
      ),
      child: Icon(icon, size: size * 0.46, color: Colors.white),
    );
  }
}
