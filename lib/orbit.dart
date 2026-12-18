import 'dart:math';

import 'package:flutter/material.dart';

/// A perspective projection of a twisted torus. Depth determines light and draw order.
class Orbit extends StatefulWidget {
  final double size;
  final double? fraction;
  const Orbit(this.size, {this.fraction, super.key});
  @override
  State<Orbit> createState() => _OrbitState();
}

class _OrbitState extends State<Orbit> with SingleTickerProviderStateMixin {
  late final turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  double yaw = 0, pitch = 0;
  bool started = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      turn.value = 1;
    } else if (!started) {
      turn.forward();
    }
    started = true;
  }

  @override
  void dispose() {
    turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return RepaintBoundary(
      child: GestureDetector(
        onTap: reduced ? null : () => turn.forward(from: 0),
        onPanUpdate: reduced
            ? null
            : (d) => setState(() {
                yaw += d.delta.dx * 4 / widget.size;
                pitch += d.delta.dy * 4 / widget.size;
              }),
        child: CustomPaint(
          size: Size.square(widget.size),
          painter: _Mesh(turn, yaw, pitch, widget.fraction),
        ),
      ),
    );
  }
}

class _Mesh extends CustomPainter {
  final Animation<double> turn;
  final double yaw, pitch;
  final double? fraction;
  _Mesh(this.turn, this.yaw, this.pitch, this.fraction) : super(repaint: turn);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.shortestSide / 2;
    final t = Curves.easeOutCubic.transform(turn.value);
    final a = yaw + 2 * pi * t, b = .63 + pitch + .32 * sin(2 * pi * t);
    final p = Paint()..strokeCap = StrokeCap.round;
    canvas.drawCircle(
      c,
      r,
      p
        ..shader = const RadialGradient(
          colors: [Color(0x2920B8CD), Color(0x0020B8CD)],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    p
      ..shader = null
      ..style = PaintingStyle.stroke;
    final strands = <(double, Path)>[];
    for (int i = 0; i < 54; i++) {
      final u = 2 * pi * i / 54;
      final path = Path();
      var depth = 0.0;
      for (int j = 0; j <= 44; j++) {
        final v = 2 * pi * j / 44;
        final radius = .54 + .257 * cos(v);
        final x = radius * cos(u),
            y = radius * sin(u),
            z = .21 * sin(v) + .175 * sin(3 * u);
        final xx = x * cos(a) - z * sin(a), zz = x * sin(a) + z * cos(a);
        final d = y * sin(b) + zz * cos(b);
        final scale = r * .96 / (1 - .23 * d);
        final q = c + Offset(xx, y * cos(b) - zz * sin(b)) * scale;
        depth += d / 45;
        if (j == 0) {
          path.moveTo(q.dx, q.dy);
        } else {
          path.lineTo(q.dx, q.dy);
        }
      }
      strands.add((depth, path));
    }
    strands.sort((x, y) => x.$1.compareTo(y.$1));
    for (final strand in strands) {
      final light = (.5 + strand.$1 * .95).clamp(0.0, 1.0);
      canvas.drawPath(
        strand.$2,
        p
          ..strokeWidth = max(.55, r * .009)
          ..color = Color.lerp(
            const Color(0x3536a8ba),
            const Color(0xffabfff1),
            light,
          )!,
      );
    }
    if (fraction != null) {
      canvas.drawCircle(
        c,
        r * .96,
        p
          ..strokeWidth = 3
          ..color = Colors.white12,
      );
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r * .96),
        -pi / 2,
        2 * pi * t * fraction!.clamp(0, 1),
        false,
        p
          ..color = fraction! > 1
              ? const Color(0xffffb2b7)
              : const Color(0xff52d7ed),
      );
    }
  }

  @override
  bool shouldRepaint(_Mesh old) =>
      yaw != old.yaw ||
      pitch != old.pitch ||
      fraction != old.fraction ||
      turn != old.turn;
}
