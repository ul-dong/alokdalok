// 디자인 일관성 정리 (2026-12-25): 토큰 값과, 화면들이 공통 위젯만 쓰는지 확인한다.
import 'dart:math';

import 'package:alokdalok/character/character_view.dart';
import 'package:alokdalok/games/common/quiz_widgets.dart';
import 'package:alokdalok/games/game_entry.dart';
import 'package:alokdalok/screens/home_screen.dart';
import 'package:alokdalok/screens/playground_screen.dart';
import 'package:alokdalok/services/audio_service.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/services/storage_service.dart';
import 'package:alokdalok/theme/app_widgets.dart';
import 'package:alokdalok/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<GameState> _state() async {
  final s = GameState(storage: MemoryStorage(), audio: RecordingAudio());
  await s.load();
  await s.setNickname('abc1');
  return s;
}

Widget _wrap(GameState s, Widget home) => AppScope(
  state: s,
  child: MaterialApp(home: home),
);

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 3));
}

void main() {
  group('토큰', () {
    test('글자 4단계, 아이 화면 보조 글자 18px 이상', () {
      expect(AppText.caption, greaterThanOrEqualTo(18));
      expect(
        [AppText.caption, AppText.body, AppText.button, AppText.title],
        orderedEquals(
          [
            ...{AppText.caption, AppText.body, AppText.button, AppText.title},
          ]..sort(),
        ),
      );
    });

    test('모서리 2단계, 그림자 4~6px 한 종류', () {
      expect(AppRadius.chip, lessThan(AppRadius.card));
      expect(AppShadow.depth, inInclusiveRange(4, 6));
      expect(AppShadow.card.single.blurRadius, 0, reason: '번지지 않는 단색 그림자');
    });

    test('기본 버튼 칸 60px 이상', () {
      expect(AppIconButton.defaultSize, greaterThanOrEqualTo(60));
    });
  });

  group('놀이 화면: 모든 놀이 같은 배치', () {
    for (final kind in GameKind.values) {
      testWidgets(kind.name, (t) async {
        t.view.physicalSize = const Size(844, 390);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final s = await _state();
        await t.pumpWidget(_wrap(s, gameScreen(kind, 1, random: Random(3))));
        await _settle(t);
        // 멈춤은 다른 화면의 아이콘 버튼과 같은 흰 AppIconButton
        final pause = find.ancestor(
          of: find.byIcon(Icons.pause_rounded),
          matching: find.byType(AppIconButton),
        );
        expect(pause, findsOneWidget);
        expect(t.widget<AppIconButton>(pause).accent, isFalse);
        expect(find.byType(SpeechBubble), findsOneWidget);
        expect(find.byType(QuestionCard), findsOneWidget);
        expect(find.byType(ProgressTrack), findsOneWidget);
        // 말풍선 꼬리는 짧게
        final bubble = t.widget<SpeechBubble>(find.byType(SpeechBubble));
        expect(bubble.tail, lessThanOrEqualTo(SpeechBubble.defaultTail));
        // 문제 칸은 말풍선 아래, 진행 트랙 위
        final card = t.getRect(find.byType(QuestionCard));
        expect(
          card.top,
          greaterThan(t.getRect(find.byKey(QuizCard.bubbleKey)).bottom),
        );
        expect(
          card.bottom,
          lessThanOrEqualTo(t.getRect(find.byType(ProgressTrack)).top + 1),
        );
        await _close(t);
      });
    }
  });

  testWidgets('놀이터: 이름표 아홉 개가 모두 같은 흰 바탕', (t) async {
    t.view.physicalSize = const Size(1280, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = await _state();
    await t.pumpWidget(_wrap(s, const PlaygroundScreen()));
    await _settle(t);
    for (final el in find.byType(RideNameTag).evaluate()) {
      final box = find.descendant(
        of: find.byWidget(el.widget),
        matching: find.byType(Container),
      );
      final deco = t.widget<Container>(box.first).decoration! as BoxDecoration;
      expect(deco.color, AppColors.card);
    }
    await _close(t);
  });

  testWidgets('홈: 친구는 한 번만, 이어서 하기는 ▶ 재생', (t) async {
    t.view.physicalSize = const Size(1024, 768);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = await _state();
    await s.rememberPlay(GameKind.number, 1);
    await t.pumpWidget(_wrap(s, const HomeScreen()));
    await _settle(t);
    expect(find.byType(CharacterView), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
    expect(find.byIcon(Icons.replay_rounded), findsNothing);
    await _close(t);
  });
}
