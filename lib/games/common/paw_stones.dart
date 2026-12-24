import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/palette.dart';
import '../../l10n/l10n.dart';

/// 놀이 화면 아래 모래 길의 발자국 돌 (시안3). 맞힐 때마다 돌 하나에 발자국이 찍히고,
/// 오른쪽 끝에는 골인 깃발이 서 있다. 다 맞히면 깃발이 한 번 통 튀어 오른다.
class PawStones extends StatelessWidget {
  const PawStones({
    super.key,
    required this.total,
    required this.done,
    this.color = Palette.pink,
  });

  final int total;
  final int done;

  /// 찍힌 발자국 색 (놀이마다 자기 색)
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.common_progress(total, done),
    child: LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth, h = c.maxHeight;
        final flagW = h * .8;
        final span = max(0.0, w - flagW - 8);
        final slot = span / max(1, total);
        final stoneW = min(slot * .78, h * 1.5);
        final stoneH = min(stoneW * .5, h * .62);
        final arrived = done >= total;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            for (var i = 0; i < total; i++)
              Positioned(
                left: slot * i + (slot - stoneW) / 2,
                top: (h - stoneH) / 2 + h * .06,
                width: stoneW,
                height: stoneH,
                child: PawStone(lit: i < done, color: color),
              ),
            Positioned(
              right: 0,
              bottom: h * .14,
              width: flagW,
              height: h * .98,
              child: TweenAnimationBuilder<double>(
                key: ValueKey(arrived),
                tween: Tween(begin: arrived ? 0 : 1, end: 1),
                duration: const Duration(milliseconds: 700),
                builder: (_, t, child) => Transform.scale(
                  scale: 1 + sin(t * pi) * .35,
                  alignment: Alignment.bottomCenter,
                  child: child,
                ),
                child: CustomPaint(painter: _GoalFlagPainter(color: color)),
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// 발자국 돌 하나. [lit]이면 놀이 색 발자국이 찍혀 있고, 찍히는 순간 한 번 통 커졌다 돌아온다.
class PawStone extends StatelessWidget {
  const PawStone({super.key, required this.lit, this.color = Palette.pink});
  final bool lit;
  final Color color;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    key: ValueKey(lit),
    tween: Tween(begin: lit ? 0 : 1, end: 1),
    duration: const Duration(milliseconds: 450),
    builder: (_, t, child) =>
        Transform.scale(scale: 1 + sin(t * pi) * .22, child: child),
    child: CustomPaint(
      painter: _StonePainter(lit: lit, color: color),
    ),
  );
}

class _StonePainter extends CustomPainter {
  const _StonePainter({required this.lit, required this.color});
  final bool lit;
  final Color color;

  @override
  void paint(Canvas c, Size s) {
    final r = Offset.zero & s;
    // 돌 아래 그림자 → 돌 → 테두리
    c.drawOval(
      r.shift(Offset(0, s.height * .1)),
      Paint()..color = const Color(0x22B08A3C),
    );
    c.drawOval(
      r,
      Paint()..color = lit ? Colors.white : const Color(0xFFF4ECD6),
    );
    c.drawOval(
      r.deflate(1.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = lit ? color : const Color(0xFFDCCCA4),
    );
    // 발자국
    final u = s.height / 34;
    final o = r.center + Offset(0, u * 1.5);
    final p = Paint()..color = lit ? color : const Color(0xFFDCCFAF);
    c.drawOval(
      Rect.fromCenter(
        center: o + Offset(0, u * 3),
        width: 13 * u,
        height: 10 * u,
      ),
      p,
    );
    for (final d in const [
      Offset(-7.5, -4),
      Offset(-3, -8.5),
      Offset(3, -8.5),
      Offset(7.5, -4),
    ]) {
      c.drawCircle(o + d * u, 2.9 * u, p);
    }
  }

  @override
  bool shouldRepaint(_StonePainter old) => old.lit != lit || old.color != color;
}

/// 골인 깃발: 막대와 놀이 색 세모 깃발
class _GoalFlagPainter extends CustomPainter {
  const _GoalFlagPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas c, Size s) {
    final x = s.width * .3;
    final pole = Paint()
      ..color = const Color(0xFF5B8FD9)
      ..strokeWidth = max(3.0, s.width * .07)
      ..strokeCap = StrokeCap.round;
    c.drawLine(Offset(x, s.height), Offset(x, s.height * .04), pole);
    final flag = Path()
      ..moveTo(x, s.height * .04)
      ..lineTo(s.width * .98, s.height * .2)
      ..lineTo(x, s.height * .38)
      ..close();
    c.drawPath(flag, Paint()..color = const Color(0xFFF2584A));
    c.drawPath(
      flag,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFFC63C2E),
    );
  }

  @override
  bool shouldRepaint(_GoalFlagPainter old) => old.color != color;
}

/// 발자국 돌이 놓이는 모래 길 (위쪽이 살짝 물결진 띠, 화면 끝까지)
class SandPathPainter extends CustomPainter {
  const SandPathPainter();

  @override
  void paint(Canvas c, Size s) {
    final top = s.height * .1;
    final path = Path()..moveTo(0, top + 6);
    const waves = 6;
    for (var i = 0; i < waves; i++) {
      final x0 = s.width * i / waves, x1 = s.width * (i + 1) / waves;
      path.quadraticBezierTo(
        (x0 + x1) / 2,
        i.isEven ? top - 6 : top + 10,
        x1,
        top + 6,
      );
    }
    path
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    c.drawPath(
      path.shift(const Offset(0, -4)),
      Paint()..color = const Color(0xFFFFE9A8),
    );
    c.drawPath(path, Paint()..color = const Color(0xFFFFF0C4));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
