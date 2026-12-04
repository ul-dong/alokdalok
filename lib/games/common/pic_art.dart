import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/palette.dart';
import '../../core/paper.dart';
import '../../data/game_objects.dart';
import '../../data/pic_kinds.dart';
import 'object_art.dart';

/// 낱말 그림과 셈 놀이 동물 (100×100 좌표, 색종이 면).
/// 숫자 놀이에도 나오는 물건은 [ObjectPainter]를 그대로 쓴다.
class PicPainter extends CustomPainter {
  const PicPainter(this.kind);
  final PicKind kind;

  static const _red = Color(0xFFF4594B);
  static const _orange = Color(0xFFFF9A3D);
  static const _yellow = Color(0xFFFFCB3D);
  static const _green = Color(0xFF36B37E);
  static const _blue = Color(0xFF3A8FEF);
  static const _purple = Color(0xFF8A63F0);
  static const _pink = Color(0xFFF985BC);
  static const _cream = Color(0xFFFFEBC8);
  static const _tan = Color(0xFFD9995C);
  static const _ink = Color(0xFF46436B);

  static ObjectKind? _shared(PicKind k) => switch (k) {
    PicKind.apple => ObjectKind.apple,
    PicKind.car => ObjectKind.car,
    PicKind.duck => ObjectKind.duck,
    PicKind.fish => ObjectKind.fish,
    _ => null,
  };

  static Path _rr(double l, double t, double r, double b, double radius) =>
      Path()..addRRect(RRect.fromLTRBR(l, t, r, b, Radius.circular(radius)));

  static Path _oval(double x, double y, double w, double h) =>
      Path()
        ..addOval(Rect.fromCenter(center: Offset(x, y), width: w, height: h));

