import 'package:flutter/material.dart';

/// 발자국 돌이 놓이는 모래 길 (위쪽이 살짝 물결진 띠, 화면 끝까지)
class SandPathPainter extends CustomPainter {
  const SandPathPainter();

  @override
  void paint(Canvas c, Size s) {
    final top = s.height * .1;
    final path = Path()..moveTo(0, top + 6);
    const waves = 6;
    for (var i = 0; i < waves; i++) {
      final x0 = s.width * i / waves, x1 = s.width * (i + 1) / waves;
      path.quadraticBezierTo(
        (x0 + x1) / 2,
        i.isEven ? top - 6 : top + 10,
        x1,
        top + 6,
      );
    }
    path
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    c.drawPath(
      path.shift(const Offset(0, -4)),
      Paint()..color = const Color(0xFFFFE9A8),
    );
    c.drawPath(path, Paint()..color = const Color(0xFFFFF0C4));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
