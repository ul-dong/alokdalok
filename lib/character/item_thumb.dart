import 'dart:math';

import 'package:flutter/material.dart';

import '../data/item_catalog.dart';
import '../widgets/common.dart';
import 'animal_painter.dart';
import 'item_art.dart';
import 'zodiac.dart';

/// 아이템 칸에 보여 주는 미리보기. 어느 것도 어중간하게 잘리지 않는다.
/// - 모자, 안경·리본 같은 얼굴 장식: 친구 머리 전체(귀·뿔까지)에 씌워서
/// - 옷·신발·가방·목걸이·손에 드는 것: 친구 없이 물건만 크게
/// 아이템은 칸 안에 온전히 보인다 ([bounds] 표, 테스트가 실제 그림과 맞는지 확인).
class ItemThumb extends StatelessWidget {
  const ItemThumb({super.key, required this.item, this.size = 84, this.zodiac});

  final Zodiac? zodiac;

  final Item item;
  final double size;

  static const frame = Color(0xFFD6E6F7);

  /// 아이템 그림이 차지하는 영역 (200 x 240 캐릭터 좌표계).
  /// item_art.dart의 그림이 바뀌면 `test/screens_test.dart`의 확인 테스트가 새 값을 알려 준다.
  static const Map<String, Rect> bounds = {
    'helmet_robot': Rect.fromLTRB(34, -1, 166, 76),
    'suit_robot': Rect.fromLTRB(52, 140, 148, 210),
    'boots_robot': Rect.fromLTRB(73, 200, 127, 230),
    'visor_robot': Rect.fromLTRB(52, 82, 148, 106),
    'jetpack_robot': Rect.fromLTRB(44, 138, 156, 211),
    'crown_gold': Rect.fromLTRB(66, 8, 134, 50),
    'dress_princess': Rect.fromLTRB(45, 140, 155, 225),
    'shoes_magic': Rect.fromLTRB(73, 212, 127, 230),
    'ribbon_pink': Rect.fromLTRB(40, 34, 84, 53),
    'wings_fairy': Rect.fromLTRB(7, 120, 193, 182),
    'helmet_fire': Rect.fromLTRB(15, 15, 185, 79),
    'suit_fire': Rect.fromLTRB(52, 134, 148, 224),
    'boots_fire': Rect.fromLTRB(72, 196, 128, 230),
    'tank_fire': Rect.fromLTRB(44, 139, 156, 200),
    'cap_police': Rect.fromLTRB(40, 27, 160, 70),
    'suit_police': Rect.fromLTRB(52, 134, 148, 224),
    'shoes_police': Rect.fromLTRB(73, 212, 127, 230),
    'badge_police': Rect.fromLTRB(69, 153, 91, 173),
    'helmet_army': Rect.fromLTRB(30, 13, 170, 76),
    'suit_army': Rect.fromLTRB(52, 134, 148, 224),
    'boots_army': Rect.fromLTRB(72, 196, 128, 230),
    'dogtag_army': Rect.fromLTRB(76, 140, 124, 174),
    'bag_army': Rect.fromLTRB(42, 140, 158, 204),
    'bone_head': Rect.fromLTRB(27, 10, 173, 78),
    'suit_cave': Rect.fromLTRB(64, 140, 136, 216),
    'sandal_cave': Rect.fromLTRB(73, 206, 127, 230),
    'tooth_necklace': Rect.fromLTRB(74, 140, 126, 183),
    'club_cave': Rect.fromLTRB(121, 114, 177, 197),
    'astro_helmet': Rect.fromLTRB(16, 4, 184, 160),
    'astro_suit': Rect.fromLTRB(52, 134, 148, 224),
    'astro_boots': Rect.fromLTRB(73, 200, 127, 230),
    'astro_pack': Rect.fromLTRB(44, 138, 156, 211),
    'doc_mirror': Rect.fromLTRB(26, 15, 174, 78),
    'doc_coat': Rect.fromLTRB(52, 134, 148, 224),
    'doc_stetho': Rect.fromLTRB(77, 137, 123, 208),
    'doc_shoes': Rect.fromLTRB(73, 212, 127, 230),
    'chef_hat': Rect.fromLTRB(49, -10, 151, 68),
    'chef_coat': Rect.fromLTRB(52, 134, 148, 224),
    'chef_spatula': Rect.fromLTRB(124, 100, 184, 198),
    'chef_shoes': Rect.fromLTRB(73, 212, 127, 230),
    'farm_hat': Rect.fromLTRB(7, 15, 193, 76),
    'farm_overall': Rect.fromLTRB(52, 134, 148, 224),
    'farm_boots': Rect.fromLTRB(72, 196, 128, 230),
    'farm_basket': Rect.fromLTRB(40, 100, 160, 200),
    'train_cap': Rect.fromLTRB(49, 18, 151, 74),
    'train_suit': Rect.fromLTRB(52, 134, 148, 224),
    'train_whistle': Rect.fromLTRB(76, 140, 124, 176),
    'train_boots': Rect.fromLTRB(72, 196, 128, 230),
    'pirate_hat': Rect.fromLTRB(22, 19, 178, 66),
    'pirate_shirt': Rect.fromLTRB(52, 134, 148, 224),
    'pirate_patch': Rect.fromLTRB(37, 64, 162, 110),
    'pirate_scope': Rect.fromLTRB(116, 95, 189, 199),
    'wizard_hat': Rect.fromLTRB(14, -5, 186, 73),
    'wizard_robe': Rect.fromLTRB(44, 142, 156, 230),
    'wizard_wand': Rect.fromLTRB(128, 88, 190, 197),
    'wizard_shoes': Rect.fromLTRB(73, 212, 127, 230),
    'dino_hood': Rect.fromLTRB(26, -22, 174, 112),
    'dino_suit': Rect.fromLTRB(52, 134, 148, 224),
    'dino_tail': Rect.fromLTRB(8, 184, 86, 226),
    'dino_feet': Rect.fromLTRB(71, 204, 129, 238),
    'hero_mask': Rect.fromLTRB(44, 79, 156, 111),
    'hero_suit': Rect.fromLTRB(52, 134, 148, 224),
    'hero_cape': Rect.fromLTRB(32, 140, 168, 231),
    'hero_boots': Rect.fromLTRB(72, 196, 128, 230),
    'soccer_band': Rect.fromLTRB(32, 52, 168, 70),
    'soccer_jersey': Rect.fromLTRB(52, 134, 148, 224),
    'soccer_shoes': Rect.fromLTRB(73, 210, 127, 236),
    'soccer_ball': Rect.fromLTRB(139, 195, 173, 229),
    'ballet_tiara': Rect.fromLTRB(68, 16, 132, 52),
    'ballet_tutu': Rect.fromLTRB(20, 134, 180, 224),
    'ballet_shoes': Rect.fromLTRB(74, 194, 126, 230),
  };

