import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/paper.dart';

/// 색종이 동전: 실제 동전 무늬 없이 숫자만 크게. 금액마다 색과 크기가 다르고,
/// 앱에서 모으는 노란 코인과 헷갈리지 않게 노란색은 쓰지 않는다.
class MoneyPainter extends CustomPainter {
  const MoneyPainter(this.won);
  final int won;

  static (Color, double) look(int won) => switch (won) {
    10 => (const Color(0xFFE9694A), .82),
    50 => (const Color(0xFF2FA675), .88),
    100 => (const Color(0xFF3A8FEF), .94),
    _ => (const Color(0xFF8A63F0), 1),
  };

  @override
  void paint(Canvas c, Size s) {
    final (color, scale) = look(won);
    final r = min(s.width, s.height) / 2 * scale;
    c.save();
    c.translate(s.width / 2, s.height / 2);
    c.scale(r / 50);
    cutPaper(
      c,
      Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 49)),
      color,
      shade: const Offset(0, 4),
    );
    c.drawCircle(
      const Offset(0, -2),
      39,
      paper(Color.lerp(color, Colors.white, .22)!),
    );
    final tp = TextPainter(
      text: TextSpan(
        text: '$won',
        style: TextStyle(
          fontFamily: 'Jua',
          fontSize: won < 100 ? 50 : 41,
          height: 1,
          color: Colors.white,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, Offset(-tp.width / 2, -tp.height / 2 + 1));
    tp.dispose();
    c.restore();
  }

  @override
  bool shouldRepaint(MoneyPainter old) => old.won != won;
}

/// 동전 여러 개를 자리에 꽉 차게 (옆으로, 위아래로, 두 개면 비스듬히 중 가장 크게).
/// [step]개까지 짚으면 짚은 동전이 커진다.
class MoneyRow extends StatelessWidget {
  const MoneyRow(this.coins, {super.key, this.step = 0});
  final List<int> coins;
  final int step;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final n = coins.length;
      final (w, h) = (c.maxWidth, c.maxHeight);
      final row = min(h, w / n), column = min(w, h / n);
      final slant = n == 2 ? min(w, h) * .57 : 0.0;
      final size = max(row, max(column, slant)) * .94;
      final items = [
        for (final (i, won) in coins.indexed)
          AnimatedScale(
            scale: step == 0 ? .94 : (i < step ? 1 : .78),
            duration: const Duration(milliseconds: 220),
            child: CustomPaint(
              size: Size.square(size),
              painter: MoneyPainter(won),
            ),
          ),
      ];
      if (slant > max(row, column)) {
        return Center(
          child: SizedBox.square(
            dimension: min(w, h),
            child: Stack(
              children: [
                Align(alignment: Alignment.topLeft, child: items[0]),
                Align(alignment: Alignment.bottomRight, child: items[1]),
              ],
            ),
          ),
        );
      }
      const center = MainAxisAlignment.center;
      return row >= column
          ? Row(mainAxisAlignment: center, children: items)
          : Column(mainAxisAlignment: center, children: items);
    },
  );
}
