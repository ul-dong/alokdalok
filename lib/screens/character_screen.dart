import 'dart:math';

import 'package:flutter/material.dart';

import '../character/character_view.dart';
import '../character/zodiac.dart';
import '../core/features.dart';
import '../core/palette.dart';
import '../data/friend_decor.dart';
import '../data/item_catalog.dart';
import '../data/vehicles.dart';
import '../l10n/l10n.dart';
import '../l10n/phrases.dart';
import '../shop/item_widgets.dart';
import '../vehicle/garage_screen.dart';
import '../vehicle/vehicle_painter.dart';
import '../shop/shop_screen.dart';
import '../widgets/common.dart';
import 'friend_color_shelf.dart';
import 'nickname_screen.dart';
import 'zodiac_picker_screen.dart';
import '../widgets/poke_character.dart';
import '../theme/app_widgets.dart';
import 'home_screen.dart' show HangerPainter;
import '../theme/sticker_paint.dart';

/// 내 캐릭터 (가로): 왼쪽에 내 친구와 이름·동물 바꾸기, 오른쪽에 내 탈것과 친구 꾸미기 탭
/// (옷 입고 벗기는 옷 상점과 함께 닫음: [kWearablesOpen]).
/// 친구 꾸미기(2026-12-24): 산 꾸민 모습·곁 소품을 누르면 입고, 다시 누르면 벗는다 (입은 칸은 초록 테두리 + 체크).
/// 색깔(2027-01-02): 친구 몸 색을 바꾼다 ([FriendColorShelf]). 탭은 탈것 / 꾸미기 / 색깔.
class CharacterScreen extends StatefulWidget {
  const CharacterScreen({super.key});

  @override
  State<CharacterScreen> createState() => _CharacterScreenState();
}

class _CharacterScreenState extends State<CharacterScreen> with ScreenMusic {
  @override
  String get musicTrack => 'shop';

  // 옷 상점을 닫았으면(kWearablesOpen) 내 탈것만 보여 준다
  OutfitTheme? theme = kWearablesOpen ? OutfitTheme.robot : null;
  int cheer = 0;

  /// 고른 탭: 0 탈것, 1 꾸미기, 2 색깔
  int tab = 0;

  bool get decorTab => tab == 1;
  bool get colorTab => tab == 2;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final vehicleTab = theme == null && tab == 0;
    final mine = theme == null
        ? const <Item>[]
        : ItemCatalog.byTheme(theme!).where((i) => state.owns(i.id)).toList();
    final myVehicles = Vehicles.all
        .where((v) => state.ownsVehicle(v.id))
        .toList();
    return DressingPage(
      top: Row(
        children: [
          AppIconButton(
            icon: Icons.home_rounded,
            label: context.l10n.common_home,
            onTap: () => Navigator.of(context).pop(),
          ),
          const Spacer(),
          if (kWearablesOpen)
            AppIconButton(
              icon: Icons.refresh_rounded,
              label: context.l10n.character_resetOutfit,
              onTap: () {
                state.resetOutfit();
                setState(() => cheer++);
              },
            ),
        ],
      ),
      stage: (context, area) => PokeCharacter(
        child: CharacterView(
          equipped: state.equipped,
          cheer: cheer,
          size: DressingPage.characterSize(area),
        ),
      ),
      action: Row(
        children: [
          Expanded(
            child: AppPillButton(
              width: double.infinity,
              height: 66,
              tone: PillTone.plain,
              onTap: () =>
                  Navigator.of(context).push(softRoute(const NicknameScreen())),
              semanticLabel: context.l10n.settings_changeNickname,
              child: _PillFace(
                text: Phrases.current.nickname(state.nickname),
                icon: Icons.edit_rounded,
              ),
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
                      .push(softRoute(const ZodiacPickerScreen())),
              semanticLabel: context.l10n.character_changeFriend,
              child: _PillFace(
                text: state.zodiac.animalName,
                icon: Icons.pets_rounded,
              ),
            ),
          ),
        ],
      ),
      tabs: kWearablesOpen
          ? ThemeTabs(
              selected: theme,
              onSelect: (t) => setState(() => theme = t),
            )
          : SectionTabs(
              selected: tab,
              tabs: [
                (SectionTabs.vehicleIcon, context.l10n.shop_vehicles),
                (
                  SectionTabs.friendIcon(
                    state.zodiac,
                    tint: state.colorOf(state.zodiac)?.color,
                  ),
                  context.l10n.character_decorate,
                ),
                (const ColorTabIcon(), context.l10n.character_colors),
              ],
              onSelect: (i) => setState(() => tab = i),
            ),
      shelf: colorTab
          ? FriendColorShelf(onChanged: () => setState(() => cheer++))
          : decorTab
          ? _DecorShelf(onWear: () => setState(() => cheer++))
          : vehicleTab
          ? _VehicleShelf(
              vehicles: myVehicles,
              onChanged: () => setState(() => cheer++),
            )
          : mine.isEmpty
          ? _Empty(
              onShop: () =>
                  Navigator.of(context)
                      .pushReplacement(softRoute(const ShopScreen())),
            )
          : GoodsShelf(
              key: ValueKey('outfits-$theme'),
              count: mine.length,
              itemBuilder: (_, i) {
                final item = mine[i];
                final on = state.equipped[item.slot] == item.id;
                return ItemTile(
                  item: item,
                  selected: on,
                  owned: true,
                  equipped: on,
                  onTap: () {
                    state.audio.say(item.name);
                    state.toggleEquip(item.id);
                    if (!on) setState(() => cheer++);
                  },
                );
              },
            ),
    );
  }
}

