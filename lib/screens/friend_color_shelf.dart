import 'dart:math';

import 'package:flutter/material.dart';

import '../character/friend_art.dart';
import '../core/palette.dart';
import '../data/friend_colors.dart';
import '../l10n/l10n.dart';
import '../l10n/phrases.dart';
import '../services/audio_service.dart';
import '../services/game_state.dart';
import '../shop/item_widgets.dart';
import '../theme/app_widgets.dart';
import '../widgets/common.dart';

/// 내 캐릭터 '색깔' 탭 (2027-01-02 사용자 결정, 시안 1): 흰 판 위에 72px 색 동그라미.
/// 맨 앞은 '원래'(공짜), 그 뒤로 이 친구가 고를 수 있는 색 ([FriendColors.forFriend]).
/// - 가진 색(원래 포함)을 누르면 바로 칠하고 "분홍색으로 칠했어요!"
/// - 안 가진 색은 동그라미 아래에 코인 값. 누르면 사기 확인 → 놀이 코인으로 사서 바로 칠한다.
///   코인이 모자라면 "분홍색은 코인 10개가 필요해요. 놀이하면서 모아 볼까요?" (아무것도 바뀌지 않는다)
/// - 지금 칠한 색은 노란 테두리 + 체크.
/// 자리가 좁으면(568×320) 줄을 바꿔 3개 + 2개.
class FriendColorShelf extends StatefulWidget {
  const FriendColorShelf({super.key, required this.onChanged});

  /// 색이 바뀌었을 때 (친구가 폴짝)
  final VoidCallback onChanged;

  /// 동그라미 크기 (터치 칸 72px)
  static const double dot = 72;
  static const double gap = 12;

  /// 색 동그라미 key (테스트용): 'color-original', 'color-pink' …
  static Key dotKey(String? id) => ValueKey('color-${id ?? 'original'}');

  /// 코인이 모자랄 때 보이는 안내 (테스트용)
  static const needKey = ValueKey('color-need-coins');

  @override
  State<FriendColorShelf> createState() => _FriendColorShelfState();
}

class _FriendColorShelfState extends State<FriendColorShelf> {
  /// 코인이 모자라 못 산 색 (안내를 보여 준다)
  FriendColor? wanted;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final z = state.zodiac;
    final colors = FriendColors.forFriend(z);
    final current = state.colorOf(z);
    return LayoutBuilder(
      builder: (context, c) {
        const pad = 14.0, dot = FriendColorShelf.dot;
        const gap = FriendColorShelf.gap;
        final n = colors.length + 1;
        final perRow = max(
          1,
          min(n, ((c.maxWidth - 2 * pad + gap) / (dot + gap)).floor()),
        );
        // 한 줄에 다 안 들어가면 고르게 나눈다 (5개 → 3 + 2)
        final rows = (n / perRow).ceil();
        final cols = (n / rows).ceil();
        final dots = [
          _dot(
            state,
            null,
            FriendColors.originals[z]!,
            selected: current == null,
          ),
          for (final fc in colors)
            _dot(state, fc, fc.color, selected: current?.id == fc.id),
        ];
        // 코인 안내까지 높이가 모자라면(568×320) 통째로 조금 줄인다 (동그라미는 60px 이상 남는다)
        return Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  decoration: appBox(
                    color: AppColors.card,
                    radius: AppRadius.card,
                  ),
                  padding: const EdgeInsets.all(pad),
                  child: SizedBox(
                    width: cols * dot + (cols - 1) * gap,
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: gap,
                      runSpacing: gap,
                      children: dots,
                    ),
                  ),
                ),
                if (wanted != null) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: cols * dot + (cols - 1) * gap + 2 * pad,
                    child: _NeedCoins(coins: state.coins),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _dot(
    GameState state,
    FriendColor? fc,
    Color color, {
    required bool selected,
  }) {
    final z = state.zodiac;
    final owned = state.ownsFriendColor(z, fc?.id);
    final name = fc?.name ?? context.l10n.character_colorOriginal;
    return Pressable(
      key: FriendColorShelf.dotKey(fc?.id),
      onTap: () => _choose(state, fc),
      semanticLabel: owned
          ? name
          : context.l10n.shop_tilePrice(name, FriendColors.price),
      child: ColorDot(
        color: color,
        size: FriendColorShelf.dot,
        selected: selected,
        price: owned ? null : FriendColors.price,
        label: fc == null ? context.l10n.character_colorOriginal : null,
      ),
    );
  }

