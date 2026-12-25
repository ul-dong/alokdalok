// 세로로 돌렸다 와도, 놀이 화면이 다시 만들어져도 같은 문제·같은 발자국에서 이어 간다.
import 'dart:math';

import 'package:alokdalok/app.dart';
import 'package:alokdalok/games/color_game/color_round.dart';
import 'package:alokdalok/games/common/pick_game.dart';
import 'package:alokdalok/games/common/quiz_widgets.dart';
import 'package:alokdalok/games/game_entry.dart';
import 'package:alokdalok/games/number_game/number_game_screen.dart';
import 'package:alokdalok/games/number_game/number_round.dart';
import 'package:alokdalok/games/shape_game/shape_round.dart';
import 'package:alokdalok/games/size_game/size_round.dart';
import 'package:alokdalok/services/audio_service.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/services/round_memo.dart';
import 'package:alokdalok/games/shape_game/shape_game_screen.dart';
import 'package:alokdalok/services/storage_service.dart';
import 'package:alokdalok/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:alokdalok/theme/app_widgets.dart';

Future<GameState> makeState() async {
  final s = GameState(storage: MemoryStorage(), audio: RecordingAudio());
  await s.load();
  await s.setNickname('별이');
  await s.answerCameraNotice('later');
  return s;
}