/// 내 친구 꾸미기: 지금 친구의 산 꾸미기만. 누르면 이름을 말하고 입고, 다시 누르면 벗는다.
/// 아직 없으면 상점(친구 꾸미기 탭)으로 가는 단추.
class _DecorShelf extends StatelessWidget {
  const _DecorShelf({required this.onWear});
  final VoidCallback onWear;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final mine = FriendDecors.forFriend(state.zodiac)
        .where(state.ownsDecor)
        .toList();
    if (mine.isEmpty) {
      return _Empty(
        onShop: () => Navigator.of(context)
            .pushReplacement(softRoute(const ShopScreen(startWithDecor: true))),
      );
    }
    return GoodsShelf(
      key: ValueKey('decor-${state.zodiac.name}'),
      count: mine.length,
      itemBuilder: (_, i) {
        final d = mine[i];
        final on = state.wearsDecor(d);
        return DecorTile(
          decor: d,
          selected: on,
          greenRing: true,
          owned: true,
          worn: on,
          onTap: () {
            state.audio.say(d.name);
            state.toggleDecor(d);
            if (!on) onWear();
          },
        );
      },
    );
  }
}

/// 버튼 안의 글자와 작은 그림
class _PillFace extends StatelessWidget {
  const _PillFace({required this.text, required this.icon});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) => FitBox(
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: Palette.textSoft, size: 24),
        const SizedBox(width: 6),
        Text(
          text,
          style: const TextStyle(
            fontSize: TextSizes.title,
            color: Palette.text,
          ),
        ),
      ],
    ),
  );
}

/// 내 탈것: 누르면 고르고(이름을 말해 준다), 아래 "탑승!"을 눌러야 탄다.
/// 꾸미기 버튼으로 스티커·색칠하러 간다.
class _VehicleShelf extends StatefulWidget {
  const _VehicleShelf({required this.vehicles, required this.onChanged});
  final List<Vehicle> vehicles;
  final VoidCallback onChanged;

  @override
  State<_VehicleShelf> createState() => _VehicleShelfState();
}

class _VehicleShelfState extends State<_VehicleShelf> {
  String? selected;