  /// 친구마다 머리(귀·뿔·볏 포함)가 차지하는 왼쪽·위·오른쪽 끝 (200 x 240 좌표계).
  /// 그림이 바뀌면 `test/screens_test.dart`의 확인 테스트가 새 값을 알려 준다.
  static const Map<Zodiac, (double, double, double)> heads = {
    Zodiac.rat: (18, 18, 182),
    Zodiac.ox: (10, 11, 190),
    Zodiac.tiger: (29, 27, 171),
    Zodiac.rabbit: (27, -14, 173),
    Zodiac.dragon: (5, 5, 197),
    Zodiac.snake: (30, 55, 170),
    Zodiac.horse: (27, 22, 163),
    Zodiac.sheep: (6, 9, 194),
    Zodiac.monkey: (9, 37, 191),
    Zodiac.rooster: (27, 6, 173),
    Zodiac.dog: (30, 16, 170),
    Zodiac.pig: (30, 18, 170),
    Zodiac.trex: (25, 39, 175),
    Zodiac.triceratops: (15, -1, 185),
    Zodiac.stegosaurus: (16, 2, 184),
    Zodiac.brachiosaurus: (30, 4, 170),
    Zodiac.ankylosaurus: (9, 37, 191),
    Zodiac.pteranodon: (34, 8, 196),
    Zodiac.parasaurolophus: (30, -1, 198),
    Zodiac.pachycephalosaurus: (30, 8, 170),
    Zodiac.velociraptor: (34, 16, 166),
    Zodiac.spinosaurus: (22, 3, 180),
    Zodiac.iguanodon: (30, 37, 170),
    Zodiac.dilophosaurus: (30, 9, 170),
  };

  /// 머리 아래 끝 (턱 바로 밑)
  static const double headBottom = 138;

