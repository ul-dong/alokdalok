// 셈 놀이: 새 문제가 시작될 때 동물이 미끄러지지 않는다 (2027-01-02 버그).
// 동물은 움직이지 않고 제자리에서 투명도만 바뀐다 (2027-01-02 사용자 결정, 시안 A).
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

/// 장면의 동물이 지금 나타나거나 흐려지는 중인지
/// (AnimatedOpacity 목표 투명도와 지금 투명도가 다르면 바뀌는 중)
bool fading(WidgetTester t) {
  for (final e in find.byType(AnimatedOpacity).evaluate()) {
    if ((opacityNow(t, e.widget) - (e.widget as AnimatedOpacity).opacity)
            .abs() >
        1e-6) {
      return true;
    }
  }
  return false;
}

double opacityNow(WidgetTester t, Widget animated) => t
    .widget<FadeTransition>(
      find
          .descendant(
            of: find.byWidget(animated),
            matching: find.byType(FadeTransition),
          )
          .first,
    )
    .opacity
    .value;

/// 장면 속 "바뀌는" 동물들의 지금 투명도
List<double> changing(WidgetTester t) => [
  for (final e in find.byType(AnimatedOpacity).evaluate())
    opacityNow(t, e.widget),
];

Widget scene(SumQuestion q, bool moved) => MaterialApp(
  home: Center(
    child: SizedBox(
      width: 400,
      height: 200,
      child: SumScene(key: ObjectKey(q), question: q, moved: moved),
    ),
  ),
);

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
          expect(fading(t), isFalse, reason: '${question().equation} 시작');
          checked++;
        }
      }
      expect(checked, greaterThan(0));
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 20));
    });
  }

  final animal = SumQuestion.animals.first;

  testWidgets('더하기: 오는 동물은 제자리에서 0에서 1로 나타난다', (t) async {
    final q = SumQuestion(animal, 2, 3, const [4, 5, 6]);
    await t.pumpWidget(scene(q, false));
    expect(changing(t), [0.0, 0.0, 0.0]);
    final before = [
      for (final e in find.byType(AnimatedOpacity).evaluate())
        t.getTopLeft(find.byWidget(e.widget)),
    ];
    await t.pumpWidget(scene(q, true));
    await t.pump(SumScene.fade ~/ 2);
    for (final v in changing(t)) {
      expect(v, inExclusiveRange(0, 1));
    }
    await t.pump(SumScene.fade ~/ 2);
    expect(changing(t), [1.0, 1.0, 1.0]);
    // 움직이지도, 커지지도 않는다
    expect([
      for (final e in find.byType(AnimatedOpacity).evaluate())
        t.getTopLeft(find.byWidget(e.widget)),
    ], before);
    expect(find.byType(AnimatedSlide), findsNothing);
    expect(find.byType(AnimatedScale), findsNothing);
  });

  testWidgets('빼기: 떠나는 동물은 제자리에서 흐려져 그림자로 남는다', (t) async {
    final q = SumQuestion(animal, 5, -2, const [2, 3, 4]);
    await t.pumpWidget(scene(q, false));
    expect(changing(t), [1.0, 1.0]);
    await t.pumpWidget(scene(q, true));
    await t.pump(SumScene.fade);
    await t.pump(const Duration(milliseconds: 100));
    expect(changing(t), [SumScene.ghost, SumScene.ghost]);
    // 남은 동물 셋은 그대로, 떠난 둘도 자리는 남는다 (칸 다섯)
    expect(find.byType(AnimatedOpacity), findsNWidgets(2));
    expect(find.byType(AnimatedSlide), findsNothing);
  });
}
