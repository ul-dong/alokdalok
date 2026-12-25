// 글자·숫자를 못 읽는 아이를 위한 말 안내: 숫자 놀이 보기 읽어 주기, 버튼 이름, 결과 화면의 다음 행동
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:alokdalok/data/item_catalog.dart';
import 'package:alokdalok/data/stages.dart';
import 'package:alokdalok/games/color_game/color_round.dart';
import 'package:alokdalok/games/match_game/match_round.dart';
import 'package:alokdalok/games/number_game/choice_reader.dart';
import 'package:alokdalok/games/number_game/number_game_screen.dart';
import 'package:alokdalok/games/shape_game/shape_round.dart';
import 'package:alokdalok/games/size_game/size_round.dart';
import 'package:alokdalok/l10n/l10n.dart';
import 'package:alokdalok/l10n/phrases.dart';
import 'package:alokdalok/services/audio_service.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/services/storage_service.dart';
import 'package:alokdalok/services/voice_lines.dart';
import 'package:alokdalok/widgets/button_voice.dart';
import 'package:alokdalok/widgets/common.dart';
import 'package:alokdalok/widgets/listen_again_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:alokdalok/theme/app_widgets.dart';

class _Audio extends RecordingAudio {
  int stops = 0;

  @override
  Future<void> stopVoice() async => stops++;
}

Finder _choice(String label) => find.byWidgetPredicate(
  (w) => w is AppPillButton && w.semanticLabel == label,
);

