// 놀이 화면 시안3 배치 (2026-12-24): 위 말풍선 질문(친구의 말), 왼쪽 아래 큰 친구(탈것을 고르면 타고),
// 장면 속 문제와 보기, 아래 모래 길의 발자국 돌 진행과 골인 깃발.
import 'dart:math';

import 'package:alokdalok/character/character_view.dart';
import 'package:alokdalok/games/common/fence.dart';
import 'package:alokdalok/games/common/game_frame.dart';
import 'package:alokdalok/games/common/paw_stones.dart';
import 'package:alokdalok/games/common/quiz_widgets.dart';
import 'package:alokdalok/games/game_entry.dart';
import 'package:alokdalok/games/number_game/number_game_screen.dart';
import 'package:alokdalok/games/number_game/number_round.dart';
import 'package:alokdalok/l10n/l10n.dart';
import 'package:alokdalok/services/audio_service.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/services/storage_service.dart';
import 'package:alokdalok/vehicle/ride_view.dart';
import 'package:alokdalok/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:alokdalok/theme/app_widgets.dart';

Future<GameState> makeState({String? ride}) async {
  final s = GameState(storage: MemoryStorage(), audio: RecordingAudio());
  await s.load();
  await s.setNickname('abc1');
  if (ride != null) {
    for (var i = 0; i < 60; i++) {
      await s.rewardCorrect(firstTry: true);
    }
    await s.buyVehicle(ride);
    await s.setRide(ride);
  }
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

Future<void> setSize(WidgetTester t, Size size) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

Finder choiceButton(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(AppPillButton));

int litStones(WidgetTester t) =>
    t.widgetList<PawStone>(find.byType(PawStone)).where((s) => s.lit).length;

Future<void> close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await settle(t, 3000);
}

