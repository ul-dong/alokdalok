import 'dart:math';

import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';
import '../theme/sticker_paint.dart';

/// 색종이 그리기 도구: 평평한 면 그리기([paper])와, 놀이 그림 한 장([cutPaper]).
/// 2026-12-25: 놀이 그림은 친구 그림과 같은 스티커 그림체(갈색 외곽선 + 한 방향 음영 + 하이라이트 점)로 그린다.

Paint paper(Color c) => Paint()..color = c;

/// 놀이 그림 한 장 (스티커 그림체, [stickerShape]). [shade]는 예전 색종이 두께 방향으로,
/// 0이면 음영을 넣지 않는다. [outline]은 그리는 좌표계의 외곽선 두께.
void cutPaper(
  Canvas c,
  Path shape,
  Color color, {
  Offset shade = const Offset(2.5, 3),
  double outline = AppArt.outlineWidth,
  bool highlight = true,
}) => stickerShape(
  c,
  shape,
  color,
  outline: outline,
  shade: shade != Offset.zero,
  highlight: highlight,
);

/// 화면 너비를 덮는 언덕 한 겹. [top]에서 [amp]만큼 물결치고 아래를 모두 채운다.
void paperHill(
  Canvas c,
  Size s, {
  required double top,
  required double amp,
  required double phase,
  required Color color,
}) {
  final p = Path()..moveTo(0, s.height);
  const steps = 48;
  for (var i = 0; i <= steps; i++) {
    final t = i / steps;
    p.lineTo(s.width * t, top - sin(t * pi * 1.7 + phase) * amp);
  }
  p
    ..lineTo(s.width, s.height)
    ..close();
  c.drawPath(p, paper(color));
}

/// 종이 구름: 동그라미 세 개와 납작한 밑면
void paperCloud(Canvas c, Offset o, double r, [Color color = Colors.white]) {
  final p = paper(color);
  c.drawCircle(o + Offset(-r * .95, r * .2), r * .65, p);
  c.drawCircle(o + Offset(0, -r * .15), r, p);
  c.drawCircle(o + Offset(r * 1.05, r * .15), r * .72, p);
  c.drawRRect(
    RRect.fromLTRBR(
      o.dx - r * 1.6,
      o.dy,
      o.dx + r * 1.77,
      o.dy + r * .87,
      Radius.circular(r * .43),
    ),
    p,
  );
}
