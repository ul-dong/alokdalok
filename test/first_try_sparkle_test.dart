// 한 번에 맞히면 코인에 금빛 반짝이를 더한다. 힌트 뒤에 맞혀도 받는 것(코인·발자국)은 그대로다.
import 'dart:math';

import 'package:alokdalok/core/economy.dart';
import 'package:alokdalok/games/common/game_frame.dart';
import 'package:alokdalok/games/common/quiz_widgets.dart';
import 'package:alokdalok/games/game_entry.dart';
import 'package:alokdalok/games/number_game/number_game_screen.dart';
import 'package:alokdalok/games/number_game/number_round.dart';
import 'package:alokdalok/games/shape_game/shape_round.dart';
import 'package:alokdalok/services/audio_service.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/services/storage_service.dart';
import 'package:alokdalok/games/common/paw_stones.dart';
import 'package:alokdalok/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:alokdalok/theme/app_widgets.dart';

Future<GameState> makeState() async {
  final s = GameState(storage: MemoryStorage(), audio: RecordingAudio());
  await s.load();
  await s.setNickname('abc1');
  return s;
}

Widget wrap(GameState s, Widget home) => AppScope(
  state: s,
  child: MaterialApp(home: home),
);

Future<void> settle(WidgetTester t, [int ms = 600]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder choiceButton(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(AppPillButton));

CoinPop coinPop(WidgetTester t) => t.widget<CoinPop>(find.byType(CoinPop));

void main() {
  testWidgets('숫자 놀이: 한 번에 맞히면 반짝이 + 코인 2, 힌트 뒤에 맞히면 반짝이 없이 코인 1·발자국 1', (
    t,
  ) async {
    t.view.physicalSize = const Size(844, 390);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = await makeState();
    await t.pumpWidget(
      wrap(s, NumberGameScreen(stageId: 1, random: Random(5))),
    );
    await settle(t, 900);

    // 1) 한 번에 맞힘
    var q = (s.rounds.peek(GameKind.number, 1)!.round as NumberRound).question;
    var coins = s.coins;
    await t.tap(choiceButton('${q.count}'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(coinPop(t).sparkle, isTrue);
    expect(find.byKey(CoinPop.sparkleKey), findsOneWidget);
    expect(s.coins - coins, Economy.correctFirstTry);
    await settle(t, 9000);

    // 2) 틀린 뒤 맞힘: 반짝이는 없지만 코인·발자국은 받는다
    q = (s.rounds.peek(GameKind.number, 1)!.round as NumberRound).question;
    await t.tap(choiceButton('${q.choices.firstWhere((c) => c != q.count)}'));
    await settle(t, 9000);
    coins = s.coins;
    await t.tap(choiceButton('${q.count}'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(coinPop(t).sparkle, isFalse);
    expect(find.byKey(CoinPop.sparkleKey), findsNothing);
    expect(s.coins - coins, Economy.correctAfterRetry);
    expect(Economy.correctAfterRetry, greaterThanOrEqualTo(1), reason: '깎지 않음');
    expect(
      t.widget<PawStones>(find.byType(PawStones)).done,
      2,
      reason: '힌트 뒤 정답도 발자국 1개',
    );
    await t.pumpWidget(const SizedBox());
    await settle(t, 3000);
  });

  testWidgets('모양 놀이(공통 흐름)도 한 번에 맞힐 때만 반짝이', (t) async {
    t.view.physicalSize = const Size(844, 390);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = await makeState();
    await t.pumpWidget(
      wrap(s, gameScreen(GameKind.shape, 1, random: Random(3))),
    );
    await settle(t, 900);
    var r = s.rounds.peek(GameKind.shape, 1)!.round as ShapeRound;
    await t.tap(find.byType(QuizTile).at(r.question.answerIndex));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(coinPop(t).sparkle, isTrue);
    await settle(t, 9000);
    r = s.rounds.peek(GameKind.shape, 1)!.round as ShapeRound;
    final wrong = r.question.answerIndex == 0 ? 1 : 0;
    await t.tap(find.byType(QuizTile).at(wrong));
    await settle(t, 3000);
    await t.tap(find.byType(QuizTile).at(r.question.answerIndex));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(coinPop(t).sparkle, isFalse);
    expect(t.widget<PawStones>(find.byType(PawStones)).done, 2);
    await t.pumpWidget(const SizedBox());
    await settle(t, 3000);
  });
}