void main() {
  testWidgets('발자국 돌: 5개, 맞힐 때마다 하나씩 찍히고 위 발자국 줄·아래 길은 없다', (t) async {
    await setSize(t, const Size(844, 390));
    final s = await makeState();
    await t.pumpWidget(
      wrap(s, NumberGameScreen(stageId: 1, random: Random(5))),
    );
    await settle(t, 900);
    expect(find.byType(PawStone), findsNWidgets(5));
    expect(litStones(t), 0);
    for (var k = 1; k <= 2; k++) {
      final q =
          (s.rounds.peek(GameKind.number, 1)!.round as NumberRound).question;
      await t.tap(choiceButton('${q.count}'));
      await settle(t, 9000);
      expect(litStones(t), k);
      expect(t.widget<PawStones>(find.byType(PawStones)).done, k);
    }
    // 돌은 친구 오른쪽, 보기 아래 모래 길에
    final stones = t.getRect(find.byType(PawStones));
    final friend = t.getRect(find.byKey(GameStage.friendKey));
    expect(stones.left, greaterThanOrEqualTo(friend.right));
    expect(stones.bottom, greaterThan(390 * .9));
    await close(t);
  });

  testWidgets('맞히면 왼쪽 아래 큰 친구가 폴짝 (cheer가 오른다)', (t) async {
    await setSize(t, const Size(844, 390));
    final s = await makeState();
    await t.pumpWidget(
      wrap(s, NumberGameScreen(stageId: 1, random: Random(5))),
    );
    await settle(t, 900);
    CharacterView friend() => t.widget<CharacterView>(
      find.descendant(
        of: find.byKey(GameStage.friendKey),
        matching: find.byType(CharacterView),
      ),
    );
    final before = friend().cheer;
    final q =
        (s.rounds.peek(GameKind.number, 1)!.round as NumberRound).question;
    await t.tap(choiceButton('${q.count}'));
    await settle(t, 300);
    expect(friend().cheer, greaterThan(before));
    // 친구가 크다: 화면 높이의 40% 이상
    expect(
      t.getSize(find.byType(CharacterView).first).height,
      greaterThan(390 * .4),
    );
    await close(t);
  });

  testWidgets('틀리면 위 말풍선에 친구의 말 "다시 찾아볼까요?"가 뜬다', (t) async {
    await setSize(t, const Size(844, 390));
    final s = await makeState();
    await t.pumpWidget(
      wrap(s, NumberGameScreen(stageId: 1, random: Random(5))),
    );
    await settle(t, 900);
    final q =
        (s.rounds.peek(GameKind.number, 1)!.round as NumberRound).question;
    expect(
      find.descendant(
        of: find.byKey(QuizCard.bubbleKey),
        matching: find.text(q.prompt),
      ),
      findsOneWidget,
    );
    await t.tap(choiceButton('${q.choices.firstWhere((c) => c != q.count)}'));
    // 같이 세기 판이 내려가면 "다시 찾아볼까요?"가 뜬다
    final retry = find.text(L10n.current.game_tryAgainSay);
    for (var i = 0; i < 200 && retry.evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(
      find.descendant(
        of: find.byKey(QuizCard.bubbleKey),
        matching: find.text(L10n.current.game_tryAgainSay),
      ),
      findsOneWidget,
    );
    // 3초 뒤에는 문제 글로 돌아와서 부모도 문제를 다시 볼 수 있다
    await settle(t, 3200);
    expect(
      find.descendant(
        of: find.byKey(QuizCard.bubbleKey),
        matching: find.text(q.prompt),
      ),
      findsOneWidget,
    );
    expect(find.text(L10n.current.game_tryAgainSay), findsNothing);
    await close(t);
  });

  for (final size in const [Size(568, 320), Size(844, 390), Size(1280, 800)]) {
    testWidgets('탈것을 고르면 왼쪽 아래 친구가 탈것을 탄다 (${size.width.toInt()})', (t) async {
      await setSize(t, size);
      final s = await makeState(ride: 'car');
      await t.pumpWidget(
        wrap(s, gameScreen(GameKind.shape, 1, random: Random(3))),
      );
      await settle(t, 900);
      expect(t.takeException(), isNull);
      final friend = find.byKey(GameStage.friendKey);
      expect(
        find.descendant(of: friend, matching: find.byType(RideView)),
        findsOneWidget,
      );
      final r = t.getRect(friend);
      expect(r.left, lessThan(size.width * .1), reason: '왼쪽');
      expect(r.bottom, greaterThan(size.height * .8), reason: '아래');
      final body = t.getRect(find.byKey(QuizCard.bodyKey));
      expect(r.right, lessThanOrEqualTo(body.left), reason: '보기와 겹치지 않는다');
      await close(t);
    });
  }

  // 아홉 놀이 × 세 화면 크기 × 걷기·타기: 넘침 없이 시안3 자리에 놓인다
  for (final size in const [Size(568, 320), Size(844, 390), Size(1280, 800)]) {
    for (final kind in GameKind.values) {
      testWidgets('${kind.name} ${size.width.toInt()}: 넘침 없음, 말풍선·친구·보기·돌 자리', (
        t,
      ) async {
        await setSize(t, size);
        for (final ride in [null, 'balloon']) {
          final s = await makeState(ride: ride);
          await t.pumpWidget(wrap(s, gameScreen(kind, 1, random: Random(2))));
          await settle(t, 900);
          final why = '${kind.name} ${ride ?? '걷기'}';
          expect(t.takeException(), isNull, reason: why);
          final bubble = t.getRect(find.byKey(QuizCard.bubbleKey));
          final body = t.getRect(find.byKey(QuizCard.bodyKey));
          final friend = t.getRect(find.byKey(GameStage.friendKey));
          final stones = t.getRect(find.byType(PawStones));
          expect(bubble.bottom, lessThanOrEqualTo(body.top), reason: why);
          expect(friend.right, lessThanOrEqualTo(body.left), reason: why);
          expect(
            stones.top,
            greaterThanOrEqualTo(body.bottom - 1),
            reason: why,
          );
          expect(
            stones.bottom,
            lessThanOrEqualTo(size.height + .5),
            reason: why,
          );
          // 멈춤 단추와 코인은 말풍선 양옆 위 줄에
          final pause = t.getRect(find.byType(AppIconButton).first);
          expect(pause.right, lessThanOrEqualTo(bubble.left), reason: why);
          expect(pause.shortestSide, greaterThanOrEqualTo(60), reason: why);
          await close(t);
        }
      });
    }
  }

  for (final size in const [Size(568, 320), Size(844, 390), Size(1280, 800)]) {
    testWidgets('풀밭 울타리: 모래 길 위·친구 뒤에 서고 누름을 가로채지 않는다 ${size.width}', (
      t,
    ) async {
      await setSize(t, size);
      final s = await makeState();
      await t.pumpWidget(
        wrap(s, NumberGameScreen(stageId: 1, random: Random(5))),
      );
      await settle(t, 900);
      expect(t.takeException(), isNull);
      expect(find.byType(FenceDecor), findsOneWidget);
      final fence = t.getRect(find.byKey(GameStage.fenceKey));
      final stones = t.getRect(find.byType(PawStones));
      final friend = t.getRect(find.byKey(GameStage.friendKey));
      // 화면 아래쪽 풀밭에, 발자국 돌 위에 선다
      expect(fence.top, greaterThan(size.height * .5));
      expect(fence.bottom, lessThan(stones.bottom));
      expect(fence.left, greaterThan(friend.left));
      expect(fence.right, lessThan(size.width * .7));
      // 배경 그림: 누르는 자리가 아니고, 친구보다 먼저(뒤에) 그린다
      final hits = t.hitTestOnBinding(fence.center).path.map((e) => e.target);
      final fencePaint = t.renderObject(
        find.descendant(
          of: find.byType(FenceDecor),
          matching: find.byType(CustomPaint),
        ),
      );
      expect(hits, isNot(contains(fencePaint)));
      final order = find
          .descendant(
            of: find.byType(Stack),
            matching: find.byWidgetPredicate(
              (w) => w is FenceDecor || w.key == GameStage.friendKey,
            ),
          )
          .evaluate()
          .map((e) => e.widget is FenceDecor ? 'fence' : 'friend')
          .toSet()
          .toList();
      expect(order, ['fence', 'friend']);
      await close(t);
    });
  }
}
