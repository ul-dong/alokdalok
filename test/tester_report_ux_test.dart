// 2026-12 테스터 보고 다듬기: 숫자판 제목·말풍선, 세는 동안 막힘 표시, 친구 칸 온몸, 이름 짓기 주사위.
import 'dart:math';
import 'dart:ui' as ui;

import 'package:alokdalok/character/animal_painter.dart';
import 'package:alokdalok/character/nickname.dart';
import 'package:alokdalok/character/zodiac.dart';
import 'package:alokdalok/data/stages.dart';
import 'package:alokdalok/games/common/quiz_widgets.dart';
import 'package:alokdalok/games/number_game/number_game_screen.dart';
import 'package:alokdalok/games/number_game/number_round.dart';
import 'package:alokdalok/screens/nickname_screen.dart';
import 'package:alokdalok/screens/zodiac_picker_screen.dart';
import 'package:alokdalok/services/audio_service.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/services/storage_service.dart';
import 'package:alokdalok/widgets/button_voice.dart';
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

void setSize(WidgetTester t, Size size) {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

Future<void> settle(WidgetTester t, [int ms = 600]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder choiceButton(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(AppPillButton));

int seedWithCount(int min) {
  for (var seed = 1; seed < 500; seed++) {
    if (NumberQuestion.generate(Stages.number[0], Random(seed)).count >= min) {
      return seed;
    }
  }
  throw StateError('no seed');
}

const sizes = [Size(568, 320), Size(844, 390), Size(1280, 800)];

void main() {
  group('숫자 놀이: 힌트 뒤 정답', () {
    for (final size in sizes) {
      testWidgets('틀림 → 같이 세기(누르면 판이 흔들림) → 정답: 제목·말풍선이 바뀐다 $size', (t) async {
        setSize(t, size);
        final s = await makeState();
        final audio = s.audio as RecordingAudio;
        final seed = seedWithCount(3);
        final q = NumberQuestion.generate(Stages.number[0], Random(seed));
        await t.pumpWidget(
          wrap(s, NumberGameScreen(stageId: 1, random: Random(seed))),
        );
        await settle(t, 900);
        final wrong = q.choices.firstWhere((c) => c != q.count);
        await t.tap(choiceButton('$wrong'));
        await settle(t, 1500);

        // 같이 세는 동안: 보기를 덮은 판을 누르면 반응(흔들림·작은 소리)이 있고, 고른 것으로 치지 않는다
        expect(find.byType(CountBoard), findsOneWidget);
        expect(find.text(NumberGameScreen.boardTitle), findsWidgets);
        final coins = s.coins;
        final taps = audio.played.where((p) => p == Sfx.tap).length;
        await t.tap(find.byType(CountBoard), warnIfMissed: false);
        await t.pump();
        await t.pump(const Duration(milliseconds: 100));
        expect(t.state<BlockedNudgeState>(find.byType(BlockedNudge)).nudges, 1);
        final shaken = t.widget<Transform>(
          find
              .descendant(
                of: find.byType(BlockedNudge),
                matching: find.byType(Transform),
              )
              .first,
        );
        expect(shaken.transform.isIdentity(), isFalse, reason: '흔들리는 중');
        expect(audio.played.where((p) => p == Sfx.tap).length, taps + 1);
        expect(s.coins, coins);

        // 판이 내려가면: 말풍선은 "같이 세어 볼까요?" 대신 다시 고르자는 말 (3초 동안)
        for (
          var i = 0;
          i < 100 && find.byType(CountBoard).evaluate().isNotEmpty;
          i++
        ) {
          await t.pump(const Duration(milliseconds: 100));
        }
        await settle(t, 600);
        expect(find.byType(CountBoard), findsNothing);
        expect(find.text(NumberGameScreen.boardTitle), findsNothing);
        expect(find.text('다시 찾아볼까요?'), findsWidgets);

        // 정답: 판 제목은 글 대신 별, 말풍선은 칭찬
        await t.tap(choiceButton('${q.count}'));
        await settle(t, 1200);
        expect(find.byType(CountBoard), findsOneWidget);
        expect(find.byKey(CountBoard.cheerKey), findsOneWidget);
        expect(find.text(NumberGameScreen.boardTitle), findsNothing);
        expect(find.text(NumberGameScreen.praise), findsWidgets);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
        await settle(t, 3000);
      });
    }
  });

  group('친구 고르기: 온몸이 칸 안에', () {
    testWidgets('24마리 모두 그림이 온몸 영역(ZodiacTile.body) 밖으로 나가지 않는다', (t) async {
      const body = ZodiacTile.body;
      await t.runAsync(() async {
        for (final z in Zodiac.values) {
          // 온몸 영역보다 넉넉한 캔버스에 그리고, 영역 밖에 칠해진 점이 있는지 본다
          const pad = 40.0;
          final w = (body.width + pad * 2).toInt();
          final h = (body.height + pad * 2).toInt();
          final rec = ui.PictureRecorder();
          final c = Canvas(rec)..translate(pad - body.left, pad - body.top);
          AnimalPainter(
            zodiac: z,
            items: const {},
          ).paint(c, AnimalPainter.design);
          final img = await rec.endRecording().toImage(w, h);
          final bytes = (await img.toByteData())!;
          var outside = 0;
          for (var y = 0; y < h; y++) {
            for (var x = 0; x < w; x++) {
              final inBody = x >= pad && x < w - pad && y >= pad && y < h - pad;
              if (!inBody && bytes.getUint8((y * w + x) * 4 + 3) > 20) {
                outside++;
              }
            }
          }
          expect(outside, 0, reason: '${z.name}: 온몸 영역 밖 $outside점');
        }
      });
    });

    for (final size in sizes) {
      testWidgets('칸이 화면 높이를 쓰고(빈자리 적게) 72 이상 $size', (t) async {
        setSize(t, size);
        final s = await makeState();
        await t.pumpWidget(wrap(s, const ZodiacPickerScreen(onboarding: true)));
        await settle(t);
        final pager = t.getRect(find.byType(FriendPager));
        final tiles = find.byType(ZodiacTile);
        final top = t.getRect(tiles.first).top;
        final bottom = t.getRect(tiles.last).bottom;
        final tile = t.getSize(tiles.first);
        expect(tile.shortestSide, greaterThanOrEqualTo(72));
        // 칸 높이가 판을 거의 다 쓰거나(위아래 빈자리 작음), 세로로 긴 한계까지 컸다
        final used = (bottom - top) / (pager.height - 20);
        expect(
          used > .9 || tile.height >= tile.width * FriendPager.maxTall - 1,
          isTrue,
          reason: 'used $used tile $tile',
        );
      });
    }
  });

  group('이름 짓기', () {
    for (final size in sizes) {
      testWidgets('주사위로 이름 받기, 큰 친구, 짧은 부모님 안내 $size', (t) async {
        setSize(t, size);
        final s = await makeState();
        final audio = s.audio as RecordingAudio;
        await t.pumpWidget(wrap(s, const NicknameScreen(onboarding: true)));
        await settle(t);
        expect(t.takeException(), isNull);
        // 주사위: 72 안팎의 큰 단추, 꾹 누르면 녹음된 이름표를 말한다
        final dice = find.byKey(NicknameScreen.diceKey);
        expect(t.getSize(dice).shortestSide, greaterThanOrEqualTo(60));
        expect(ButtonVoice.of('아무거나 지어 줘'), '아무거나 지어 줘');
        await t.tap(dice);
        await settle(t, 500);
        final field = t.widget<TextField>(find.byType(TextField));
        final name = field.controller!.text;
        expect(Nickname.randomPool, contains(name));
        expect(audio.spoken.last, name, reason: '받은 이름을 말해 준다');
        // 또 누르면 다른 이름
        await t.tap(dice);
        await settle(t, 500);
        expect(field.controller!.text, isNot(name));
        // 좋아요를 누르면 그 이름으로 정한다 (기기 안에만 저장)
        await t.tap(find.text('좋아요'));
        await settle(t);
        expect(s.nickname, isNot('abc1'));
        expect(Nickname.randomPool, contains(s.nickname));
      });

      testWidgets('친구는 왼쪽 칸 가운데에 크게, 안내는 두 줄 이하 큰 글씨 $size', (t) async {
        setSize(t, size);
        final s = await makeState();
        await t.pumpWidget(wrap(s, const NicknameScreen(onboarding: true)));
        await settle(t);
        final ch = t.getRect(find.byKey(NicknameScreen.characterKey));
        final card = t.getRect(find.byType(AppCard));
        // 화면 높이의 절반 넘게, 왼쪽 칸 가운데쯤
        expect(ch.height, greaterThan(size.height * .5), reason: '$ch');
        final leftMid = card.left / 2;
        expect((ch.center.dx - leftMid).abs(), lessThan(card.left * .2));
        final note = find.byKey(NicknameScreen.noteKey);
        final style = t.widget<Text>(note).style!;
        expect(style.fontSize, greaterThanOrEqualTo(16));
        final lines = (t.getSize(note).height / (style.fontSize! * 1.25))
            .round();
        expect(lines, lessThanOrEqualTo(2));
      });
    }
  });
}
