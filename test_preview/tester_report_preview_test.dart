// 테스터 보고 다듬기 미리보기: 세로 안내(폰이 눕는 그림), 힌트 뒤 정답 숫자판, 세는 동안 판 누르기.
import 'dart:math';

import 'package:alokdalok/app.dart';
import 'package:alokdalok/core/app_theme.dart';
import 'package:alokdalok/data/stages.dart';
import 'package:alokdalok/games/number_game/number_game_screen.dart';
import 'package:alokdalok/games/number_game/number_round.dart';
import 'package:alokdalok/widgets/common.dart';
import 'package:alokdalok/widgets/screen_fit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screens_preview_test.dart' show st;

import 'package:alokdalok/theme/app_widgets.dart';

int seedWithCount(int min) {
  for (var seed = 1; seed < 500; seed++) {
    if (NumberQuestion.generate(Stages.number[0], Random(seed)).count >= min) {
      return seed;
    }
  }
  throw StateError('no seed');
}

Future<void> settle(WidgetTester t, int ms) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  for (final size in const [Size(568, 320), Size(844, 390), Size(1280, 800)]) {
    final w = size.width.toInt();
    testWidgets('portrait notice $w', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      final s = await st();
      await t.pumpWidget(AlokdalokApp(state: s));
      await settle(t, 600);
      t
          .state<NavigatorState>(find.byType(Navigator))
          .push(softRoute(NumberGameScreen(stageId: 1, random: Random(3))));
      await settle(t, 1500);
      t.view.physicalSize = size.flipped;
      // 한 바퀴 중 눕는 중간쯤
      await settle(t, 1000);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('shots/portrait_mid_$w.png'),
      );
      await settle(t, 1200);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('shots/portrait_lying_$w.png'),
      );
      // 가로로 돌아오면 같은 놀이 화면 + 멈춤 화면
      t.view.physicalSize = size;
      await settle(t, 400);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('shots/portrait_back_$w.png'),
      );
      await t.pumpWidget(const SizedBox());
      await settle(t, 3000);
    });

    testWidgets('number correct after hint $w', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      final s = await st();
      final seed = seedWithCount(3);
      final q = NumberQuestion.generate(Stages.number[0], Random(seed));
      await t.pumpWidget(
        AppScope(
          state: s,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            builder: (c, child) => MinHeightScaler(child: child!),
            home: NumberGameScreen(stageId: 1, random: Random(seed)),
          ),
        ),
      );
      await settle(t, 900);
      Finder choice(int n) => find.ancestor(
        of: find.text('$n'),
        matching: find.byType(AppPillButton),
      );
      await t.tap(choice(q.choices.firstWhere((c) => c != q.count)));
      await settle(t, 1500);
      // 세는 중에 판을 눌러 본다 (살짝 흔들림)
      await t.tap(find.byType(CountBoard), warnIfMissed: false);
      await t.pump();
      await t.pump(const Duration(milliseconds: 90));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('shots/hint_nudge_$w.png'),
      );
      await settle(t, 8000);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('shots/hint_after_$w.png'),
      );
      await t.tap(choice(q.count));
      await settle(t, 2600);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('shots/hint_correct_$w.png'),
      );
      await t.pumpWidget(const SizedBox());
      await settle(t, 3000);
    });
  }

  for (final size in const [Size(568, 320), Size(844, 390), Size(1280, 800)]) {
    final w = size.width.toInt();
    testWidgets('first try sparkle $w', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      final s = await st();
      final seed = seedWithCount(3);
      final q = NumberQuestion.generate(Stages.number[0], Random(seed));
      await t.pumpWidget(
        AppScope(
          state: s,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            builder: (c, child) => MinHeightScaler(child: child!),
            home: NumberGameScreen(stageId: 1, random: Random(seed)),
          ),
        ),
      );
      await settle(t, 900);
      await t.tap(
        find.ancestor(
          of: find.text('${q.count}'),
          matching: find.byType(AppPillButton),
        ),
      );
      await t.pump();
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('shots/first_try_sparkle_$w.png'),
      );
      await t.pumpWidget(const SizedBox());
      await settle(t, 3000);
    });
  }
}
