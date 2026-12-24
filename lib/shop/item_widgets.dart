import 'dart:math';

import 'package:flutter/material.dart';

import '../character/friend_art.dart';
import '../character/item_thumb.dart';
import '../character/zodiac.dart';
import '../core/palette.dart';
import '../data/friend_decor.dart';
import '../data/item_catalog.dart';
import '../games/common/scene_game.dart';
import '../l10n/l10n.dart';
import '../widgets/big_lock.dart';
import '../widgets/common.dart';
import '../widgets/paged_grid.dart';

/// 테마 탭 (탈것 + 옷 테마들). null이 탈것 탭.
/// 옆으로 밀기 대신, 다 안 들어가면 큰 화살표로 한 쪽씩 넘긴다.
class ThemeTabs extends StatelessWidget {
  const ThemeTabs({super.key, required this.selected, required this.onSelect});

  final OutfitTheme? selected;
  final ValueChanged<OutfitTheme?> onSelect;

  @override
  Widget build(BuildContext context) {
    final tabs = <OutfitTheme?>[null, ...OutfitTheme.values];
    return SizedBox(
      height: 78,
      child: PagedGrid(
        itemCount: tabs.length,
        initialIndex: tabs.indexOf(selected).clamp(0, tabs.length - 1),
        minCellWidth: 72,
        minCellHeight: 72,
        maxCellWidth: 104,
        maxRows: 1,
        gap: 8,
        arrowSize: 64,
        arrowBuilder: FlatPageArrow.new,
        itemBuilder: (context, i) {
          final t = tabs[i];
          final on = t == selected;
          return Pressable(
            onTap: () => onSelect(t),
            // 꾹 누르면 그 테마의 대표 물건 이름 ("로봇 헬멧")
            onLongPress: t == null
                ? null
                : () =>
                      AppScope.read(context).audio
                          .say(ItemCatalog.byId(t.sampleId)!.name),
            semanticLabel: t?.label ?? context.l10n.shop_vehicles,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              // 고른 탭은 진한 노랑 면(테두리 자리) 안에 밝은 노랑 면.
              // 외곽선 대신 같은 계열의 진한 색 면이 둘레를 감싼다.
              decoration: ShopStyle.tab(selected: on),
              padding: const EdgeInsets.all(ShopStyle.tabRing),
              child: Container(
                decoration: BoxDecoration(
                  color: on ? ShopStyle.tabOn : ShopStyle.surface,
                  borderRadius: BorderRadius.circular(
                    Radii.md - ShopStyle.tabRing / 2,
                  ),
                ),
                child: Column(
                  children: [
                    Expanded(
                      child: FitBox(
                        child: t == null
                            ? const SizedBox(
                                width: 60,
                                height: 40,
                                child: Icon(
                                  Icons.directions_car_rounded,
                                  size: 40,
                                  color: ShopStyle.carIcon,
                                ),
                              )
                            : ItemThumb(
                                item: ItemCatalog.byId(t.sampleId)!,
                                size: 46,
                              ),
                      ),
                    ),
                    FitBox(
                      child: Text(
                        t?.label ?? context.l10n.shop_vehicles,
                        style: const TextStyle(
                          fontSize: TextSizes.small,
                          color: Palette.text,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 상점·내 캐릭터 오른쪽 위의 몇 안 되는 탭 (탈것 / 친구 꾸미기). 모양은 [ThemeTabs]와 같다.
/// 탭이 적어서 쪽 넘기기 없이 왼쪽부터 놓는다.
class SectionTabs extends StatelessWidget {
  const SectionTabs({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onSelect,
  });

  /// (그림, 이름) 목록
  final List<(Widget, String)> tabs;
  final int selected;
  final ValueChanged<int> onSelect;

  static const height = 78.0;
  static const cellWidth = 104.0;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Row(
      children: [
        for (var i = 0; i < tabs.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          SizedBox(
            width: cellWidth,
            child: Pressable(
              onTap: () => onSelect(i),
              semanticLabel: tabs[i].$2,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                decoration: ShopStyle.tab(selected: i == selected),
                padding: const EdgeInsets.all(ShopStyle.tabRing),
                child: Container(
                  decoration: BoxDecoration(
                    color: i == selected ? ShopStyle.tabOn : ShopStyle.surface,
                    borderRadius: BorderRadius.circular(
                      Radii.md - ShopStyle.tabRing / 2,
                    ),
                  ),
                  padding: const EdgeInsets.only(top: 2),
                  child: Column(
                    children: [
                      Expanded(child: FitBox(child: tabs[i].$1)),
                      FitBox(
                        child: Text(
                          tabs[i].$2,
                          style: const TextStyle(
                            fontSize: TextSizes.small,
                            color: Palette.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );

  /// 탈것 탭 그림
  static const Widget vehicleIcon = SizedBox(
    width: 60,
    height: 40,
    child: Icon(
      Icons.directions_car_rounded,
      size: 40,
      color: ShopStyle.carIcon,
    ),
  );

  /// 친구 꾸미기 탭 그림: 꾸민 모습의 내 친구
  static Widget friendIcon(Zodiac z) => SizedBox(
    width: 44,
    height: 48,
    child: CustomPaint(painter: DecorThumbPainter(z, outfit: true)),
  );
}

/// 물건 칸의 상태. 칸 아래 색 띠 하나로 한눈에 구분한다.
/// 노랑 + 코인 값 = 살 수 있음, 분홍 하트 = 가지고 있음, 초록 체크 = 입고(타고) 있음, 회색 자물쇠 = 잠김.
enum GoodsState { price, owned, inUse, locked }

/// 상점·내 캐릭터의 물건 한 칸 (옷·탈것 공통): 위에 그림, 아래에 상태 띠
class GoodsTile extends StatelessWidget {
  const GoodsTile({
    super.key,
    required this.art,
    required this.state,
    required this.selected,
    required this.onTap,
    required this.label,
    this.price = 0,
    this.greenRing = false,
  });

  /// 고른 칸 둘레를 초록으로 (입은 꾸미기: 초록 테두리 + 체크)
  final bool greenRing;

  final Widget art;
  final GoodsState state;
  final bool selected;
  final VoidCallback onTap;

  /// 화면 읽기용 이름
  final String label;
  final int price;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    semanticLabel: label,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: ShopStyle.tile(selected: selected, green: greenRing),
      padding: const EdgeInsets.all(ShopStyle.tabRing),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.lg - ShopStyle.tabRing),
        child: ColoredBox(
          color: ShopStyle.surface,
          child: LayoutBuilder(
            builder: (context, c) {
              final band = (c.biggest.shortestSide * .24).clamp(22.0, 44.0);
              return Column(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(Gaps.xs),
                      child: art,
                    ),
                  ),
                  ColoredBox(
                    color: switch (state) {
                      GoodsState.price => ShopStyle.priceBg,
                      GoodsState.owned => Palette.pinkSoft,
                      GoodsState.inUse => ShopStyle.mint,
                      GoodsState.locked => Palette.inset,
                    },
                    child: SizedBox(
                      width: double.infinity,
                      height: band,
                      child: Center(child: _mark(band)),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );

  Widget _mark(double band) => switch (state) {
    GoodsState.price => FitBox(
      child: PriceTag(price: price, height: band),
    ),
    GoodsState.owned => Icon(
      Icons.favorite_rounded,
      color: ShopStyle.pinkDeep,
      size: band * .8,
    ),
    GoodsState.inUse => Icon(
      Icons.check_circle_rounded,
      color: Palette.text,
      size: band * .84,
    ),
    GoodsState.locked => SizedBox(
      width: band * .72,
      height: band * .86,
      child: const BigLock(),
    ),
  };
}

/// 옷 한 칸
class ItemTile extends StatelessWidget {
  const ItemTile({
    super.key,
    required this.item,
    required this.selected,
    required this.owned,
    required this.equipped,
    required this.onTap,
    this.locked = false,
  });

  /// 1회 해금이 있어야 살 수 있는 물건: 가격 대신 자물쇠 그림만 (결제 기능이 켜졌을 때만)
  final bool locked;

  final Item item;
  final bool selected;
  final bool owned;
  final bool equipped;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GoodsTile(
    onTap: onTap,
    selected: selected,
    price: item.price,
    state: equipped
        ? GoodsState.inUse
        : owned
        ? GoodsState.owned
        : locked
        ? GoodsState.locked
        : GoodsState.price,
    label: owned
        ? context.l10n.shop_tileOwned(item.name)
        : locked
        ? context.l10n.shop_tileLocked(item.name)
        : context.l10n.shop_tilePrice(item.name, item.price),
    art: LayoutBuilder(
      builder: (context, c) => Center(
        child: ItemThumb(item: item, size: max(1, c.biggest.shortestSide)),
      ),
    ),
  );
}

/// 친구 전용 꾸미기 한 칸 (꾸민 모습·곁 소품)
class DecorTile extends StatelessWidget {
  const DecorTile({
    super.key,
    required this.decor,
    required this.selected,
    required this.owned,
    required this.worn,
    required this.onTap,
    this.greenRing = false,
  });

  final FriendDecor decor;
  final bool selected;
  final bool owned;
  final bool worn;
  final VoidCallback onTap;

  /// 고른 칸을 초록 테두리로 (내 캐릭터: 입은 것)
  final bool greenRing;

  @override
  Widget build(BuildContext context) => GoodsTile(
    onTap: onTap,
    selected: selected,
    greenRing: greenRing,
    price: decor.price,
    state: worn
        ? GoodsState.inUse
        : owned
        ? GoodsState.owned
        : GoodsState.price,
    label: worn
        ? context.l10n.decor_wearing(decor.name)
        : owned
        ? context.l10n.shop_tileOwned(decor.name)
        : context.l10n.shop_tilePrice(decor.name, decor.price),
    art: CustomPaint(
      size: Size.infinite,
      painter: DecorThumbPainter(
        decor.zodiac,
        outfit: decor.kind == DecorKind.outfit,
      ),
    ),
  );
}

/// 물건 칸 묶음: 남은 자리를 고르게 채운다 (밀어서 보기 없음, 넘치면 큰 화살표)
class GoodsShelf extends StatelessWidget {
  const GoodsShelf({
    super.key,
    required this.count,
    required this.itemBuilder,
    this.maxCellHeight = maxHeight,
  });
  final int count;

  /// 탈것처럼 가로로 긴 그림은 칸이 너무 길쭉해지지 않게 낮춘다
  final double maxCellHeight;
  final IndexedWidgetBuilder itemBuilder;

  /// 칸 크기 (가장 작게 ~ 가장 크게). 아이 손가락 기준(60px) 이상.
  static const minWidth = 64.0;
  static const minHeight = 60.0;
  static const maxWidth = 250.0;
  static const maxHeight = 300.0;

  /// 쪽 넘기는 화살표 크기 (좁은 칸에서도 옷이 두 개씩 보이게 조금 작게)
  static const arrowSize = 60.0;
  static const gap = 10.0;

  @override
  Widget build(BuildContext context) => PagedGrid(
    itemCount: count,
    minCellWidth: minWidth,
    minCellHeight: minHeight,
    maxCellWidth: maxWidth,
    maxCellHeight: maxCellHeight,
    arrowSize: arrowSize,
    arrowBuilder: FlatPageArrow.new,
    gap: gap,
    balanced: true,
    itemBuilder: itemBuilder,
  );
}

/// 상점과 내 캐릭터가 함께 쓰는 뼈대.
/// 왼쪽: 위 줄([top]), 언덕 위에 선 내 친구([stage]), 버튼([action]).
/// 오른쪽: 테마 탭([tabs]) 아래로 물건 칸([shelf]).
class DressingPage extends StatelessWidget {
  const DressingPage({
    super.key,
    required this.top,
    required this.stage,
    required this.action,
    this.tabs,
    required this.shelf,
  });

  final Widget top;

  /// 쓸 수 있는 자리를 받아 내 친구(또는 탈것)를 그린다
  final Widget Function(BuildContext context, Size area) stage;
  final Widget action;

  /// 물건 칸 위의 탭 (없으면 물건 칸이 그 자리까지 쓴다)
  final Widget? tabs;
  final Widget shelf;

  /// 왼쪽에 선 내 친구의 크기
  static double characterSize(Size area) =>
      min(area.height / 1.2, area.width * .8).clamp(60.0, 340.0).toDouble();

  @override
  Widget build(BuildContext context) => LandscapePage(
    background: const SceneBackground(groundLevel: .76),
    child: Row(
      children: [
        Expanded(
          flex: 4,
          child: Column(
            children: [
              top,
              Expanded(
                child: LayoutBuilder(
                  builder: (context, c) => Align(
                    alignment: Alignment.bottomCenter,
                    child: stage(context, c.biggest),
                  ),
                ),
              ),
              const SizedBox(height: Gaps.xs),
              SizedBox(height: 66, child: action),
            ],
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          flex: 6,
          child: Column(
            children: [
              if (tabs case final tabs?) ...[tabs, const SizedBox(height: 10)],
              Expanded(child: shelf),
            ],
          ),
        ),
      ],
    ),
  );
}

/// 상점·내 캐릭터 위쪽의 납작한 둥근 아이콘 버튼
class FlatRoundButton extends StatelessWidget {
  const FlatRoundButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  static const size = 60.0;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    semanticLabel: label,
    child: Container(
      width: size,
      height: size,
      decoration: Raised.box(
        ShopStyle.surface,
        shape: BoxShape.circle,
        depth: 5,
      ),
      child: Icon(icon, size: size * .48, color: Palette.text),
    ),
  );
}

/// 구매 확인 창을 띄우고, "네"를 누르면 true.
Future<bool> confirmBuy(
  BuildContext context,
  String name,
  int price,
  Widget preview, {
  bool flat = false,
}) async {
  AppScope.read(context).audio.say(L10n.current.shop_buyAskSay(name));
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (_) =>
        BuyDialog(name: name, price: price, preview: preview, flat: flat),
  );
  return ok == true;
}

/// 구매 확인: 실수 구매 방지. 큰 ✔ / ✖ 그림 버튼.
class BuyDialog extends StatelessWidget {
  const BuyDialog({
    super.key,
    required this.name,
    required this.price,
    required this.preview,
    this.flat = false,
  });
  final String name;
  final int price;
  final Widget preview;

  /// 상점용 납작한 모양
  final bool flat;

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.transparent,
    insetPadding: const EdgeInsets.all(16),
    child: FitBox(
      child: _card(
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                preview,
                const SizedBox(height: 8),
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: TextSizes.title,
                    color: Palette.text,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    flat ? const FlatCoin(size: 28) : const CoinIcon(size: 28),
                    const SizedBox(width: 6),
                    Text(
                      context.l10n.shop_buyAsk(price),
                      style: const TextStyle(
                        fontSize: TextSizes.button,
                        color: Palette.textSoft,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(width: 28),
            DialogButton(
              icon: Icons.close_rounded,
              color: flat ? ShopStyle.no : const Color(0xFFBFCBDB),
              label: context.l10n.common_no,
              flat: flat,
              onTap: () => Navigator.of(context).pop(false),
            ),
            const SizedBox(width: 18),
            DialogButton(
              icon: Icons.check_rounded,
              color: flat ? ShopStyle.mint : Palette.mint,
              label: context.l10n.common_yes,
              flat: flat,
              onTap: () => Navigator.of(context).pop(true),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _card(Widget child) => flat
      ? Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: ShopStyle.surface,
            borderRadius: BorderRadius.circular(Radii.xl),
          ),
          child: child,
        )
      : CreamCard(padding: const EdgeInsets.all(22), child: child);
}

class DialogButton extends StatelessWidget {
  const DialogButton({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
    this.flat = false,
  });
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;
  final bool flat;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    semanticLabel: label,
    child: Container(
      width: 96,
      height: 96,
      decoration: Raised.box(color, shape: BoxShape.circle),
      child: Icon(icon, size: 60, color: Colors.white),
    ),
  );
}

/// 상점 전용 납작한(flat) 파스텔 모양: 외곽선·두꺼운 아래 그림자 없이 단색 면과 둥근 도형.
/// 공용 토큰(core/palette.dart)은 그대로 두고 상점에서만 쓴다.
class ShopStyle {
  ShopStyle._();

  /// 칸·탭·이름표의 바탕 (흰 종이)
  static const surface = Color(0xFFFFFFFF);

  /// 고른 테마 탭 (안쪽 면 · 둘레 면)
  static const tabOn = Color(0xFFFFE9A8);
  static const tabOnRing = Color(0xFFF5B92E);

  /// 탭 둘레 두께 (고른 탭은 진한 색, 안 고른 탭은 바탕색이라 보이지 않는다)
  static const tabRing = 4.0;

  /// 테마 탭 바깥 면
  /// 시안3: 누르는 칸은 모두 볼록 단추 (고른 탭은 노란 테두리)
  static BoxDecoration tab({required bool selected}) => Raised.box(
    selected ? tabOnRing : surface,
    radius: Radii.md,
    depth: 5,
    line: selected ? Raised.yellowLine : null,
  );

  /// 고른 물건 칸의 둘레 면
  static const tileOn = Color(0xFFF58FB0);

  /// 가격 배지 바탕·글자
  static const priceBg = Color(0xFFFFF0C4);
  static const priceText = Palette.text;

  /// 납작한 동전
  static const coin = Color(0xFFFFCB57);
  static const coinInner = Color(0xFFFFDE8C);
  static const coinMark = Color(0xFFE5A73A);

  /// 화살표·사기 버튼 (파스텔 노랑)
  static const yellow = Color(0xFFFFD66E);

  /// 탑승 버튼 (파스텔 민트)
  static const mint = Color(0xFF9ADBBE);
  static const mintDeep = Color(0xFF5DBE92);

  /// 꾸미기 버튼 (파스텔 크림 노랑)
  static const butter = Color(0xFFFFEDB5);

  static const pinkDeep = Color(0xFFF08AA8);
  static const no = Color(0xFFC6D2E0);
  static const carIcon = Color(0xFFF58C80);

  /// 아이템·탈것 칸
  static BoxDecoration tile({required bool selected, bool green = false}) =>
      Raised.box(
        selected ? (green ? mintDeep : tileOn) : surface,
        radius: Radii.lg,
        line: selected
            ? (green ? const Color(0xFF3E9A70) : const Color(0xFFD9506F))
            : null,
      );

  /// 알약 모양 면
  static BoxDecoration pill(Color color, double height) =>
      Raised.box(color, radius: height / 2);

  /// 누르지 않는 알약 (가격 배지)
  static BoxDecoration flatPill(Color color, double height) => BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(height / 2),
  );
}

/// 외곽선 없는 납작한 동전 (단색 원 두 겹 + 새싹 점)
class FlatCoin extends StatelessWidget {
  const FlatCoin({super.key, this.size = 36});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: const CustomPaint(painter: _FlatCoinPainter()),
  );
}

class _FlatCoinPainter extends CustomPainter {
  const _FlatCoinPainter();

  @override
  void paint(Canvas c, Size s) {
    final r = s.width / 2;
    final o = Offset(r, r);
    c.drawCircle(o, r, Paint()..color = ShopStyle.coin);
    c.drawCircle(o, r * .68, Paint()..color = ShopStyle.coinInner);
    final mark = Paint()..color = ShopStyle.coinMark;
    // 새싹: 동그란 잎 두 장 + 짧은 줄기 (모두 단색 면)
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: o + Offset(0, r * .18),
          width: r * .16,
          height: r * .5,
        ),
        Radius.circular(r * .08),
      ),
      mark,
    );
    c.drawCircle(o + Offset(-r * .2, -r * .14), r * .17, mark);
    c.drawCircle(o + Offset(r * .2, -r * .18), r * .17, mark);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 납작한 가격 배지: 파스텔 알약 + 동전 + 숫자
class PriceTag extends StatelessWidget {
  const PriceTag({super.key, required this.price, this.height = 26});
  final int price;
  final double height;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    padding: EdgeInsets.fromLTRB(height * .14, 0, height * .4, 0),
    decoration: ShopStyle.flatPill(ShopStyle.priceBg, height),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FlatCoin(size: height * .78),
        SizedBox(width: height * .14),
        Text(
          '$price',
          style: TextStyle(
            fontSize: height * .72,
            color: ShopStyle.priceText,
            height: 1,
          ),
        ),
      ],
    ),
  );
}

/// 납작한 쪽 넘기기 화살표 (그림자·두께 없이 파스텔 노란 원). 크기·이름은 [PageArrow]와 같다.
class FlatPageArrow extends StatelessWidget {
  const FlatPageArrow({
    super.key,
    required this.forward,
    required this.onTap,
    this.enabled = true,
    this.size = 64,
  });

  final bool forward;
  final VoidCallback onTap;
  final bool enabled;
  final double size;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    duration: const Duration(milliseconds: 200),
    opacity: enabled ? 1 : .35,
    child: Pressable(
      onTap: onTap,
      enabled: enabled,
      holdIsTap: true,
      semanticLabel: forward
          ? context.l10n.common_nextPage
          : context.l10n.common_prevPage,
      child: Container(
        width: size,
        height: size,
        decoration: Raised.box(
          Palette.yellow,
          shape: BoxShape.circle,
          edge: Palette.yellowDeep,
          line: Raised.yellowLine,
        ),
        child: Icon(
          forward ? Icons.arrow_forward_rounded : Icons.arrow_back_rounded,
          size: size * .58,
          color: Colors.white,
          shadows: const [
            Shadow(color: Raised.yellowLine, offset: Offset(0, 2)),
          ],
        ),
      ),
    ),
  );
}

/// 납작한 알약 버튼 (탑승!·꾸미기·사기). 눌리면 살짝 작아지는 반응은 [Pressable] 그대로.
class FlatPill extends StatelessWidget {
  const FlatPill({
    super.key,
    required this.child,
    required this.onTap,
    required this.color,
    this.height = 66,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback onTap;
  final Color color;
  final double height;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    semanticLabel: semanticLabel,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      width: double.infinity,
      height: height,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: ShopStyle.pill(color, height),
      child: child,
    ),
  );
}
