import 'dart:math';

import 'package:flutter/material.dart';

import '../character/character_view.dart';
import '../character/friend_art.dart';
import '../character/item_thumb.dart';
import '../core/features.dart';
import '../core/palette.dart';
import '../data/friend_decor.dart';
import '../data/item_catalog.dart';
import '../data/vehicles.dart';
import '../l10n/l10n.dart';
import '../services/audio_service.dart';
import '../screens/unlock_screen.dart';
import '../services/game_state.dart';
import '../vehicle/garage_screen.dart';
import '../vehicle/ride_view.dart';
import '../vehicle/vehicle_painter.dart';
import '../widgets/big_lock.dart';
import '../widgets/common.dart';
import '../widgets/poke_character.dart';
import 'item_widgets.dart';
import '../theme/app_widgets.dart';

/// 꾸미기 상점. 탈것과 친구 전용 꾸미기(꾸민 모습·곁 소품, 2026-12-24)를 고른다
/// (옷 테마는 2026-12-24 닫음: [kWearablesOpen]). 친구 꾸미기는 지금 친구의 것만 보이고 그 친구만 쓴다.
/// 아이템을 누르면 바로 입혀 보고(미리보기), 게임 코인으로만 산다. 광고·뽑기·코인 판매는 없다.
/// 1회 해금이 있어야 하는 물건(결제 기능이 켜졌을 때만)은 가격 대신 자물쇠만 보이고, 입어 보기도 하지 않는다.
/// 자물쇠를 누르면 부모 확인 → 부모용 결제 화면이다 (코인으로는 살 수 없다).
class ShopScreen extends StatefulWidget {
  const ShopScreen({
    super.key,
    this.startWithVehicles = false,
    this.startWithDecor = false,
  });

  final bool startWithVehicles;