  /// 친구 몸이 들어갈 가운데가 비는 등 장식: 물건만 그릴 때 양쪽을 안으로 모으는 거리
  static const _pull = {
    'jetpack_robot': 16.0,
    'astro_pack': 16.0,
    'wings_fairy': 24.0,
  };

  /// 칸에 그려지는 아이템 영역 (양쪽을 모은 것은 그만큼 좁다)
  static Rect shown(Item item) {
    final b = bounds[item.id]!;
    final pull = _pull[item.id] ?? 0;
    return Rect.fromLTRB(b.left + pull, b.top, b.right - pull, b.bottom);
  }

  /// 친구 없이 물건만 그릴지
  static bool alone(Item item) => switch (item.slot) {
    ItemSlot.outfit || ItemSlot.shoes || ItemSlot.back => true,
    // 목걸이·배지·손에 드는 것. 얼굴에 하는 것은 얼굴과 함께.
    ItemSlot.accessory => bounds[item.id]!.center.dy > 130,
    ItemSlot.head => false,
  };

  /// 작은 물건도 너무 크게 키우지 않는다 (가장 작은 보기 영역)
  static const double _minShoes = 84, _minSide = 36;

  /// 아이템을 보여 줄 정사각형 영역 (200 x 240 좌표계)
  static Rect focus(Item item, [Zodiac zodiac = Zodiac.tiger]) {
    final b = shown(item);
    if (alone(item)) {
      final shoes = item.slot == ItemSlot.shoes;
      final side = max(
        shoes ? _minShoes : _minSide,
        max(b.width, b.height) * 1.2,
      );
      return Rect.fromCenter(center: b.center, width: side, height: side);
    }
    final (left, top, right) = heads[zodiac]!;
    final r = b.expandToInclude(Rect.fromLTRB(left, top, right, headBottom));
    final side = max(r.width, r.height) * 1.04;
    return Rect.fromCenter(center: r.center, width: side, height: side);
  }

  @override
  Widget build(BuildContext context) {
    final friend = zodiac ?? AppScope.of(context).zodiac;
    final r = focus(item, friend);
    final scale = size / r.width;
    final paint = SizedBox(
      width: AnimalPainter.design.width * scale,
      height: AnimalPainter.design.height * scale,
      child: CustomPaint(
        painter: alone(item)
            ? _ItemOnly(item)
            : AnimalPainter(zodiac: friend, items: {item.slot: item}),
      ),
    );
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        // 흰 옷도 보이게 칸보다 한 톤 진한 하늘색
        color: frame,
        borderRadius: BorderRadius.circular(size * .2),
      ),
      child: OverflowBox(
        maxWidth: double.infinity,
        maxHeight: double.infinity,
        alignment: Alignment.topLeft,
        child: Transform.translate(
          offset: Offset(
            -r.left * scale + (size - r.width * scale) / 2,
            -r.top * scale + (size - r.height * scale) / 2,
          ),
          child: paint,
        ),
      ),
    );
  }
}

/// 물건만 그린다 (친구가 입는 자리 그대로, 200 x 240 좌표계)
class _ItemOnly extends CustomPainter {
  _ItemOnly(this.item);
  final Item item;

  @override
  void paint(Canvas canvas, Size size) {
    final d = AnimalPainter.design;
    canvas.save();
    canvas.scale(size.width / d.width, size.height / d.height);
    final art = ItemArt(canvas);
    switch (item.slot) {
      case ItemSlot.shoes:
        // 바닥 그림자
        canvas.drawOval(
          Rect.fromCenter(
            center: const Offset(100, 233),
            width: 76,
            height: 10,
          ),
          Paint()..color = const Color(0x263E2A20),
        );
        art.shoes(item);
      case ItemSlot.outfit:
        art.outfit(item, happy: false);
      case ItemSlot.accessory:
        art.accessory(item);
      case ItemSlot.back:
        final pull = ItemThumb._pull[item.id] ?? 0;
        for (final left in [true, if (pull > 0) false]) {
          canvas.save();
          if (pull > 0) {
            // 왼쪽 절반과 오른쪽 절반을 가운데에서 만나게
            canvas.clipRect(
              left
                  ? const Rect.fromLTRB(-20, -20, 100, 260)
                  : const Rect.fromLTRB(100, -20, 220, 260),
            );
            canvas.translate(left ? pull : -pull, 0);
          }
          art
            ..backBehind(item)
            ..backFront(item);
          canvas.restore();
        }
      case ItemSlot.head:
        art.head(item);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ItemOnly old) => old.item != item;
}