Future<void> settle(WidgetTester t, [int ms = 600]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder pressable(String label) =>
    find.byWidgetPredicate((w) => w is Pressable && w.semanticLabel == label);

int paws(WidgetTester t) => t
    .widget<ProgressTrack>(find.byType(ProgressTrack, skipOffstage: false))
    .done;

/// 지금 문제의 정답 칸 번호 (숫자 놀이는 정답 숫자)
int answerOf(Object round) => switch (round) {
  NumberRound r => r.question.count,
  ColorRound r => r.question.answerIndex,
  ShapeRound r => r.question.answerIndex,
  SizeRound r => r.question.answerIndex,
  PickRound r => r.question.answerIndex,
  _ => throw ArgumentError('$round'),
};

/// 한 문제를 맞히고 다음 문제가 나올 때까지 기다린다
Future<void> solveOne(WidgetTester t, GameState s, GameKind kind) async {
  final round = s.rounds.peek(kind, 1)!.round;
  final a = answerOf(round);
  await t.tap(
    kind == GameKind.number ? pressable('$a') : find.byType(QuizTile).at(a),
  );
  await settle(t, 9000);
  expect(identical(s.rounds.peek(kind, 1)!.round, round), isFalse);
}

void main() {
  testWidgets('숫자 놀이 중 세로로 돌렸다 오면 같은 문제·같은 발자국에서 이어진다', (t) async {
    t.view.physicalSize = const Size(844, 390);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = await makeState();
    await t.pumpWidget(AlokdalokApp(state: s));
    await settle(t);
    t
        .state<NavigatorState>(find.byType(Navigator))
        .push(softRoute(NumberGameScreen(stageId: 1, random: Random(4))));
    await settle(t, 1500);
    await solveOne(t, s, GameKind.number);
    expect(paws(t), 1);
    final coins = s.coins;
    final round = s.rounds.peek(GameKind.number, 1)!.round;
    final gameState = t.state(find.byType(NumberGameScreen));

    // 세로로 돌린다: 안내가 덮고, 놀이 화면은 밑에 그대로 남아 멈춘다
    t.view.physicalSize = const Size(390, 844);
    await settle(t, 300);
    expect(find.byType(RotateHint), findsOneWidget);
    expect(find.byType(NumberGameScreen, skipOffstage: false), findsOneWidget);
    expect(s.rotatedAway.value, isTrue);
    expect(s.gameHeld.value, isTrue, reason: '멈춤 화면이 떠서 흐름이 기다린다');
    expect(t.takeException(), isNull, reason: '세로 크기로 다시 배치하지 않아 넘침 없음');
    // 세로로 오래 있어도 다음 문제로 넘어가지 않는다
    await settle(t, 5000);
    expect(identical(s.rounds.peek(GameKind.number, 1)!.round, round), isTrue);

    // 다시 가로로: 같은 화면(같은 State), 같은 문제, 발자국 1개, 코인 그대로
    t.view.physicalSize = const Size(844, 390);
    await settle(t, 300);
    expect(find.byType(RotateHint), findsNothing);
    expect(s.rotatedAway.value, isFalse);
    expect(
      identical(t.state(find.byType(NumberGameScreen)), gameState),
      isTrue,
    );
    expect(paws(t), 1);
    expect(s.coins, coins);
    expect(identical(s.rounds.peek(GameKind.number, 1)!.round, round), isTrue);
    // 멈춤 화면의 "계속"으로 이어 간다
    await t.tap(pressable('계속'));
    await settle(t);
    expect(s.gameHeld.value, isFalse);
    expect(
      find.text(round is NumberRound ? round.question.prompt : ''),
      findsWidgets,
    );
    await t.pumpWidget(const SizedBox());
    await settle(t, 3000);
  });

  testWidgets('모양 놀이에서 세로로 돌렸다 와도 화면이 그대로 (작은 휴대폰 568×320)', (t) async {
    t.view.physicalSize = const Size(568, 320);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = await makeState();
    await t.pumpWidget(AlokdalokApp(state: s));
    await settle(t);
    t
        .state<NavigatorState>(find.byType(Navigator))
        .push(softRoute(gameScreen(GameKind.shape, 1, random: Random(2))));
    await settle(t, 1500);
    final screen = t.state(find.byType(ShapeGameScreen));
    t.view.physicalSize = const Size(320, 568);
    await settle(t, 300);
    expect(t.takeException(), isNull);
    t.view.physicalSize = const Size(568, 320);
    await settle(t, 300);
    expect(t.takeException(), isNull);
    expect(identical(t.state(find.byType(ShapeGameScreen)), screen), isTrue);
    await t.pumpWidget(const SizedBox());
    await settle(t, 3000);
  });

  group('화면이 다시 만들어져도 진행이 남는다 (화면 밖 진행 기억)', () {
    for (final kind in [
      GameKind.number,
      GameKind.color,
      GameKind.shape,
      GameKind.size,
      GameKind.hangul,
      GameKind.sum,
      GameKind.clock,
      GameKind.money,
    ]) {
      testWidgets('${kind.name}: 한 문제 맞힌 뒤 다시 열면 발자국 1개, 같은 문제', (t) async {
        t.view.physicalSize = const Size(844, 390);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final s = await makeState();
        Widget app() => AppScope(
          state: s,
          child: MaterialApp(home: gameScreen(kind, 1, random: Random(7))),
        );
        await t.pumpWidget(app());
        await settle(t, 1500);
        await solveOne(t, s, kind);
        expect(paws(t), 1);
        final round = s.rounds.peek(kind, 1)!.round;
        // 화면을 통째로 치웠다가 다시 만든다
        await t.pumpWidget(const SizedBox());
        await settle(t, 300);
        await t.pumpWidget(app());
        await settle(t, 800);
        expect(paws(t), 1);
        expect(identical(s.rounds.peek(kind, 1)!.round, round), isTrue);
        await t.pumpWidget(const SizedBox());
        await settle(t, 3000);
      });
    }

    testWidgets('짝 맞추기: 다시 열어도 같은 카드 판', (t) async {
      t.view.physicalSize = const Size(844, 390);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = await makeState();
      Widget app() => AppScope(
        state: s,
        child: MaterialApp(home: gameScreen(GameKind.match, 1)),
      );
      await t.pumpWidget(app());
      await settle(t, 800);
      final round = s.rounds.peek(GameKind.match, 1)!.round;
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(app());
      await settle(t, 800);
      expect(identical(s.rounds.peek(GameKind.match, 1)!.round, round), isTrue);
      await t.pumpWidget(const SizedBox());
      await settle(t, 3000);
    });

    test('판을 끝내거나 아이를 바꾸면 기억을 비운다', () async {
      final s = await makeState();
      RoundSnapshot snap() =>
          RoundSnapshot(done: 1, coins: 1, stars: 1, round: Object());
      s.rounds.save(GameKind.number, 1, snap());
      expect(s.rounds.length, 1);
      s.rounds.finish(GameKind.number, 1);
      expect(s.rounds.length, 0);
      s.rounds.save(GameKind.number, 2, snap());
      await s.resetAll();
      expect(s.rounds.length, 0);
    });
  });
}