  Future<void> _choose(GameState state, FriendColor? fc) async {
    if (state.ownsFriendColor(state.zodiac, fc?.id)) {
      setState(() => wanted = null);
      final changed = await state.setFriendColor(fc?.id);
      state.audio.say(
        fc == null
            ? Phrases.current.friendColorOriginal
            : Phrases.current.paintedWith(fc.paint),
      );
      if (changed) widget.onChanged();
      return;
    }
    final col = fc!;
    if (state.coins < FriendColors.price) {
      // 결제 화면 대신 놀이로 모으자고 안내한다
      setState(() => wanted = col);
      state.audio.say(
        Phrases.current.paintNeedsCoinsAsk(col.paint, FriendColors.price),
      );
      return;
    }
    setState(() => wanted = null);
    final z = state.zodiac;
    final look = state.lookOf(z).withTint(col.color);
    final yes = await confirmBuy(
      context,
      col.name,
      FriendColors.price,
      SizedBox(
        width: 110,
        height: 132,
        child: CustomPaint(
          painter: FriendPainter(z, outfit: look.outfit, tint: look.tint),
        ),
      ),
    );
    if (!yes || !mounted) return;
    if (await state.buyFriendColor(col.id) == PurchaseResult.ok) {
      state.audio.play(Sfx.buy);
      state.audio.say(Phrases.current.paintedWith(col.paint));
      widget.onChanged();
    }
  }
}

/// 색 동그라미 하나: 흰 테두리 안에 색. 고른 것은 노란 굵은 테두리 + 체크,
/// 안 가진 것은 아래에 코인 값, '원래'는 가운데에 작은 글씨.
class ColorDot extends StatelessWidget {
  const ColorDot({
    super.key,
    required this.color,
    required this.size,
    this.selected = false,
    this.price,
    this.label,
  });

  final Color color;
  final double size;
  final bool selected;
  final int? price;
  final String? label;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: selected ? Palette.yellow : Colors.white,
            border: Border.all(
              color: selected ? Palette.yellowDeep : Palette.panelEdge,
              width: selected ? 4 : 3,
            ),
          ),
        ),
        Container(
          width: size * .72,
          height: size * .72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            border: Border.all(color: const Color(0xFF5A2A16), width: 2.5),
          ),
          alignment: Alignment.center,
          child: label == null
              ? null
              : Padding(
                  padding: EdgeInsets.all(size * .08),
                  child: FitBox(
                    child: Text(
                      label!,
                      style: const TextStyle(
                        fontSize: AppText.caption,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                ),
        ),
        if (selected)
          Icon(Icons.check_rounded, color: Colors.white, size: size * .5),
        if (price != null)
          Positioned(
            bottom: -4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: Palette.panel,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Palette.panelEdge, width: 1.5),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CoinIcon(size: size * .22),
                  const SizedBox(width: 2),
                  Text(
                    '$price',
                    style: TextStyle(
                      fontSize: size * .2,
                      color: Palette.coinDeep,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

/// 코인이 모자랄 때: 코인 그림 + "놀이하면서 코인을 모아요 (3/10)"
class _NeedCoins extends StatelessWidget {
  const _NeedCoins({required this.coins});
  final int coins;

  @override
  Widget build(BuildContext context) => SizedBox(
    key: FriendColorShelf.needKey,
    height: 40,
    child: FitBox(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CoinIcon(size: 28),
          const SizedBox(width: 6),
          Text(
            context.l10n.shop_needCoins(coins, FriendColors.price),
            style: const TextStyle(
              fontSize: TextSizes.label,
              color: Palette.textSoft,
            ),
          ),
        ],
      ),
    ),
  );
}

/// '색깔' 탭 그림: 네 가지 색 동그라미 (시안 1)
class ColorTabIcon extends StatelessWidget {
  const ColorTabIcon({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 56,
    height: 56,
    child: CustomPaint(painter: _ColorTabPainter()),
  );
}

class _ColorTabPainter extends CustomPainter {
  const _ColorTabPainter();

  static const _colors = [
    Color(0xFFFF6F61),
    Color(0xFF5EDBB4),
    Color(0xFF7CC4FF),
    Color(0xFFC3B2FF),
  ];

  @override
  void paint(Canvas c, Size s) {
    final r = min(s.width, s.height) * .26;
    final line = Paint()
      ..color = const Color(0xFF5A2A16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .16;
    final centers = [
      Offset(s.width * .3, s.height * .3),
      Offset(s.width * .7, s.height * .3),
      Offset(s.width * .3, s.height * .7),
      Offset(s.width * .7, s.height * .7),
    ];
    for (var i = 0; i < 4; i++) {
      c.drawCircle(centers[i], r, Paint()..color = _colors[i]);
      c.drawCircle(centers[i], r, line);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
