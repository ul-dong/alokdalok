import 'package:alokdalok/character/item_thumb.dart';
import 'package:alokdalok/character/zodiac.dart';
import 'package:alokdalok/core/app_theme.dart';
import 'package:alokdalok/data/item_catalog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 상점·가방 칸의 아이템 미리보기 전부 (흰 칸 위). shots/thumbs.png
void main() {
  testWidgets('item thumbs', (t) async {
    t.view.physicalSize = const Size(1200, 1100);
    t.view.devicePixelRatio = 1;
    await t.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: RepaintBoundary(
          child: Container(
            color: const Color(0xFFFFF6E6),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, item) in ItemCatalog.all.indexed)
                  Container(
                    color: Colors.white,
                    child: ItemThumb(
                      item: item,
                      size: 92,
                      zodiac: Zodiac.values[i % 24],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await expectLater(
      find.byType(RepaintBoundary).first,
      matchesGoldenFile('shots/thumbs.png'),
    );
  });

  // 크게 보기: 첫 18개를 상점 큰 칸 크기(180)로. shots/thumbs_big.png
  testWidgets('item thumbs big', (t) async {
    t.view.physicalSize = const Size(1140, 570);
    t.view.devicePixelRatio = 1;
    await t.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: RepaintBoundary(
          child: Container(
            color: const Color(0xFFFFF6E6),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, item) in ItemCatalog.all.take(18).indexed)
                  Container(
                    color: Colors.white,
                    child: ItemThumb(
                      item: item,
                      size: 180,
                      zodiac: Zodiac.values[i % 24],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await expectLater(
      find.byType(RepaintBoundary).first,
      matchesGoldenFile('shots/thumbs_big.png'),
    );
  });

  // 24마리 × 머리·얼굴 장식. shots/thumbs_friends.png
  testWidgets('item thumbs friends', (t) async {
    t.view.physicalSize = const Size(1440, 480);
    t.view.devicePixelRatio = 1;
    await t.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: RepaintBoundary(
          child: Container(
            color: Colors.white,
            child: Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final id in const [
                  'visor_robot',
                  'ribbon_pink',
                  'pirate_patch',
                  'hero_mask',
                  'crown_gold',
                  'astro_helmet',
                  'dino_hood',
                  'chef_hat',
                ])
                  for (final z in Zodiac.values)
                    ItemThumb(item: ItemCatalog.byId(id)!, size: 56, zodiac: z),
              ],
            ),
          ),
        ),
      ),
    );
    await expectLater(
      find.byType(RepaintBoundary).first,
      matchesGoldenFile('shots/thumbs_friends.png'),
    );
  });
}
