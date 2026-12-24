import 'dart:math';

import 'package:flutter/material.dart';

import '../core/palette.dart';
import '../services/audio_service.dart';
import 'common.dart';

/// 주사위 단추 ("아무거나 지어 줘"): 글을 못 읽는 아이도 눌러서 이름을 받을 수 있게.
/// 누를 때마다 주사위가 한 바퀴 구르며 눈이 바뀐다. 꾹 누르면 이름표([label])를 말한다 ([ButtonVoice]).
class DiceButton extends StatefulWidget {
  const DiceButton({
    super.key,
    required this.onRoll,
    required this.label,
    this.size = 62,
  });

  final VoidCallback onRoll;
  final String label;
  final double size;

  @override
  State<DiceButton> createState() => _DiceButtonState();
}

class _DiceButtonState extends State<DiceButton> {
  int _rolls = 0;

  void _roll() {
    setState(() => _rolls++);
    widget.onRoll();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return Pressable(
      onTap: _roll,
      sound: Sfx.poke,
      semanticLabel: widget.label,
      child: Container(
        width: s,
        height: s,
        decoration: Raised.box(
          Palette.yellow,
          shape: BoxShape.circle,
          edge: Palette.yellowDeep,
          line: Raised.yellowLine,
        ),
        padding: EdgeInsets.all(s * .17),
        child: TweenAnimationBuilder<double>(
          key: ValueKey(_rolls),
          tween: Tween(begin: _rolls == 0 ? 1 : 0, end: 1),
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutBack,
          builder: (_, t, _) => Transform.rotate(
            angle: -.18 + (1 - t) * 2 * pi,
            child: CustomPaint(painter: DicePainter(1 + (_rolls + 4) % 6)),
          ),
        ),
      ),
    );
  }
}

/// 둥근 흰 주사위 한 면 ([pips]: 1~6)
class DicePainter extends CustomPainter {
  const DicePainter(this.pips);
  final int pips;

  static const _spots = <int, List<Offset>>{
    1: [Offset(.5, .5)],
    2: [Offset(.27, .27), Offset(.73, .73)],
    3: [Offset(.27, .27), Offset(.5, .5), Offset(.73, .73)],
    4: [Offset(.27, .27), Offset(.73, .27), Offset(.27, .73), Offset(.73, .73)],
    5: [
      Offset(.27, .27),
      Offset(.73, .27),
      Offset(.5, .5),
      Offset(.27, .73),
      Offset(.73, .73),
    ],
    6: [
      Offset(.27, .25),
      Offset(.73, .25),
      Offset(.27, .5),
      Offset(.73, .5),
      Offset(.27, .75),
      Offset(.73, .75),
    ],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final d = min(size.width, size.height);
    final box = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: d,
      height: d,
    );
    final rr = RRect.fromRectAndRadius(box, Radius.circular(d * .24));
    canvas.drawRRect(
      rr.shift(Offset(0, d * .06)),
      Paint()..color = Palette.panelEdge,
    );
    canvas.drawRRect(rr, Paint()..color = Colors.white);
    canvas.drawRRect(
      rr,
      Paint()
        ..color = Palette.text
        ..style = PaintingStyle.stroke
        ..strokeWidth = d * .07,
    );
    final ink = Paint()..color = pips == 1 ? Palette.pink : Palette.text;
    for (final o in _spots[pips.clamp(1, 6)]!) {
      canvas.drawCircle(
        box.topLeft + Offset(o.dx * d, o.dy * d),
        d * (pips == 1 ? .14 : .085),
        ink,
      );
    }
  }

  @override
  bool shouldRepaint(DicePainter old) => old.pips != pips;
}
