import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 우승 축하 콘페티 오버레이 (반복 애니메이션과 함께 사용)
class ConfettiOverlay extends StatelessWidget {
  final Animation<double> animation;
  final int seed;
  final int count;

  const ConfettiOverlay({
    super.key,
    required this.animation,
    this.seed = 7,
    this.count = 70,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: animation,
        builder: (BuildContext context, Widget? child) {
          return CustomPaint(
            size: Size.infinite,
            painter: _ConfettiPainter(t: animation.value, seed: seed, count: count),
          );
        },
      ),
    );
  }
}

class _Particle {
  final double x0;
  final double y0;
  final double speed;
  final double sway;
  final double size;
  final double spin;
  final Color color;
  final double phase;
  const _Particle(this.x0, this.y0, this.speed, this.sway, this.size, this.spin, this.color, this.phase);
}

class _ConfettiPainter extends CustomPainter {
  final double t;
  final int seed;
  final int count;
  final List<_Particle> _particles;

  _ConfettiPainter({required this.t, required this.seed, required this.count})
      : _particles = _build(seed, count);

  static const List<Color> _palette = <Color>[
    Color(0xFFFFC93C),
    Color(0xFFFF6B6B),
    Color(0xFF4ECDC4),
    Color(0xFF4361EE),
    Color(0xFFF77F00),
    Color(0xFF9B6BFF),
    Color(0xFF43A047),
    Color(0xFFFFFFFF),
  ];

  static List<_Particle> _build(int seed, int count) {
    final math.Random rng = math.Random(seed);
    return List<_Particle>.generate(count, (int i) {
      return _Particle(
        rng.nextDouble(),
        rng.nextDouble(),
        0.35 + rng.nextDouble() * 0.55,
        0.5 + rng.nextDouble() * 1.5,
        6.0 + rng.nextDouble() * 8.0,
        2.0 + rng.nextDouble() * 5.0,
        _palette[rng.nextInt(_palette.length)],
        rng.nextDouble() * math.pi * 2,
      );
    });
  }

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Paint paint = Paint();
    for (final _Particle p in _particles) {
      final double y = ((p.y0 + t * p.speed) % 1.15) - 0.08;
      final double x = p.x0 + math.sin(t * math.pi * 2 * p.sway + p.phase) * 0.045;
      final double angle = t * math.pi * 2 * p.spin + p.phase;
      canvas.save();
      canvas.translate(x * w, y * h);
      canvas.rotate(angle);
      paint.color = p.color;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.55),
          const Radius.circular(1.5),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => old.t != t;
}
