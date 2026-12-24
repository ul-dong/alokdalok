import 'dart:math';

import 'package:flutter/material.dart';

/// 놀이 화면 풀밭의 하얀 나무 울타리 (시안3 장식). 모래 길 바로 위에 서고,
/// 문제 그림·보기 뒤에 숨어도 되는 배경 그림이다. 움직이지 않고 누를 수도 없다.
class FenceDecor extends StatelessWidget {
  const FenceDecor({super.key});

  @override
  Widget build(BuildContext context) => const IgnorePointer(
    child: RepaintBoundary(child: CustomPaint(painter: FencePainter())),
  );
}

/// 뾰족 머리 기둥 + 가로대 두 줄. 시안의 한 칸(높이 58) 비율을 그대로 크기에 맞춰 늘린다:
/// 기둥 끝 0, 어깨 10, 위 가로대 18~27, 아래 가로대 40~49, 바닥 58, 기둥 너비 16, 간격 46.
class FencePainter extends CustomPainter {
  const FencePainter();

  /// 기둥 면 (하양)
  static const post = Color(0xFFFFFFFF);

  /// 가로대 면 (아주 옅은 하늘빛 하양)
  static const rail = Color(0xFFF3F8FD);

  /// 부드러운 파랑 회색 테두리
  static const line = Color(0xFF9DB8D6);

  @override
  void paint(Canvas c, Size s) {
    if (s.isEmpty) return;
    final k = s.height / 58;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.2, 1.5 * k)
      ..strokeJoin = StrokeJoin.round
      ..color = line;
    // 가로대는 양 끝 기둥보다 조금 더 나간다 (시안: 14)
    final over = 12 * k;
    final halfPost = 8 * k;
    final x0 = over + halfPost, x1 = s.width - over - halfPost;
    if (x1 <= x0) return;
    final gaps = max(1, ((x1 - x0) / (46 * k)).round());
    final step = (x1 - x0) / gaps;

    for (final top in [18.0, 40.0]) {
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, top * k, s.width, 9 * k),
        Radius.circular(4.5 * k),
      );
      c.drawRRect(r, Paint()..color = rail);
      c.drawRRect(r, stroke);
    }
    for (var i = 0; i <= gaps; i++) {
      final x = x0 + step * i;
      final p = Path()
        ..moveTo(x - halfPost, s.height + 2)
        ..lineTo(x - halfPost, 10 * k)
        ..lineTo(x, 0.8 * k)
        ..lineTo(x + halfPost, 10 * k)
        ..lineTo(x + halfPost, s.height + 2)
        ..close();
      c.drawPath(p, Paint()..color = post);
      c.drawPath(p, stroke);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