  static Paint _band(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  static void _eye(Canvas c, double x, double y, [double r = 4]) {
    c.drawCircle(Offset(x, y), r, paper(Palette.catEye));
    c.drawCircle(Offset(x - r * .3, y - r * .3), r * .35, paper(Colors.white));
  }

  @override
  void paint(Canvas c, Size s) {
    final shared = _shared(kind);
    if (shared != null) {
      ObjectPainter(shared, shared.naturalColor).paint(c, s);
      return;
    }
    final u = min(s.width, s.height) / 100;
    c.save();
    c.translate((s.width - 100 * u) / 2, (s.height - 100 * u) / 2);
    c.scale(u);
    switch (kind) {
      case PicKind.bag:
        c.drawPath(_rr(34, 8, 66, 40, 14), _band(_purple, 7));
        cutPaper(c, _rr(14, 24, 86, 94, 18), _red);
        cutPaper(c, _rr(24, 54, 76, 84, 9), _yellow);
        c.drawPath(_rr(14, 34, 86, 43, 0), paper(_purple));
        c.drawCircle(const Offset(50, 64), 4, paper(_red));
      case PicKind.butterfly:
        for (final dx in [-1.0, 1.0]) {
          c.save();
          c.translate(50, 0);
          c.scale(dx, 1);
          cutPaper(
            c,
            _oval(23, 36, 44, 46),
            _purple,
            shade: const Offset(2, 3),
          );
          cutPaper(c, _oval(19, 72, 34, 34), _pink, shade: const Offset(2, 3));
          c.drawCircle(const Offset(26, 35), 9, paper(_yellow));
          c.drawCircle(const Offset(20, 73), 6, paper(Colors.white));
          c.drawPath(
            Path()
              ..moveTo(2, 22)
              ..quadraticBezierTo(4, 10, 13, 8),
            _band(_ink, 3.5),
          );
          c.restore();
        }
        c.drawPath(_rr(44, 22, 56, 88, 6), paper(_ink));
        c.drawCircle(const Offset(50, 24), 9, paper(_ink));
      case PicKind.squirrel:
        // 등 뒤로 말려 올라간 큰 꼬리
        cutPaper(
          c,
          Path()
            ..moveTo(60, 90)
            ..cubicTo(112, 92, 104, 20, 76, 12)
            ..cubicTo(56, 8, 52, 34, 70, 36)
            ..cubicTo(76, 52, 66, 66, 54, 70)
            ..close(),
          _tan,
        );
        c.drawPath(
          Path()
            ..moveTo(68, 80)
            ..cubicTo(92, 70, 90, 34, 76, 24),
          _band(const Color(0xFF8C5A34), 6),
        );
        cutPaper(c, _oval(44, 70, 50, 52), _orange);
        c.drawPath(_oval(40, 75, 28, 36), paper(_cream));
        c.drawPath(_oval(26, 20, 13, 18), paper(_tan));
        c.drawPath(_oval(52, 20, 13, 18), paper(_tan));
        cutPaper(c, _oval(38, 38, 50, 42), _orange);
        c.drawPath(_oval(32, 46, 30, 22), paper(_cream));
        _eye(c, 24, 36);
        _eye(c, 46, 36);
        c.drawPath(_oval(34, 43, 8, 5.5), paper(_ink));
        // 도토리
        cutPaper(
          c,
          _oval(38, 72, 17, 20),
          _yellow,
          shade: const Offset(1.5, 2),
        );
        c.drawPath(_rr(28, 60, 48, 69, 4.5), paper(const Color(0xFF8C5A34)));
      case PicKind.noodles:
        // 김이 나는 그릇, 꼬불꼬불한 면과 달걀
        for (final x in [34.0, 50.0, 66.0]) {
          c.drawPath(
            Path()
              ..moveTo(x, 25)
              ..quadraticBezierTo(x - 7, 20, x, 15)
              ..quadraticBezierTo(x + 6, 10, x, 6),
            _band(const Color(0xFFB9CBE4), 4.5),
          );
        }
        c.drawPath(_oval(50, 44, 88, 28), paper(_orange));
        for (final (y, w) in [(36.0, 24.0), (43.0, 34.0)]) {
          final p = Path()..moveTo(50 - w, y);
          for (var x = -w; x < w; x += 12) {
            p.relativeQuadraticBezierTo(3, -7, 6, 0);
            p.relativeQuadraticBezierTo(3, 7, 6, 0);
          }
          c.drawPath(p, _band(_yellow, 5));
        }
        c.drawPath(_oval(68, 40, 23, 15), paper(Colors.white));
        c.drawCircle(const Offset(68, 40), 5, paper(_yellow));
        cutPaper(
          c,
          Path()
            ..moveTo(6, 46)
            ..quadraticBezierTo(50, 66, 94, 46)
            ..cubicTo(94, 78, 74, 90, 66, 90)
            ..lineTo(34, 90)
            ..cubicTo(26, 90, 6, 78, 6, 46)
            ..close(),
          _red,
        );
        c.drawPath(_rr(34, 88, 66, 96, 3), paper(Depth.edgeOf(_red)));
      case PicKind.mic:
        c.save();
        c.translate(50, 50);
        c.rotate(.5);
        cutPaper(
          c,
          Path()
            ..moveTo(-11, -4)
            ..lineTo(11, -4)
            ..lineTo(7, 48)
            ..lineTo(-7, 48)
            ..close(),
          _blue,
        );
        cutPaper(c, _oval(0, -24, 42, 44), const Color(0xFFB7C3DD));
        for (final y in [-32.0, -24.0, -16.0]) {
          c.drawLine(Offset(-13, y), Offset(13, y), _band(Colors.white, 3));
        }
        c.drawPath(_rr(-15, -7, 15, 3, 5), paper(_yellow));
        c.drawCircle(const Offset(0, 16), 4, paper(_red));
        c.restore();
      case PicKind.banana:
        // 두 개가 붙은 바나나 송이
        for (final (turn, color) in [
          (-.42, Color(0xFFF2B52A)),
          (.12, _yellow),
        ]) {
          c.save();
          c.translate(66, 12);
          c.rotate(turn);
          c.scale(.9);
          cutPaper(
            c,
            Path()
              ..moveTo(-5, 0)
              ..cubicTo(8, 34, -6, 66, -44, 70)
              ..cubicTo(-52, 71, -52, 80, -44, 82)
              ..cubicTo(4, 90, 30, 46, 6, -2)
              ..close(),
            color,
            shade: const Offset(2, 3),
          );
          c.drawCircle(
            const Offset(-46, 76),
            5,
            paper(const Color(0xFF8C5A34)),
          );
          c.restore();
        }
        c.drawPath(_rr(58, 4, 76, 17, 5), paper(const Color(0xFF8BA23A)));
      case PicKind.iceCream:
        cutPaper(
          c,
          Path()
            ..moveTo(28, 48)
            ..lineTo(72, 48)
            ..lineTo(50, 98)
            ..close(),
          _tan,
        );
        for (final x in [38.0, 50.0]) {
          c.drawLine(
            Offset(x, 52),
            Offset(x + 12, 72),
            _band(const Color(0xFFB97840), 2.5),
          );
        }
        cutPaper(c, _oval(50, 34, 56, 46), _pink);
        for (final x in [30.0, 43.0, 57.0, 70.0]) {
          c.drawCircle(Offset(x, 49), 7.5, paper(_pink));
        }
        c.drawCircle(const Offset(50, 11), 8, paper(_red));
        for (final (x, y, col) in [
          (36.0, 30.0, _yellow),
          (52.0, 26.0, _blue),
          (64.0, 36.0, Colors.white),
          (45.0, 41.0, _green),
        ]) {
          c.drawCircle(Offset(x, y), 3, paper(col));
        }
      case PicKind.camera:
        c.drawPath(_rr(32, 14, 66, 40, 8), paper(_ink));
        c.drawPath(_rr(72, 20, 86, 34, 4), paper(_red));
        cutPaper(c, _rr(6, 28, 94, 86, 14), _blue);
        c.drawCircle(const Offset(48, 57), 24, paper(Colors.white));
        c.drawCircle(const Offset(48, 57), 17, paper(_ink));
        c.drawCircle(const Offset(43, 52), 6, paper(const Color(0xFF9ED2FF)));
        c.drawPath(_rr(76, 38, 88, 46, 4), paper(_yellow));
      case PicKind.tire:
        // 홈이 파인 바퀴
        for (var i = 0; i < 12; i++) {
          c.save();
          c.translate(50, 50);
          c.rotate(i * pi / 6);
          c.drawPath(_rr(-7, -48, 7, -36, 3), paper(_ink));
          c.restore();
        }
        cutPaper(c, _oval(50, 50, 84, 84), _ink);
        c.drawCircle(const Offset(50, 50), 25, paper(const Color(0xFFD5DDEC)));
        c.drawCircle(const Offset(50, 50), 8, paper(_ink));
        for (var i = 0; i < 5; i++) {
          final a = -pi / 2 + i * 2 * pi / 5;
          c.drawCircle(
            Offset(50 + cos(a) * 16, 50 + sin(a) * 16),
            3.2,
            paper(_ink),
          );
        }
      case PicKind.pineapple:
        for (final (a, l) in [
          (-.75, 25.0),
          (.75, 25.0),
          (-.35, 33.0),
          (.35, 33.0),
          (0.0, 37.0),
        ]) {
          c.save();
          c.translate(50, 40);
          c.rotate(a);
          c.drawPath(
            Path()
              ..moveTo(-8, 0)
              ..quadraticBezierTo(-7, -l * .6, 0, -l)
              ..quadraticBezierTo(7, -l * .6, 8, 0)
              ..close(),
            paper(a.abs() < .2 ? _green : const Color(0xFF2C9668)),
          );
          c.restore();
        }
        final body = _oval(50, 65, 56, 66);
        cutPaper(c, body, _yellow);
        c.save();
        c.clipPath(body);
        for (var i = -4; i <= 4; i++) {
          final x = 50 + i * 15.0;
          c.drawLine(Offset(x - 32, 33), Offset(x + 32, 97), _band(_orange, 3));
          c.drawLine(Offset(x + 32, 33), Offset(x - 32, 97), _band(_orange, 3));
        }
        c.restore();
      case PicKind.heart:
        cutPaper(
          c,
          Path()
            ..moveTo(50, 92)
            ..cubicTo(-18, 46, 14, -4, 50, 26)
            ..cubicTo(86, -4, 118, 46, 50, 92)
            ..close(),
          _red,
          shade: const Offset(3.5, 4),
        );
      case PicKind.apple || PicKind.car || PicKind.duck || PicKind.fish:
        break;
    }
    c.restore();
  }

  @override
  bool shouldRepaint(PicPainter old) => old.kind != kind;
}

class PicIcon extends StatelessWidget {
  const PicIcon(this.kind, {super.key, this.size = 64});
  final PicKind kind;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: PicPainter(kind)),
  );
}
