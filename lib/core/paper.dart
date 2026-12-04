import 'dart:math';

import 'package:flutter/material.dart';

import 'palette.dart';

/// 색종이 그리기 도구: 외곽선·그라데이션 없이 평평한 면과, 같은 색 계열의 진한 면 하나로만 그린다.

Paint paper(Color c) => Paint()..color = c;

/// 오린 색종이 한 장. 오른쪽 아래 가장자리에 진한 면([shade]만큼)이 보인다.
void cutPaper(
  Canvas c,
  Path shape,
  Color color, {
  Offset shade = const Offset(2.5, 3),
}) {
  c.drawPath(shape, paper(Depth.edgeOf(color)));
  c.save();
  c.clipPath(shape);
  c.drawPath(shape.shift(-shade), paper(color));
  c.restore();
}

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