  /// 친구 꾸미기 탭으로 연다
  final bool startWithDecor;

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> with ScreenMusic {
  @override
  String get musicTrack => 'shop';

  // 옷 상점을 닫았으면(kWearablesOpen) 탈것만 판다
  late OutfitTheme? theme = widget.startWithVehicles || !kWearablesOpen
      ? null
      : OutfitTheme.robot;
  Item? selected;
  Vehicle? selectedVehicle;
  int cheer = 0;

  /// 친구 꾸미기 탭 (옷 상점이 닫혀 있을 때 탈것 탭 옆)
  late bool decorTab = widget.startWithDecor && !kWearablesOpen;
  FriendDecor? selectedDecor;

  void _selectDecor(FriendDecor d) {
    setState(() => selectedDecor = d);
    final state = AppScope.read(context);
    _sayName(d.name, state.ownsDecor(d) ? 0 : d.price);
  }

  /// 왼쪽 친구에게 입혀 볼 모습: 지금 입은 것 + 아직 안 산 고른 꾸미기 (사기 전에 입어 보기)
  FriendLook _decorPreview(GameState state) {
    final look = state.lookOf(state.zodiac);
    final d = selectedDecor;
    // 가진 것은 입은 그대로 보여 준다 (입기·벗기 단추와 같게)
    if (d == null || d.zodiac != state.zodiac || state.ownsDecor(d)) {
      return look;
    }
    return d.kind == DecorKind.outfit
        ? look.copyWith(outfit: true)
        : look.copyWith(side: true);
  }

  Future<void> _buyDecor(FriendDecor d) async {
    final state = AppScope.read(context);
    final preview = SizedBox(
      width: 110,
      height: 110,
      child: CustomPaint(
        painter: DecorThumbPainter(
          d.zodiac,
          outfit: d.kind == DecorKind.outfit,
        ),
      ),
    );
    if (!await _confirm(d.name, d.price, preview)) return;
    if (await state.buyDecor(d) == PurchaseResult.ok && mounted) {
      state.audio.play(Sfx.buy);
      state.audio.say(L10n.current.shop_boughtSay(d.name));
      setState(() => cheer++);
    }
  }

  Map<ItemSlot, String> _preview(GameState state) {
    final map = Map<ItemSlot, String>.of(state.equipped);
    final item = selected;
    if (item != null && !state.itemLocked(item.id)) map[item.slot] = item.id;
    return map;
  }

  void _select(Item item) {
    setState(() => selected = item);
    final state = AppScope.read(context);
    final free = state.owns(item.id) || state.itemLocked(item.id);
    _sayName(item.name, free ? 0 : item.price);
  }

  void _selectVehicle(Vehicle v) {
    setState(() => selectedVehicle = v);
    final state = AppScope.read(context);
    final free = state.ownsVehicle(v.id) || state.vehicleLocked(v.id);
    _sayName(v.name, free ? 0 : v.price);
  }

  /// 고른 물건 이름. 코인이 모자라면 놀이로 모으자고 이어 말한다 (값을 못 읽어도 알 수 있게).
  void _sayName(String name, int price) {
    final state = AppScope.read(context);
    state.audio.say(
      state.coins < price ? L10n.current.shop_saveUpSay(name) : name,
    );
  }

  Future<bool> _confirm(String name, int price, Widget preview) async {
    final ok = await confirmBuy(context, name, price, preview, flat: true);
    return ok && mounted;
  }

  Future<void> _buy(Item item) async {
    final state = AppScope.read(context);
    final yes = await _confirm(
      item.name,
      item.price,
      ItemThumb(item: item, size: 110),
    );
    if (!yes) return;
    if (await state.purchase(item.id) == PurchaseResult.ok && mounted) {
      state.audio.play(Sfx.buy);
      state.audio.say(L10n.current.shop_boughtSay(item.name));
      setState(() => cheer++);
    }
  }

  Future<void> _buyVehicle(Vehicle v) async {
    final state = AppScope.read(context);
    final preview = SizedBox(
      width: 165,
      height: 110,
      child: CustomPaint(
        painter: VehiclePainter(
          vehicle: v,
          paint: state.paintOf(v.id),
          stickers: const [],
        ),
      ),
    );
    if (!await _confirm(v.name, v.price, preview)) return;
    if (await state.buyVehicle(v.id) == PurchaseResult.ok && mounted) {
      state.audio.play(Sfx.buy);
      // 사면 바로 탄다 (2027-01-02 사용자 결정: 산 뒤 "탑승!"을 또 누르지 않게)
      await state.setRide(v.id);
      state.audio.say(L10n.current.shop_boughtSay(v.name));
      if (mounted) setState(() => cheer++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final vehicleTab = theme == null && !decorTab;
    return DressingPage(
      top: Row(
        children: [
          AppIconButton(
            icon: Icons.home_rounded,
            label: context.l10n.common_home,
            onTap: () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 10),
          // 제목은 부모님용: 자리가 좁으면 빼고 코인만 둔다.
          // 코인은 왼쪽 위에 둔다: 오른쪽은 테마 탭과 물건 칸을 크게 쓰도록
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) => Row(
                children: [
                  if (c.maxWidth >= 260)
                    Expanded(
                      child: FitBox(
                        alignment: Alignment.centerLeft,
                        child: _FlatChip(
                          child: Text(
                            context.l10n.home_shop,
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: TextSizes.heading,
                              color: Palette.text,
                              height: 1.1,
                            ),
                          ),
                        ),
                      ),
                    )
                  else
                    const Spacer(),
                  const SizedBox(width: 8),
                  Flexible(
                    flex: 0,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: c.maxWidth - 8),
                      child: FitBox(child: _CoinChip(coins: state.coins)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      stage: (context, area) => decorTab
          ? PokeCharacter(
              child: CharacterView(
                equipped: state.equipped,
                look: _decorPreview(state),
                cheer: cheer,
                size: DressingPage.characterSize(area),
              ),
            )
          : vehicleTab
          ? _vehicleStage(state, area)
          : PokeCharacter(
              child: CharacterView(
                equipped: _preview(state),
                cheer: cheer,
                size: DressingPage.characterSize(area),
              ),
            ),
      action: decorTab
          ? _decorAction(state)
          : vehicleTab
          ? _vehicleAction(state)
          : _itemAction(state),
      tabs: kWearablesOpen
          ? ThemeTabs(
              selected: theme,
              onSelect: (t) => setState(() {
                theme = t;
                selected = null;
                selectedVehicle = null;
              }),
            )
          : SectionTabs(
              selected: decorTab ? 1 : 0,
              tabs: [
                (SectionTabs.vehicleIcon, context.l10n.shop_vehicles),
                (
                  SectionTabs.friendIcon(
                    state.zodiac,
                    tint: state.colorOf(state.zodiac)?.color,
                  ),
                  context.l10n.character_decorate,
                ),
              ],
              onSelect: (i) => setState(() {
                decorTab = i == 1;
                selectedVehicle = null;
                selectedDecor = null;
              }),
            ),
      shelf: decorTab
          ? _decorGrid(state)
          : vehicleTab
          ? _vehicleGrid(state)
          : _itemGrid(state),
    );
  }

  /// 왼쪽에 보여 줄 탈것 (잠긴 탈것은 태워 보지 않는다)
  String _previewVehicle(GameState state) {
    final v = selectedVehicle;
    if (v != null && !state.vehicleLocked(v.id)) return v.id;
    return state.ride ?? 'car';
  }

  /// 고른 탈것이 아직 안 산 것인지 (친구 없이 흐리게 보여 준다)
  bool _previewUnowned(GameState state) {
    final v = selectedVehicle;
    return v != null && !state.ownsVehicle(v.id) && !state.vehicleLocked(v.id);
  }

  /// 왼쪽 무대: 가진 탈것은 친구가 타고 있고, 안 산 탈것은 친구 없이 흐리게
  /// (2027-01-02 사용자 결정: 안 산 탈것에 친구가 타 있으면 탈 수 있는 줄 안다)
  Widget _vehicleStage(GameState state, Size area) {
    final width = min(area.width, area.height * 1.5);
    final id = _previewVehicle(state);
    if (!_previewUnowned(state)) {
      return RideView(width: width, cheer: cheer, vehicleId: id);
    }
    // 값은 바로 아래 사기 단추에 있다. 자물쇠는 1회 해금(부모님 결제) 표시라 쓰지 않는다.
    return ColorFiltered(
      key: const ValueKey('shop-unowned-preview'),
      // 투명하게 하면 뒤 나무가 비쳐 탁해진다: 흰 종이에 연하게 찍은 것처럼 색을 빼고 밝게
      colorFilter: ShopStyle.unownedPreview,
      child: RideView(width: width, vehicleId: id, showRider: false),
    );
  }

  Widget _itemGrid(GameState state) {
    final items = ItemCatalog.byTheme(theme!);
    return GoodsShelf(
      key: ValueKey('shop-$theme'),
      count: items.length,
      itemBuilder: (_, i) => ItemTile(
        item: items[i],
        selected: selected?.id == items[i].id,
        owned: state.owns(items[i].id),
        equipped: state.equipped[items[i].slot] == items[i].id,
        locked: state.itemLocked(items[i].id),
        onTap: () => _select(items[i]),
      ),
    );
  }

  // 탈것 7종이 한 화면에 모두 보이게 (밀어서 보기 없음)
  Widget _vehicleGrid(GameState state) => GoodsShelf(
    count: Vehicles.all.length,
    maxCellHeight: 210,
    itemBuilder: (_, i) {
      final v = Vehicles.all[i];
      final owned = state.ownsVehicle(v.id);
      final locked = state.vehicleLocked(v.id);
      return GoodsTile(
        onTap: () => _selectVehicle(v),
        selected: selectedVehicle?.id == v.id,
        price: v.price,
        state: state.ride == v.id
            ? GoodsState.inUse
            : owned
            ? GoodsState.owned
            : locked
            ? GoodsState.locked
            : GoodsState.price,
        label: owned
            ? context.l10n.shop_tileOwned(v.name)
            : locked
            ? context.l10n.shop_tileLocked(v.name)
            : context.l10n.shop_tilePrice(v.name, v.price),
        art: CustomPaint(
          size: Size.infinite,
          painter: VehiclePainter(
            vehicle: v,
            paint: state.paintOf(v.id),
            stickers: state.stickersOf(v.id),
            fit: true,
          ),
        ),
      );
    },
  );

  // 지금 친구의 꾸미기 두 가지 (꾸민 모습, 곁 소품)
  Widget _decorGrid(GameState state) {
    final list = FriendDecors.forFriend(state.zodiac);
    return GoodsShelf(
      key: ValueKey('decor-${state.zodiac.name}'),
      count: list.length,
      itemBuilder: (_, i) {
        final d = list[i];
        return DecorTile(
          decor: d,
          selected: selectedDecor?.id == d.id,
          owned: state.ownsDecor(d),
          worn: state.wearsDecor(d),
          onTap: () => _selectDecor(d),
        );
      },
    );
  }

  Widget _decorAction(GameState state) {
    final d = selectedDecor;
    if (d == null || d.zodiac != state.zodiac) {
      return _Hint(text: context.l10n.shop_pickItem);
    }
    if (state.ownsDecor(d)) {
      final wearing = state.wearsDecor(d);
      return _ToggleButton(
        on: wearing,
        onLabel: context.l10n.shop_takeOff,
        offLabel: context.l10n.shop_putOn,
        onTap: () {
          state.toggleDecor(d);
          if (!wearing) setState(() => cheer++);
        },
      );
    }
    return _PriceButton(
      price: d.price,
      coins: state.coins,
      onBuy: () => _buyDecor(d),
    );
  }

  Widget _itemAction(GameState state) {
    final item = selected;
    if (item == null) return _Hint(text: context.l10n.shop_pickItem);
    if (state.owns(item.id)) {
      final wearing = state.equipped[item.slot] == item.id;
      return _ToggleButton(
        on: wearing,
        onLabel: context.l10n.shop_takeOff,
        offLabel: context.l10n.shop_putOn,
        onTap: () => state.toggleEquip(item.id),
      );
    }
    if (state.itemLocked(item.id)) return const _LockedAction();
    return _PriceButton(
      price: item.price,
      coins: state.coins,
      onBuy: () => _buy(item),
    );
  }

  Widget _vehicleAction(GameState state) {
    final v = selectedVehicle;
    if (v == null) return _Hint(text: context.l10n.character_pickRide);
    if (state.ownsVehicle(v.id)) {
      return Row(
        children: [
          Expanded(
            child: _ToggleButton(
              on: state.ride == v.id,
              onLabel: context.l10n.character_getOff,
              offLabel: context.l10n.character_rideButton,
              onTap: () {
                final boarding = state.ride != v.id;
                state.setRide(boarding ? v.id : null);
                if (boarding) state.audio.say(context.l10n.character_goSay);
                setState(() => cheer++);
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: AppPillButton(
              width: double.infinity,
              height: 66,
              tone: PillTone.plain,
              onTap: () =>
                  Navigator.of(context)
                      .push(softRoute(GarageScreen(vehicleId: v.id))),
              semanticLabel: context.l10n.character_decorateRide,
              child: FitBox(
                child: Text(
                  context.l10n.character_decorate,
                  style: const TextStyle(fontSize: 26, color: Palette.text),
                ),
              ),
            ),
          ),
        ],
      );
    }
    if (state.vehicleLocked(v.id)) return const _LockedAction();
    return _PriceButton(
      price: v.price,
      coins: state.coins,
      onBuy: () => _buyVehicle(v),
    );
  }
}

/// 잠긴 물건을 골랐을 때 사기 버튼 자리: 큰 자물쇠 그림만 (가격·결제 글자 없음).
/// 누르면 부모 확인 → 부모용 결제 화면. 부모님이 알아보도록 작은 글자 "부모님께 보여 주세요".
class _LockedAction extends StatelessWidget {
  const _LockedAction();

  @override
  Widget build(BuildContext context) => AppPillButton(
    width: double.infinity,
    height: 66,
    tone: PillTone.plain,
    onTap: () => openUnlock(context),
    semanticLabel: context.l10n.shop_lockedHint,
    child: FitBox(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(width: 34, height: 42, child: BigLock()),
          const SizedBox(width: 10),
          Text(
            context.l10n.shop_lockedHint,
            style: const TextStyle(
              fontSize: TextSizes.body,
              color: Palette.textSoft,
            ),
          ),
        ],
      ),
    ),
  );
}

/// 안내: 왼쪽 버튼 자리의 흰 알약 (물건 칸과 겹치지 않고 배경 위에서도 읽힌다)
class _Hint extends StatelessWidget {
  const _Hint({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: FitBox(
      child: _FlatChip(
        padding: const EdgeInsets.fromLTRB(14, 0, 22, 0),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.touch_app_rounded,
              size: 34,
              color: Palette.textSoft,
            ),
            const SizedBox(width: 8),
            Text(
              text,
              style: const TextStyle(
                fontSize: TextSizes.label,
                color: Palette.text,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ToggleButton extends StatelessWidget {
  const _ToggleButton({
    required this.on,
    required this.onLabel,
    required this.offLabel,
    required this.onTap,
  });
  final bool on;
  final String onLabel;
  final String offLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppPillButton(
    width: double.infinity,
    height: 66,
    tone: on ? PillTone.plain : PillTone.accent,
    onTap: onTap,
    semanticLabel: on ? onLabel : offLabel,
    child: Text(
      on ? onLabel : offLabel,
      style: TextStyle(fontSize: TextSizes.heading, color: Palette.text),
    ),
  );
}

/// 사기 버튼. 코인이 모자라면 현금 결제 대신 놀이로 모으자고 안내한다.
class _PriceButton extends StatelessWidget {
  const _PriceButton({
    required this.price,
    required this.coins,
    required this.onBuy,
  });
  final int price;
  final int coins;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    if (coins < price) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Row(
          children: [
            const FlatCoin(size: 34),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FitBox(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      context.l10n.shop_needCoins(coins, price),
                      style: const TextStyle(
                        fontSize: TextSizes.body,
                        color: Palette.textSoft,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: (coins / price).clamp(0.0, 1.0),
                      minHeight: 12,
                      color: ShopStyle.coin,
                      backgroundColor: ShopStyle.priceBg,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return AppPillButton(
      width: double.infinity,
      height: 66,
      tone: PillTone.accent,
      onTap: onBuy,
      semanticLabel: context.l10n.shop_buyFor(price),
      child: FitBox(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const FlatCoin(size: 40),
            const SizedBox(width: 8),
            Text(
              '$price',
              style: const TextStyle(fontSize: 32, color: Palette.text),
            ),
            const SizedBox(width: 14),
            const Icon(
              Icons.shopping_basket_rounded,
              size: 36,
              color: Palette.text,
            ),
          ],
        ),
      ),
    );
  }
}

/// 가진 코인 수 (납작한 알약)
class _CoinChip extends StatelessWidget {
  const _CoinChip({required this.coins});
  final int coins;

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.shop_coins(coins),
    child: _FlatChip(
      padding: const EdgeInsets.fromLTRB(10, 0, 18, 0),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const FlatCoin(size: 36),
          const SizedBox(width: 8),
          Text(
            '$coins',
            style: const TextStyle(
              fontSize: TextSizes.number,
              color: Palette.text,
              height: 1,
            ),
          ),
        ],
      ),
    ),
  );
}

/// 납작한 알약 이름표 (제목·코인 수)
class _FlatChip extends StatelessWidget {
  const _FlatChip({
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 22),
  });
  final Widget child;
  final EdgeInsets padding;

  static const height = 58.0;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    padding: padding,
    alignment: Alignment.center,
    decoration: ShopStyle.pill(ShopStyle.surface, height),
    child: child,
  );
}
