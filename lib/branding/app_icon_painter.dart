import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/palette.dart';
import '../core/paper.dart';

/// 앱 아이콘: 색종이로 오려 붙인 풍선 3개 묶음 (이미지 에셋 없이 직접 그림).
///
/// 외곽선·그라데이션·광택 없이 평평한 색면으로만 그리고, 겹친 곳은 번지지 않는
/// 종이 그림자 한 겹으로 나눈다. 좌표는 512×512 기준이고, 주어진 크기에 맞춰 늘이고 줄인다.
/// - [scale]: 그림(실·풍선)만 가운데를 기준으로 줄인다. 배경은 항상 꽉 채운다.
/// - [drawBackground]: false 면 배경을 빼고 투명하게 둔다 (어댑티브 전경용).
///
/// PNG 파일은 `tool/gen_icons_test.dart` 가 이 painter 로 만든다.
class AppIconPainter extends CustomPainter {
  const AppIconPainter({this.scale = 1.0, this.drawBackground = true});

  final double scale;
  final bool drawBackground;

  /// 배경 단색 (res/values/ic_launcher_background.xml 과 같은 값)
  static const background = Color(0xFF4DA3FF); // 앱 아이콘 하늘색 (시안3 색 바꾸기와 상관없이 그대로)

  /// 안드로이드 어댑티브 전경 배율. 런처가 108dp 중 가운데 72dp 만 보여 주므로,
  /// 72/108 로 줄이면 잘린 뒤에 레거시 아이콘과 똑같은 크기로 보인다.
  static const adaptiveScale = 72 / 108;

  /// 웹 maskable 배율. 그림이 지름 80% 안전 원 안에 들어온다.
  static const maskableScale = .87;

  static const _base = 512.0;
  static const _center = Offset(_base / 2, _base / 2);

  /// 실 3줄이 모이는 곳
  static const _gather = Offset(256, 468);

  /// 뒤에서부터: 왼쪽 → 오른쪽 → 가운데(맨 앞, 가장 큼)
  static const _balloons = [
    _Balloon(Offset(144, 210), 98, 116, -20, Palette.playNumber),
    _Balloon(Offset(368, 210), 98, 116, 20, Palette.panel),
    _Balloon(Offset(256, 174), 118, 138, 0, Palette.playColor),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / _base, size.height / _base);
    if (drawBackground) {
      canvas.drawRect(
        Offset.zero & const Size.square(_base),
        paper(background),
      );
    }
    canvas.translate(_center.dx, _center.dy);
    canvas.scale(scale);
    canvas.translate(-_center.dx, -_center.dy);

    final string = Paint()
      ..color = Palette
          .skyBottom // 흰 풍선의 매듭과 구분되는 연하늘
      ..style = PaintingStyle.stroke
      ..strokeWidth = 24
      ..strokeCap = StrokeCap.round;
    for (final b in _balloons) {
      final k = b.knot;
      canvas.drawPath(
        Path()
          ..moveTo(k.dx, k.dy)
          ..quadraticBezierTo(
            _gather.dx + (k.dx - _gather.dx) * .72,
            412,
            _gather.dx,
            _gather.dy,
          ),
        string,
      );
    }

    final shadow = paper(Palette.text.withValues(alpha: .18));
    for (final b in _balloons) {
      canvas.drawPath(b.place(b.body).shift(const Offset(4, 8)), shadow);
      canvas.drawPath(b.place(b.tie), paper(b.color));
      canvas.drawPath(b.place(b.body), paper(b.color));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(AppIconPainter old) =>
      old.scale != scale || old.drawBackground != drawBackground;
}

/// 풍선 하나: 아래가 갸름한 몸통과 세모 매듭을 [degrees]만큼 기울인다.
class _Balloon {
  const _Balloon(this.center, this.rx, this.ry, this.degrees, this.color);

  final Offset center;
  final double rx, ry, degrees;
  final Color color;

  double get _angle => degrees * math.pi / 180;

  /// 실이 묶이는 자리 (매듭 가운데)
  Offset get knot =>
      center + Offset(-math.sin(_angle), math.cos(_angle)) * ry * 1.1;

  Path get body => Path()
    ..moveTo(0, -ry)
    ..cubicTo(rx * .58, -ry, rx, -ry * .62, rx, -ry * .1)
    ..cubicTo(rx, ry * .48, rx * .52, ry, 0, ry)
    ..cubicTo(-rx * .52, ry, -rx, ry * .48, -rx, -ry * .1)
    ..cubicTo(-rx, -ry * .62, -rx * .58, -ry, 0, -ry)
    ..close();

  Path get tie => Path()
    ..moveTo(0, ry * .9)
    ..lineTo(rx * .26, ry * 1.18)
    ..lineTo(-rx * .26, ry * 1.18)
    ..close();

  Path place(Path p) => p.transform(
    (Matrix4.translationValues(
      center.dx,
      center.dy,
      0,
    )..rotateZ(_angle)).storage,
  );
}