  @override
  void initState() {
    super.initState();
    selected = AppScope.read(context).ride;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final vehicles = widget.vehicles;
    if (vehicles.isEmpty) {
      return _Empty(
        onShop: () => Navigator.of(
          context,
        ).pushReplacement(softRoute(const ShopScreen(startWithVehicles: true))),
      );
    }
    final picked = selected == null ? null : Vehicles.byId(selected!);
    return Column(
      children: [
        Expanded(
          // 가진 탈것이 한 화면에 모두 들어가게 (밀어서 보기 없음)
          child: GoodsShelf(
            count: vehicles.length,
            maxCellHeight: 210,
            itemBuilder: (context, i) {
              final v = vehicles[i];
              final riding = state.ride == v.id;
              return GoodsTile(
                selected: v.id == selected,
                state: riding ? GoodsState.inUse : GoodsState.owned,
                label: riding ? context.l10n.character_riding(v.name) : v.name,
                onTap: () {
                  setState(() => selected = v.id);
                  state.audio.say(v.name);
                },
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
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 60,
          child: picked == null
              ? Center(
                  child: FitBox(
                    child: Text(
                      context.l10n.character_pickRide,
                      style: const TextStyle(
                        fontSize: TextSizes.label,
                        color: Palette.textSoft,
                      ),
                    ),
                  ),
                )
              : Row(
                  children: [
                    Expanded(
                      child: AppPillButton(
                        width: double.infinity,
                        height: 60,
                        tone: state.ride == picked.id
                            ? PillTone.plain
                            : PillTone.accent,
                        onTap: () {
                          final boarding = state.ride != picked.id;
                          state.setRide(boarding ? picked.id : null);
                          if (boarding) {
                            state.audio.say(context.l10n.character_goSay);
                          }
                          widget.onChanged();
                        },
                        semanticLabel: state.ride == picked.id
                            ? context.l10n.character_getOff
                            : context.l10n.character_ride,
                        child: _label(
                          state.ride == picked.id
                              ? context.l10n.character_getOff
                              : context.l10n.character_rideButton,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AppPillButton(
                        width: double.infinity,
                        height: 60,
                        tone: PillTone.plain,
                        onTap: () => Navigator.of(
                          context,
                        ).push(softRoute(GarageScreen(vehicleId: picked.id))),
                        semanticLabel: context.l10n.character_decorateRide,
                        child: _label(context.l10n.character_decorate),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _label(String text) => FitBox(
    child: Text(
      text,
      style: const TextStyle(fontSize: TextSizes.title, color: Palette.text),
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.onShop});
  final VoidCallback onShop;

  /// 빈 옷걸이 그림 (테스트용)
  static const hangerKey = ValueKey('emptyHanger');

  /// 아직 산 것이 없을 때: 떠 있는 상자 대신, 친구 옆 바닥에 빈 옷걸이가 서 있고
  /// 그 바로 아래에 "상점 가기" 단추 (2026-12-25 디자인 정리).
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final button = min(72.0, max(60.0, c.maxHeight * .2));
      final art = min(c.maxWidth * .55, (c.maxHeight - button - 12) * .8 * 1.2);
      return Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Semantics(
            label: context.l10n.character_none,
            child: SizedBox(
              key: hangerKey,
              width: art,
              height: art / 1.2,
              child: const CustomPaint(painter: HangerStandPainter()),
            ),
          ),
          const SizedBox(height: 12),
          AppPillButton(
            tone: PillTone.accent,
            height: button,
            onTap: onShop,
            semanticLabel: context.l10n.character_goShop,
            child: FitBox(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.storefront_rounded,
                    size: 32,
                    color: AppColors.ink,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    context.l10n.character_goShop,
                    style: const TextStyle(
                      fontSize: AppText.button,
                      color: AppColors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// 바닥에 선 빈 옷걸이대 (스티커 그림체): 받침 + 기둥 + 가로대에 걸린 빈 옷걸이. 120×100 칸 좌표.
class HangerStandPainter extends CustomPainter {
  const HangerStandPainter();

  static const _wood = Color(0xFFE8A867);

  @override
  void paint(Canvas c, Size s) {
    final u = min(s.width / 120, s.height / 100);
    c.save();
    c.translate((s.width - 120 * u) / 2, s.height - 100 * u);
    c.scale(u);
    // 받침 (바닥 그림자 위)
    c.drawOval(
      const Rect.fromLTRB(16, 92, 104, 100),
      Paint()..color = const Color(0x22000000),
    );
    stickerShape(
      c,
      Path()
        ..addRRect(RRect.fromLTRBR(22, 88, 98, 96, const Radius.circular(4))),
      _wood,
      highlight: false,
    );
    // 기둥 두 개 + 가로대
    for (final x in [26.0, 90.0]) {
      stickerShape(
        c,
        Path()..addRRect(
          RRect.fromLTRBR(x, 14, x + 5, 90, const Radius.circular(2.5)),
        ),
        _wood,
        highlight: false,
      );
    }
    stickerShape(
      c,
      Path()..addRRect(
        RRect.fromLTRBR(20, 10, 100, 17, const Radius.circular(3.5)),
      ),
      _wood,
    );
    c.restore();
    // 가로대에 걸린 빈 옷걸이
    c.save();
    c.translate((s.width - 120 * u) / 2, s.height - 100 * u);
    c.scale(u);
    c.translate(15, 2);
    c.scale(.75);
    const HangerPainter().paint(c, const Size(120, 100));
    c.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
