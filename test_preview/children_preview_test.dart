import 'package:alokdalok/app.dart';
import 'package:alokdalok/character/zodiac.dart';
import 'package:alokdalok/data/item_catalog.dart';
import 'package:alokdalok/l10n/l10n.dart';
import 'package:alokdalok/screens/children_screen.dart';
import 'package:alokdalok/screens/settings_screen.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/widgets/common.dart';
import 'package:alokdalok/widgets/parental_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/fixtures/children.dart';

/// 아이 프로필 미리보기: 아이 고르기·관리, 지우기 확인, 설정 줄, 시간 끝 덮개
void main() {
  tearDown(() => L10n.use(AppLanguage.fallback));

  Finder pressable(String label) =>
      find.byWidgetPredicate((w) => w is Pressable && w.semanticLabel == label);

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  for (final lang in ['ko', 'en']) {
    for (final size in const [
      Size(568, 320),
      Size(844, 390),
      Size(1280, 800),
    ]) {
      final tag = '${size.width.toInt()}${lang == 'ko' ? '' : '_$lang'}';
      var now = DateTime(2026, 12, 5, 9);

      Future<GameState> open(WidgetTester t, int kids) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        now = DateTime(2026, 12, 5, 9);
        final hat = ItemCatalog.all.firstWhere((i) => i.slot == ItemSlot.head);
        final s = await family(
          [
            childSave('별이', Zodiac.tiger, hat: hat.id)..language = lang,
            childSave('하늘이와구름이', Zodiac.rabbit)
              ..playDay = '2026-12-05'
              ..playSeconds = 600,
            childSave('콩이', Zodiac.triceratops),
          ].sublist(0, kids),
          now: () => now,
        );
        await s.equip(hat.id);
        await t.pumpWidget(AlokdalokApp(state: s));
        await settle(t);
        return s;
      }

      Future<void> shot(WidgetTester t, String name) async {
        await settle(t);
        expect(t.takeException(), isNull);
        await expectLater(
          find.byType(AlokdalokApp),
          matchesGoldenFile('shots/children_${name}_$tag.png'),
        );
      }

      void push(WidgetTester t, Widget page) =>
          t.state<NavigatorState>(find.byType(Navigator)).push(softRoute(page));

      for (final kids in [1, 2, 3]) {
        testWidgets('manage $kids $tag', (t) async {
          await open(t, kids);
          push(t, const ChildrenScreen());
          await shot(t, 'manage$kids');
          if (kids == 3) {
            await t.tap(find.byKey(ChildrenScreen.deleteKey(2)));
            await shot(t, 'delete');
          }
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 2));
        });
      }

      testWidgets('settings $tag', (t) async {
        await open(t, 2);
        push(t, const SettingsScreen());
        await settle(t);
        await t.ensureVisible(find.byKey(SettingsScreen.childrenKey));
        await shot(t, 'settings');
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 2));
      });

      testWidgets('limit $tag', (t) async {
        final s = await open(t, 3);
        await s.setPlayLimit(10);
        await s.setEyeBreak(20);
        for (var i = 0; i < 125; i++) {
          now = now.add(const Duration(seconds: 5));
          await t.pump(const Duration(seconds: 1));
        }
        await shot(t, 'limit');
        await t.tap(pressable(L10n.current.children_change));
        await settle(t);
        final q = t.widget<Text>(find.byKey(ParentalGate.questionKey)).data!;
        for (final d in '${ParentalGate.answerOf(q)}'.split('')) {
          await t.tap(pressable(L10n.current.gate_digit(int.parse(d))));
          await t.pump();
        }
        await shot(t, 'pick');
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 2));
      });
    }
  }
}
