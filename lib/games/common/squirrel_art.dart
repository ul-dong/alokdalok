import 'package:flutter/material.dart';

import '../../core/palette.dart';
import '../../core/paper.dart';

/// 다람쥐 그림 (PicKind.squirrel, 2027-01-02 사용자 결정 시안 B "정면").
/// 정면으로 앉아 가슴 앞에 도토리를 들고, 꼬리는 옆으로 말려 올라간다. 100×100 좌표.
/// 머리·몸·귀·발을 하나로 합친(union) 실루엣에 외곽선을 한 번만 둘러
/// 조각을 오려 붙인 느낌이 나지 않게 한다. 꼬리는 몸 뒤에 먼저 그려 몸이 자연스럽게 겹친다.

const _fur = Color(0xFFEE9A4C);
const _tail = Color(0xFFD9793A);
const _tailLight = Color(0xFFF3B877);
const _cream = Color(0xFFFFEBC8);
const _brown = Color(0xFF8C5A34);
const _acorn = Color(0xFFE0A24A);
const _pink = Color(0xFFFF9EB0);
const _ink = Color(0xFF46436B);

Path _oval(double x, double y, double w, double h) =>
    Path()..addOval(Rect.fromCenter(center: Offset(x, y), width: w, height: h));

Path _union(List<Path> ps) =>
    ps.reduce((a, b) => Path.combine(PathOperation.union, a, b));

/// 끝에 작은 털 뭉치(뾰족)가 있는 둥근 귀. [tilt]만큼 기울인다.
Path _ear(double x, double y, double w, double h, {double tilt = 0}) {
  final p = Path()
    ..moveTo(-w / 2, h * .35)
    ..cubicTo(-w * .7, -h * .2, -w * .4, -h * .48, -w * .08, -h * .5)
    ..quadraticBezierTo(-w * .02, -h * .6, w * .06, -h * .68) // 털 뭉치
    ..quadraticBezierTo(w * .06, -h * .56, w * .14, -h * .48)
    ..cubicTo(w * .45, -h * .44, w * .7, -h * .18, w / 2, h * .35)
    ..close();
  final m = Matrix4.identity()
    ..translateByDouble(x, y, 0, 1)
    ..rotateZ(tilt);
  return p.transform(m.storage);
}

void _eye(Canvas c, double x, double y, double r) {
  c.drawCircle(Offset(x, y), r, paper(Palette.catEye));
  c.drawCircle(Offset(x - r * .32, y - r * .34), r * .4, paper(Colors.white));
  c.drawCircle(Offset(x + r * .35, y + r * .35), r * .16, paper(Colors.white));
}

void _nose(Canvas c, double x, double y, double w) => c.drawPath(
  Path()
    ..moveTo(x - w / 2, y - w * .25)
    ..quadraticBezierTo(x, y - w * .45, x + w / 2, y - w * .25)
    ..quadraticBezierTo(x + w * .2, y + w * .4, x, y + w * .4)
    ..quadraticBezierTo(x - w * .2, y + w * .4, x - w / 2, y - w * .25)
    ..close(),
  paper(_ink),
);

Paint _line(double w, [Color color = const Color(0xFF5A2A16)]) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

void _smile(Canvas c, double x, double y, double w) => c.drawPath(
  Path()
    ..moveTo(x - w, y)
    ..quadraticBezierTo(x - w / 2, y + w * .8, x, y)
    ..quadraticBezierTo(x + w / 2, y + w * .8, x + w, y),
  _line(1.8),
);

/// 도토리: 갈색 모자 + 노란 알 (가운데 [x],[y], 너비 [w])
void _acornAt(Canvas c, double x, double y, double w) {
  cutPaper(
    c,
    Path()
      ..moveTo(x - w * .46, y - w * .1)
      ..cubicTo(x - w * .5, y + w * .55, x - w * .1, y + w * .78, x, y + w * .8)
      ..cubicTo(
        x + w * .1,
        y + w * .78,
        x + w * .5,
        y + w * .55,
        x + w * .46,
        y - w * .1,
      )
      ..close(),
    _acorn,
    shade: const Offset(1.5, 2),
  );
  cutPaper(
    c,
    Path()..addRRect(
      RRect.fromLTRBR(
        x - w * .56,
        y - w * .42,
        x + w * .56,
        y + w * .02,
        Radius.circular(w * .24),
      ),
    ),
    _brown,
    highlight: false,
    shade: const Offset(1, 1.5),
  );
  c.drawLine(
    Offset(x, y - w * .42),
    Offset(x + w * .12, y - w * .62),
    _line(2.6),
  );
}

/// 꼬리 가운데의 밝은 털 줄기
void _tailFluff(Canvas c, Path tail, Path spine, double width) {
  c.save();
  c.clipPath(tail);
  c.drawPath(spine, _line(width, _tailLight));
  c.restore();
}

/// 정면으로 앉은 다람쥐: 옆으로 말려 올라간 꼬리, 가슴 앞 도토리
void paintSquirrel(Canvas c) {
  final tail = Path()
    ..moveTo(56, 90)
    ..cubicTo(84, 94, 100, 78, 98, 56)
    ..cubicTo(97, 40, 102, 24, 94, 14)
    ..cubicTo(86, 4, 66, 6, 64, 18)
    ..cubicTo(63, 28, 74, 32, 78, 26)
    ..cubicTo(80, 36, 70, 46, 70, 58)
    ..cubicTo(70, 70, 66, 76, 58, 76)
    ..close();
  cutPaper(c, tail, _tail);
  _tailFluff(
    c,
    tail,
    Path()
      ..moveTo(66, 84)
      ..cubicTo(86, 80, 88, 66, 86, 52)
      ..cubicTo(84, 38, 92, 26, 84, 16),
    7,
  );
  final body = _union([
    _oval(44, 38, 48, 40), // 머리
    _ear(26, 20, 13, 17, tilt: -.35),
    _ear(62, 20, 13, 17, tilt: .35),
    _oval(44, 71, 40, 38), // 몸
    _oval(33, 90, 16, 9), // 발
    _oval(55, 90, 16, 9),
  ]);
  cutPaper(c, body, _fur);
  c.drawPath(_oval(44, 74, 24, 28), paper(_cream));
  c.drawPath(_oval(44, 48, 26, 17), paper(_cream));
  c.drawPath(_ear(26, 21, 6, 8, tilt: -.35), paper(_pink));
  c.drawPath(_ear(62, 21, 6, 8, tilt: .35), paper(_pink));
  _eye(c, 34, 38, 4.6);
  _eye(c, 54, 38, 4.6);
  c.drawPath(_oval(26, 47, 8, 5), paper(_pink.withValues(alpha: .7)));
  c.drawPath(_oval(62, 47, 8, 5), paper(_pink.withValues(alpha: .7)));
  _nose(c, 44, 45, 6);
  _smile(c, 44, 48.5, 3.2);
  // 가슴 앞에 든 도토리
  _acornAt(c, 44, 64, 14);
  cutPaper(c, _oval(38, 69, 9, 7), _fur, highlight: false, shade: Offset.zero);
  cutPaper(c, _oval(50, 69, 9, 7), _fur, highlight: false, shade: Offset.zero);
}
