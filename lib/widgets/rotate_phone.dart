import 'dart:math';

import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/rendering.dart';

import '../core/palette.dart';

/// 세로로 선 휴대폰이 옆으로 눕는 그림 (세로 창 안내 "화면을 옆으로 돌려 주세요").
///
/// [t]는 한 바퀴(0~1): 잠깐 세로로 서 있다가(돌아갈 방향의 둥근 화살표) → 천천히 옆으로 눕고 →
/// 누운 화면 안에 웃는 해가 떠서 "이렇게!"를 보여 준다.
class RotatePhonePainter extends CustomPainter {
  const RotatePhonePainter(this.t);

  final double t;

  /// 세로로 서 있는 구간 끝 / 다 누운 때
  static const standUntil = .18;
  static const lieFrom = .58;

  /// 지금 기울기 (0 = 세로, 1 = 옆으로 다 누움)
  static double turnOf(double t) => Curves.easeInOutCubic.transform(
    ((t - standUntil) / (lieFrom - standUntil)).clamp(0.0, 1.0),
  );

  @override
  void paint(Canvas canvas, Size size) {
    final s = min(size.width, size.height);
    final c = size.center(Offset.zero);
    final turn = turnOf(t);
    // 폰: 세로 0.42s × 0.7s
    final w = s * .42, h = s * .7;
    final line = s * .035;

    // 1) 돌아갈 방향을 알려 주는 둥근 화살표 (누우면 사라진다)
    final arrowAlpha = (1 - turn * 1.6).clamp(0.0, 1.0);
    if (arrowAlpha > 0) {
      final r = s * .46;
      final arc = Paint()
        ..color = Palette.pink.withValues(alpha: arrowAlpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = line * 1.3
        ..strokeCap = StrokeCap.round;
      // 오른쪽 위에서 시작해 왼쪽으로 도는 화살표 (폰이 시계 반대 방향으로 눕는다)
      const start = -pi / 2 + .35;
      const sweep = -1.15;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        start,
        sweep,
        false,
        arc,
      );
      const end = start + sweep;
      final tip = c + Offset(cos(end), sin(end)) * r;
      // 끝에서 진행 방향(접선)으로 화살촉
      final dir = Offset(sin(end), -cos(end)); // 시계 반대 방향 접선
      final normal = Offset(-dir.dy, dir.dx);
      final head = Path()
        ..moveTo(tip.dx + dir.dx * line * 2.2, tip.dy + dir.dy * line * 2.2)
        ..lineTo(
          tip.dx + normal.dx * line * 1.9 - dir.dx * line,
          tip.dy + normal.dy * line * 1.9 - dir.dy * line,
        )
        ..lineTo(
          tip.dx - normal.dx * line * 1.9 - dir.dx * line,
          tip.dy - normal.dy * line * 1.9 - dir.dy * line,
        )
        ..close();
      canvas.drawPath(
        head,
        Paint()..color = Palette.pink.withValues(alpha: arrowAlpha),
      );
    }

    // 2) 폰 (가운데를 축으로 시계 반대 방향 90도까지)
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(-turn * pi / 2);
    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: w, height: h),
      Radius.circular(w * .2),
    );
    // 아래 그림자 (바닥 두께)
    canvas.drawRRect(
      body.shift(Offset(0, line * .9)),
      Paint()..color = Palette.panelEdge,
    );
    canvas.drawRRect(body, Paint()..color = Palette.panel);
    canvas.drawRRect(
      body,
      Paint()
        ..color = Palette.text
        ..style = PaintingStyle.stroke
        ..strokeWidth = line,
    );
    // 화면
    final screen = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(0, -h * .03),
        width: w * .74,
        height: h * .72,
      ),
      Radius.circular(w * .08),
    );
    final lying = ((t - lieFrom) / .1).clamp(0.0, 1.0);
    canvas.drawRRect(
      screen,
      Paint()..color = Color.lerp(Palette.inset, Palette.skyTop, lying)!,
    );
    // 아래 단추
    canvas.drawCircle(
      Offset(0, h * .41),
      w * .065,
      Paint()..color = Palette.textSoft,
    );
    canvas.restore();

    // 3) 다 누우면 화면 안에 웃는 해 (바로 선 모습으로 그린다)
    if (lying > 0) {
      final k = Curves.easeOutBack.transform(lying);
      _sun(canvas, c + Offset(-h * .03, 0), s * .08 * k);
    }
  }

  static void _sun(Canvas canvas, Offset c, double r) {
    if (r <= 0) return;
    final rays = Paint()
      ..color = Palette.yellowDeep
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .22
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 8; i++) {
      final a = i * pi / 4;
      final d = Offset(cos(a), sin(a));
      canvas.drawLine(c + d * r * 1.3, c + d * r * 1.7, rays);
    }
    canvas.drawCircle(c, r, Paint()..color = Palette.yellow);
    final ink = Paint()..color = Palette.text;
    canvas.drawCircle(c + Offset(-r * .35, -r * .15), r * .12, ink);
    canvas.drawCircle(c + Offset(r * .35, -r * .15), r * .12, ink);
    canvas.drawArc(
      Rect.fromCircle(center: c + Offset(0, r * .05), radius: r * .45),
      .35,
      pi - .7,
      false,
      Paint()
        ..color = Palette.text
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * .12
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(RotatePhonePainter old) => old.t != t;
}
