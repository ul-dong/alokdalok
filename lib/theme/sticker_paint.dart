import 'dart:math';

import 'package:flutter/material.dart';

import 'app_tokens.dart';

/// 스티커 그림 도구 (2026-12-25): 친구 그림과 같은 규칙으로 모양 하나를 그린다.
/// 1) 평평한 면, 2) 오른쪽 아래 가장자리 안쪽에 같은 색 계열 음영 한 단계,
/// 3) 왼쪽 위에 하이라이트 한 점, 4) 갈색 외곽선.
/// [outline]은 그리는 좌표계의 두께 (100칸 그림이면 [AppArt.outlineWidth]).
void stickerShape(
  Canvas c,
  Path shape,
  Color color, {
  double outline = AppArt.outlineWidth,
  bool shade = true,
  bool highlight = true,
  Color? outlineColor,
}) {
  final b = shape.getBounds();
  if (outline > 0) outline = artLine(c, outline);
  c.drawPath(shape, Paint()..color = color);
  if (shade) {
    final d = min(b.shortestSide * .14, outline * 2.2);
    final crescent = Path.combine(
      PathOperation.difference,
      shape,
      shape.shift(Offset(-d * .8, -d)),
    );
    c.drawPath(crescent, Paint()..color = AppArt.shadeOf(color));
  }
  if (highlight && b.shortestSide > outline * 5) {
    final o = Offset(b.left + b.width * .24, b.top + b.height * .17);
    if (shape.contains(o)) {
      final r = b.shortestSide * .085;
      c.drawOval(
        Rect.fromCenter(center: o, width: r * 2.1, height: r * 1.5),
        Paint()..color = AppArt.highlight,
      );
    }
  }
  if (outline > 0) {
    c.drawPath(shape, stickerLine(outline, outlineColor ?? AppArt.outline));
  }
}

/// 그리는 좌표계의 선 두께 [local]을 화면에서 1.5~3.2px 안에 들게 맞춘다
/// (친구 그림 선은 화면에서 대략 2~3px: 작은 그림도 선이 보이고, 큰 그림도 선이 너무 굵지 않게).
double artLine(Canvas c, double local) {
  final m = c.getTransform();
  final px = sqrt(m[0] * m[0] + m[1] * m[1]);
  if (px <= 0) return local;
  return (local * px).clamp(1.5, 3.2) / px;
}

/// 외곽선 붓 (둥근 끝·둥근 이음)
Paint stickerLine(double width, [Color color = AppArt.outline]) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

/// 굵은 띠(줄·끈·막대)를 외곽선이 있는 스티커 띠로: 갈색 굵은 선 위에 색 선
void stickerBand(
  Canvas c,
  Path p,
  Color color,
  double width, {
  double outline = AppArt.outlineWidth,
}) {
  c.drawPath(p, stickerLine(width + outline * 2));
  c.drawPath(p, stickerLine(width, color));
}
