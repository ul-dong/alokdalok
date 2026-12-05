import 'package:alokdalok/character/animal_painter.dart';
import 'package:alokdalok/character/zodiac.dart';
import 'package:alokdalok/core/app_theme.dart';
import 'package:alokdalok/data/item_catalog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 친구 한 마리씩 크게 (정면·기쁨·옆얼굴·옷 입은 모습): 그림체를 가까이에서 볼 때
void main() {
  for (final z in Zodiac.values) {
    testWidgets('closeup ${z.name}', (t) async {
      t.view.physicalSize = const Size(1000, 340);
      t.view.devicePixelRatio = 1;
      final outfit = {
        for (final i in ItemCatalog.byTheme(OutfitTheme.values.first))
          i.slot: i,
      };
      await t.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: RepaintBoundary(
            child: Container(
              color: const Color(0xFFEFF3F8),
              child: Row(
                children: [
                  for (final p in [
                    AnimalPainter(zodiac: z, items: const {}),
                    AnimalPainter(
                      zodiac: z,
                      items: const {},
                      mood: CharMood.happy,
                    ),
                    AnimalPainter(zodiac: z, items: const {}, sideways: true),
                    AnimalPainter(zodiac: z, items: outfit),
                  ])
                    SizedBox(
                      width: 250,
                      height: 300,
                      child: CustomPaint(painter: p),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      await expectLater(
        find.byType(RepaintBoundary).first,
        matchesGoldenFile('shots/closeup_${z.name}.png'),
      );
    });
  }
}
