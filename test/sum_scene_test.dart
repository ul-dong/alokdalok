// 셈 놀이: 새 문제가 시작될 때 동물이 미끄러지지 않는다 (2027-01-02 버그).
// 앞 문제의 동물 위젯을 다시 쓰면 새 문제의 동물이 나가거나(더하기) 들어왔다(빼기).
import 'dart:math';

import 'package:alokdalok/games/common/pick_game.dart';
import 'package:alokdalok/games/common/quiz_widgets.dart';
import 'package:alokdalok/games/game_entry.dart';
import 'package:alokdalok/games/sum_game/sum_game_screen.dart';
import 'package:alokdalok/games/sum_game/sum_round.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'l10n_screens.dart';

/// 장면의 동물이 지금 움직이는 중인지 (AnimatedSlide 목표 자리와 실제 자리가 다르면 움직이는 중)
bool sliding(WidgetTester t) {
  for (final e in find.byType(AnimatedSlide).evaluate()) {
    final target = (e.widget as AnimatedSlide).offset;
    final now = t
        .widget<FractionalTranslation>(
          find
              .descendant(
                of: find.byWidget(e.widget),
                matching: find.byType(FractionalTranslation),
              )
              .first,
        )
        .translation;
    if ((now - target).distance > 1e-6) return true;
  }
  return false;
}

void main() {
  for (var stage = 1; stage <= 5; stage++) {
    testWidgets('$stage단계: 다음 문제가 시작될 때 동물이 가만히 있다', (t) async {
      t.view.physicalSize = const Size(844, 390);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = await l10nState('ko');
      await t.pumpWidget(
        l10nApp(
          s,
          gameScreen(GameKind.sum, stage, random: Random(stage)),
          'ko',
        ),
      );
      final dynamic game = t.state(
        find.byWidgetPredicate((w) => w is PickGame),
      );
      SumQuestion question() => game.round.question as SumQuestion;
      var checked = 0;
      // 문제 몇 개를 차례로 맞힌다 (더하기·빼기가 섞인다)
      for (var n = 0; n < 2; n++) {
        final q = question();
        // 장면(동물이 오고 가기)이 끝날 때까지
        for (var i = 0; i < 40; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(find.byType(SumScene), findsOneWidget);
        await t.tap(find.byType(QuizTile).at(q.answerIndex));
        // 다음 문제가 나올 때까지 기다리다가, 나온 바로 그때 동물을 본다
        for (var i = 0; i < 200 && identical(question(), q); i++) {
          await t.pump(const Duration(milliseconds: 50));
        }
        if (identical(question(), q)) break; // 판이 끝났다
        for (var f = 0; f < 4; f++) {
          await t.pump(const Duration(milliseconds: 50));
          expect(sliding(t), isFalse, reason: '${question().equation} 시작');
          checked++;
        }
      }
      expect(checked, greaterThan(0));
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 20));
    });
  }
}
