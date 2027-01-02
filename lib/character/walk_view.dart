import 'dart:math';

import 'package:flutter/material.dart';

import '../data/item_catalog.dart';
import '../widgets/common.dart';
import 'friend_art.dart';
import 'zodiac.dart';

/// 이동하는 친구: 정면 그림 그대로 옆으로 통통 뛰며 간다 (옆모습 그림 없음, 2026-12-24).
/// 크기는 [CharacterView]와 같다 (size x size*1.2).
/// [step]은 걸음 주기(0~1): 0.5마다 한 번 통통. [still]이면 뛰지 않고 미끄러지듯 간다 (움직임 줄이기).
class WalkView extends StatelessWidget {
  const WalkView({
    super.key,
    required this.equipped,
    required this.step,
    this.size = 200,
    this.zodiac,
    this.still = false,
  });

  /// 장착 아이템 (옷 상점을 닫아서 그리지 않는다)
  final Map<ItemSlot, String> equipped;
  final double step;
  final double size;
  final Zodiac? zodiac;
  final bool still;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.maybeOf(context);
    final z = zodiac ?? state!.zodiac;
    return SizedBox(
      width: size,
      height: size * 1.2,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: WalkPainter(
            zodiac: z,
            step: step,
            still: still,
            // 가는 동안은 꾸민 모습만 (곁 소품은 땅에 두는 물건이라 들고 가지 않는다)
            outfit: state?.lookOf(z).outfit ?? false,
            tint: state?.lookOf(z).tint,
          ),
        ),
      ),
    );
  }
}

/// 통통 뛰며 가는 정면 그림. 캐릭터 좌표 200 x 240을 칸에 맞춘다 (발바닥 [FriendArt.feet]).
class WalkPainter extends CustomPainter {
  WalkPainter({
    required this.zodiac,
    required this.step,
    this.still = false,
    this.outfit = false,
    this.tint,
  }) : super(repaint: FriendArt.revision);

  final Zodiac zodiac;

  /// 꾸민 모습 그림으로 그린다
  final bool outfit;

  /// 친구 색 바꾸기 색 (null이면 원래 색)
  final Color? tint;
  final double step;
  final bool still;

  /// 통통 높이 (캐릭터 좌표): 걸음마다(0.5) 한 번 떠올랐다 내려온다
  static const double hopHeight = 12;

  /// [step]일 때 땅에서 뜬 높이 (0~[hopHeight])
  static double hop(double step) => sin(step * 2 * pi).abs() * hopHeight;

  /// 좌우로 살짝 기우뚱 (라디안): 한 번은 왼발, 한 번은 오른발에 실린 듯
  static double tilt(double step) => sin(step * 2 * pi) * .06;

  @override
  void paint(Canvas canvas, Size size) {
    const d = FriendPainter.design;
    final s = min(size.width / d.width, size.height / d.height);
    final ox = (size.width - d.width * s) / 2;
    final oy = (size.height - d.height * s) / 2;
    final lift = still ? 0.0 : hop(step);
    // 그림자는 땅에 그대로, 뜰수록 작고 옅게
    final shade = 1 - lift / hopHeight * .35;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(ox + FriendArt.feet.dx * s, oy + FriendArt.feet.dy * s),
        width: 92 * s * shade,
        height: 11 * s * shade,
      ),
      Paint()..color = Color.fromRGBO(62, 42, 32, .11 * shade),
    );
    canvas
      ..save()
      ..translate(ox, oy)
      ..scale(s)
      ..translate(FriendArt.feet.dx, FriendArt.feet.dy - lift);
    if (!still) {
      canvas.rotate(tilt(step));
      // 땅에 닿는 순간 살짝 눌렸다가 뜨면서 늘어난다 (말랑한 몸)
      final squash = 1 + (lift / hopHeight - .3) * .06;
      canvas.scale(1 / squash, squash);
    }
    canvas.translate(-FriendArt.feet.dx, -FriendArt.feet.dy);
    FriendArt.paintStanding(canvas, zodiac, outfit: outfit, tint: tint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(WalkPainter old) =>
      old.zodiac != zodiac ||
      old.step != step ||
      old.still != still ||
      old.outfit != outfit ||
      old.tint != tint;
}