void main() {
  tearDown(() => L10n.use(AppLanguage.fallback));

  /// 숫자 놀이 1단계를 열고 (소리, 보기 숫자들)을 돌려준다
  Future<(_Audio, ValueNotifier<bool>)> open(
    WidgetTester t, {
    String lang = 'ko',
    bool voice = true,
  }) async {
    t.view.physicalSize = const Size(844, 390);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    L10n.use(Locale(lang));
    final audio = _Audio();
    final s = GameState(storage: MemoryStorage(), audio: audio);
    await s.load();
    await s.setNickname('별이');
    await s.setVoice(voice);
    final uncovered = ValueNotifier(true);
    addTearDown(uncovered.dispose);
    await t.pumpWidget(
      AppScope(
        state: s,
        child: MaterialApp(
          locale: Locale(lang),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ValueListenableBuilder(
            valueListenable: uncovered,
            builder: (_, on, child) => TickerMode(enabled: on, child: child!),
            child: NumberGameScreen(stageId: 1, random: Random(3)),
          ),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 900));
    return (audio, uncovered);
  }

  Future<void> wait(WidgetTester t, int ms) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  /// 화면에 보이는 보기 (왼쪽부터)
  List<int> choices(WidgetTester t) =>
      t.widget<ChoiceReader>(find.byType(ChoiceReader)).values();

  List<String> names(WidgetTester t) => [
    for (final n in choices(t)) Phrases.current.count(n),
  ];

  for (final lang in const ['ko', 'en']) {
    testWidgets('$lang: 4초쯤 안 누르면 보기를 왼쪽부터 한 번만 읽는다', (t) async {
      final (audio, _) = await open(t, lang: lang);
      expect(audio.spoken, isNotEmpty); // 문제
      final asked = audio.spoken.length;
      await wait(t, 2500);
      expect(audio.spoken, hasLength(asked), reason: '아직 기다린다');
      await wait(t, 6000);
      expect(audio.spoken.sublist(asked), names(t));
      // 화면에서도 정말 왼쪽부터다
      final xs = [for (final n in choices(t)) t.getCenter(_choice('$n')).dx];
      expect(xs, [...xs]..sort());
      await wait(t, 12000);
      expect(audio.spoken, hasLength(asked + names(t).length), reason: '한 번만');
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('$lang: 다시 듣기는 문제에 이어 보기도 읽는다', (t) async {
      final (audio, _) = await open(t, lang: lang);
      final prompt = audio.spoken.last;
      for (var k = 0; k < 2; k++) {
        audio.spoken.clear();
        await t.tap(find.byType(ListenAgainButton));
        await wait(t, 3500);
        expect(audio.spoken, [prompt, ...names(t)]);
      }
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('읽는 보기는 모두 똑같이 한 번씩 커졌다 돌아온다 (정답도)', (t) async {
    await open(t);
    final reader = t.widget<ChoiceReader>(find.byType(ChoiceReader));
    final seen = <int?>[];
    reader.reading.addListener(() => seen.add(reader.reading.value));
    await wait(t, 9000);
    expect(seen, [...choices(t), null]);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('보기를 누르면 읽기를 바로 멈추고 정답 처리가 먼저다', (t) async {
    final (audio, _) = await open(t);
    final reader = t.widget<ChoiceReader>(find.byType(ChoiceReader));
    for (var i = 0; i < 80 && reader.reading.value == null; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(reader.reading.value, choices(t).first);
    final all = names(t);
    await t.tap(_choice('${choices(t).last}'));
    await t.pump();
    expect(reader.reading.value, isNull);
    expect(audio.stops, greaterThan(0));
    audio.spoken.clear();
    await t.pump(const Duration(milliseconds: 1000));
    // 남은 보기("둘", "셋")를 이어 읽지 않는다
    expect(audio.spoken.take(2), isNot(equals(all.skip(1).take(2))));
    expect(reader.reading.value, isNull);
    await t.pumpWidget(const SizedBox());
    await wait(t, 4000); // 정답 처리에 남은 시간
  });

  testWidgets('덮개가 뜨면 멈추고, 기다리던 중이면 걷힌 뒤 다시 기다린다', (t) async {
    final (audio, uncovered) = await open(t);
    final asked = audio.spoken.length;
    await wait(t, 1000);
    uncovered.value = false;
    await wait(t, 9000);
    expect(audio.spoken, hasLength(asked), reason: '가려진 동안 말하지 않는다');
    uncovered.value = true;
    await wait(t, 3000);
    expect(audio.spoken, hasLength(asked), reason: '다시 4초를 기다린다');
    await wait(t, 1800);
    expect(audio.spoken.length, greaterThan(asked));
    // 읽는 중에 덮이면 거기서 그만두고 다시 시작하지 않는다
    uncovered.value = false;
    await t.pump();
    final said = audio.spoken.length;
    await wait(t, 4000);
    uncovered.value = true;
    await wait(t, 9000);
    expect(audio.spoken, hasLength(said));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('멈춤 화면에서는 읽지 않는다', (t) async {
    final (audio, _) = await open(t);
    await t.tap(find.bySemanticsLabel(L10n.current.game_pause).first);
    await wait(t, 300);
    final n = audio.spoken.length;
    await wait(t, 9000);
    expect(audio.spoken, hasLength(n));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('음성을 끄면 읽지도 강조하지도 않는다', (t) async {
    final (audio, _) = await open(t, voice: false);
    final reader = t.widget<ChoiceReader>(find.byType(ChoiceReader));
    final seen = <int?>[];
    reader.reading.addListener(() => seen.add(reader.reading.value));
    await wait(t, 9000);
    expect(audio.spoken, isEmpty);
    expect(seen.whereType<int>(), isEmpty);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('버튼을 꾹 누르면 이름을 말하고, 누른 것으로 치지 않는다', (t) async {
    final (audio, _) = await open(t);
    audio.spoken.clear();
    var taps = 0;
    final s = AppScope.read(t.element(find.byType(NumberGameScreen)));
    await t.pumpWidget(
      AppScope(
        state: s,
        child: MaterialApp(
          home: Center(
            child: AppPillButton(
              semanticLabel: L10n.current.shop_putOn,
              onTap: () => taps++,
              child: const Text('입기'),
            ),
          ),
        ),
      ),
    );
    await t.longPress(find.byType(AppPillButton));
    await t.pump(const Duration(milliseconds: 300));
    expect(audio.spoken, [L10n.current.shop_putOn]);
    expect(taps, 0);
    await t.tap(find.byType(AppPillButton));
    expect(taps, 1);
    await t.pumpWidget(const SizedBox());
  });

  for (final lang in const ['ko', 'en']) {
    test('$lang: 새 말 안내와 네 놀이의 모든 문제가 녹음되어 있다', () {
      L10n.use(Locale(lang));
      final l = L10n.current;
      final pack = VoicePack(
        (jsonDecode(
          File('assets/voice/$lang/manifest.json').readAsStringSync(),
        ) as Map).cast<String, String>(),
        folder: VoicePack.folderOf(lang),
      );
      void spoken(String line) =>
          expect(pack.plan(line), isNotNull, reason: '"$line"');
      for (final n in ButtonVoice.names(l)) {
        spoken(n);
        expect(ButtonVoice.of(n), isNotNull);
      }
      spoken(l.game_nextAskSay);
      spoken(l.game_oneMore);
      for (var n = 1; n <= 10; n++) {
        spoken(Phrases.current.count(n));
      }
      for (final i in ItemCatalog.all) {
        spoken(l.shop_buyAskSay(i.name));
        spoken(l.shop_saveUpSay(i.name));
      }
      final r = Random(1);
      for (var k = 0; k < 40; k++) {
        for (final s in Stages.color) {
          spoken(ColorQuestion.generate(s, r).prompt);
        }
        for (final s in Stages.shape) {
          spoken(ShapeQuestion.generate(s, r).prompt);
        }
        for (final s in Stages.size) {
          spoken(SizeQuestion.generate(s, r).prompt);
        }
      }
      spoken(MatchBoard.prompt);
    });
  }
}
