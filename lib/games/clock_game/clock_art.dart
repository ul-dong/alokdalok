import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/palette.dart';
import '../../core/paper.dart';
import '../../theme/app_tokens.dart';
import '../../theme/sticker_paint.dart';
import '../../data/clock_time.dart';

/// 색종이 시계. 짧고 굵은 빨간 바늘이 시침, 길고 가는 파란 바늘이 분침.
class ClockPainter extends CustomPainter {
  const ClockPainter(
    this.time, {
    this.showHour = false,
    this.rim = const Color(0xFF38C6DC),
  });

  final ClockTime time;

  /// 힌트: 시침이 가리키는 숫자를 노랗게 (반이면 두 숫자 사이도)
  final bool showHour;
  final Color rim;

  static const hourColor = Color(0xFFE8463A);
  static const minuteColor = Color(0xFF2F7FE0);

  /// 바늘 각도 (12시부터 시계 방향, 라디안). 시침은 30분에 두 숫자의 가운데로 간다.
  static double hourAngle(ClockTime t) =>
      (t.hour % 12 + t.minute / 60) * pi / 6;
  static double minuteAngle(ClockTime t) => t.minute * pi / 30;

  @override
  void paint(Canvas c, Size s) {
    final r = min(s.width, s.height) / 2;
    c.save();
    c.translate(s.width / 2, s.height / 2);
    c.scale(r / 100);
    cutPaper(
      c,
      Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 98)),
      rim,
      shade: const Offset(0, 4),
      outline: AppArt.outlineWidth * 2,
      highlight: false,
    );
    c.drawCircle(Offset.zero, 86, paper(Colors.white));
    c.drawCircle(
      Offset.zero,
      86,
      stickerLine(artLine(c, AppArt.outlineWidth * 1.2)),
    );
    if (showHour) {
      final from = (time.hour % 12) * pi / 6 - pi / 2;
      if (time.half) {
        c.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: 84),
          from,
          pi / 6,
          true,
          paper(const Color(0xFFFFE48F)),
        );
      }
      c.drawCircle(
        Offset(cos(from), sin(from)) * 71,
        17,
        paper(Palette.yellow),
      );
    }
    for (var n = 1; n <= 12; n++) {
      final a = n * pi / 6 - pi / 2;
      final tp = TextPainter(
        text: TextSpan(
          text: '$n',
          style: const TextStyle(
            fontFamily: 'Jua',
            fontSize: 27,
            height: 1,
            color: Palette.text,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      // Jua는 글자가 줄 위쪽에 붙어 있어 조금 내린다
      tp.paint(
        c,
        Offset(cos(a), sin(a)) * 71 - Offset(tp.width / 2, tp.height / 2 - 2),
      );
      tp.dispose();
    }
    _hand(c, minuteAngle(time), 58, 9, minuteColor);
    _hand(c, hourAngle(time), 41, 17, hourColor);
    stickerShape(
      c,
      Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 12)),
      hourColor,
      outline: AppArt.outlineWidth * 1.2,
      shade: false,
      highlight: false,
    );
    c.drawCircle(Offset.zero, 4.5, paper(Colors.white));
    c.restore();
  }

  static void _hand(Canvas c, double angle, double len, double w, Color color) {
    c.save();
    c.rotate(angle);
    stickerShape(
      c,
      Path()..addRRect(
        RRect.fromLTRBR(-w / 2, -len, w / 2, 8, Radius.circular(w / 2)),
      ),
      color,
      outline: AppArt.outlineWidth * 1.2,
      shade: false,
      highlight: false,
    );
    c.restore();
  }

  @override
  bool shouldRepaint(ClockPainter old) =>
      old.time != time || old.showHour != showHour || old.rim != rim;
}

class ClockFace extends StatelessWidget {
  const ClockFace(this.time, {super.key, this.size, this.showHour = false});
  final ClockTime time;
  final double? size;
  final bool showHour;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(
      size: Size.infinite,
      painter: ClockPainter(time, showHour: showHour),
    ),
  );
}
