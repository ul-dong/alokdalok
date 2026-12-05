// 한글·셈·시계·동전 놀이: 문제 생성, 판정, 저장(v11), 언어별 숨김, 화면 흐름
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:alokdalok/data/stages.dart';
import 'package:alokdalok/games/clock_game/clock_art.dart';
import 'package:alokdalok/games/clock_game/clock_round.dart';
import 'package:alokdalok/games/common/pick_game.dart';
import 'package:alokdalok/games/common/quiz_widgets.dart';
import 'package:alokdalok/games/game_entry.dart';
import 'package:alokdalok/games/hangul_game/hangul_round.dart';
import 'package:alokdalok/games/money_game/money_round.dart';
import 'package:alokdalok/games/number_game/choice_reader.dart';
import 'package:alokdalok/games/sum_game/sum_round.dart';
import 'package:alokdalok/l10n/l10n.dart';
import 'package:alokdalok/l10n/phrases.dart';
import 'package:alokdalok/screens/playground_screen.dart';
import 'package:alokdalok/services/audio_service.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/services/save_data.dart';
import 'package:alokdalok/widgets/common.dart';
import 'package:alokdalok/widgets/paged_grid.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'l10n_screens.dart';
import 'new_games.dart';

final _newGames = GameKind.values.skip(5).toList();

/// 단계별로 씨앗 200개 × 이어지는 문제 5개
void _everyQuestion(void Function(GameKind, int stage, PickQuestion) check) {
  for (var seed = 0; seed < 200; seed++) {
    for (final e in pickQuestions(Random(seed)).entries) {
      for (final q in e.value) {
        check(e.key.$1, e.key.$2, q);
      }
    }
  }
}

Future<void> _wait(WidgetTester t, int ms) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  tearDown(() => L10n.use(AppLanguage.fallback));

  group('문제 만들기', () {
    test('보기는 2~4개, 모두 다르고 정답은 하나, 단계는 5개씩', () {
      for (final g in _newGames) {
        expect(g.stageCount, 5, reason: g.name);
      }
      _everyQuestion((g, stage, q) {
        final why = '${g.name} $stage';
        expect(q.choiceCount, inInclusiveRange(2, 4), reason: why);
        expect(q.answerIndex, inInclusiveRange(0, q.choiceCount - 1));
        final lines = {for (var i = 0; i < q.choiceCount; i++) q.choiceLine(i)};
        expect(lines, hasLength(q.choiceCount), reason: '$why $lines');
      });
    });

    test('바로 앞과 똑같은 문제는 내지 않고, 정답 자리는 골고루', () {
      final seen = <(GameKind, int), Set<int>>{};
      for (var seed = 0; seed < 100; seed++) {
        for (final e in pickQuestions(Random(seed)).entries) {
          for (final (i, q) in e.value.indexed) {
            seen.putIfAbsent(e.key, () => {}).add(q.answerIndex);
            if (i == 0) continue;
            final p = e.value[i - 1];
            expect(
              (q.prompt, q.choiceLine(q.answerIndex)),
              isNot((p.prompt, p.choiceLine(p.answerIndex))),
              reason: '${e.key}',
            );
          }
        }
      }
      for (final e in seen.entries) {
        expect(e.value.length, greaterThanOrEqualTo(2), reason: '${e.key}');
      }
    });

    test('판정: 틀려도 깎지 않고 힌트, 두 번 틀리면 정답이 빛나고, 맞히면 끝', () {
      final q = pickQuestions(Random(1))[(GameKind.hangul, 5)]!.first;
      final r = PickRound(q);
      final wrong = [
        for (var i = 0; i < q.choiceCount; i++)
          if (i != q.answerIndex) i,
      ];
      expect(r.answer(-1), AnswerOutcome.ignored);
      expect(r.answer(q.choiceCount), AnswerOutcome.ignored);
      expect(r.answer(wrong[0]), AnswerOutcome.wrong);
      expect(r.answer(wrong[0]), AnswerOutcome.ignored);
      expect((r.showHint, r.highlightAnswer, r.firstTry), (true, false, false));
      expect(r.answer(wrong[1]), AnswerOutcome.wrong);
      expect(r.highlightAnswer, isTrue);
      expect(r.answer(q.answerIndex), AnswerOutcome.correct);
      expect(r.answer(q.answerIndex), AnswerOutcome.ignored);
    });
  });

  group('한글 놀이', () {
    test('같은 글자 → 들은 글자 → 그림의 첫 글자 순서', () {
      expect(
        [for (final s in Stages.hangul) s.ask],
        [
          HangulAsk.same,
          HangulAsk.same,
          HangulAsk.heard,
          HangulAsk.heard,
          HangulAsk.first,
        ],
      );
    });

    test('그림 낱말은 그 글자로 시작한다', () {
      for (final l in HangulLetter.values) {
        expect(l.word == null, l.pic == null);
        if (l.word != null) expect(l.word, startsWith(l.text));
      }
    });

    test('글로는 답을 알 수 없고, 읽어 주기는 첫 글자 찾기에서만', () {
      _everyQuestion((g, _, q) {
        if (q is! HangulQuestion) return;
        expect(q.readsChoices, q.ask == HangulAsk.first);
        // 또렷한지 확인하지 못한 소리는 낱말 없이 글자만 들려주지 않는다
        if (q.readsChoices) {
          expect(q.choices.every((l) => l.clearAlone), isTrue);
        }
        for (final line in [q.prompt, q.praise, q.wrongLine(0)]) {
          expect(line, isNot(matches(RegExp('^(바|하|차)!'))));
        }
        if (q.ask != HangulAsk.same) expect(q.answer.word, isNotNull);
        if (q.ask == HangulAsk.first) {
          // 문제는 낱말만 말하고 답 글자를 따로 말하지 않는다
          expect(q.prompt.split(' '), isNot(contains(q.answer.text)));
        }
      });
    });
  });

  group('셈 놀이', () {
    test('더하기 3 → 5 → 빼기 5 → 10 → 섞어서, 늘 한 마리 이상 남는다', () {
      final modes = <int, Set<bool>>{};
      _everyQuestion((g, stage, q) {
        if (q is! SumQuestion) return;
        modes.putIfAbsent(stage, () => {}).add(q.plus);
        final most = max(q.start, q.answer);
        expect(q.start, greaterThanOrEqualTo(1));
        expect(q.answer, greaterThanOrEqualTo(1));
        expect(q.change.abs(), inInclusiveRange(1, SumQuestion.maxChange));
        expect(most, lessThanOrEqualTo(Stages.sum[stage - 1].max));
        expect(q.choices.where((n) => n == q.start + q.change), hasLength(1));
        expect(q.steps, hasLength(q.answer), reason: '답까지 센다');
        expect(q.equation, isNot(contains('=')), reason: '식에 답은 없다');
      });
      expect(modes, {
        1: {true},
        2: {true},
        3: {false},
        4: {true},
        5: {true, false},
      });
    });
  });

  group('시계 놀이', () {
    test('바늘: 정각에는 시침이 숫자에, 30분에는 두 숫자의 가운데에', () {
      const turn = 2 * pi;
      for (var h = 1; h <= 12; h++) {
        final at = (h % 12) * turn / 12;
        final next = at + turn / 12;
        final oclock = ClockTime(h), half = ClockTime(h, half: true);
        expect(ClockPainter.hourAngle(oclock), closeTo(at, 1e-9));
        expect(ClockPainter.minuteAngle(oclock), 0);
        expect(ClockPainter.hourAngle(half), closeTo((at + next) / 2, 1e-9));
        expect(ClockPainter.minuteAngle(half), closeTo(turn / 2, 1e-9));
      }
    });

    test('몇 시 → 들은 시각의 시계 → 몇 시 반, 쉬운 단계는 시각이 멀다', () {
      _everyQuestion((g, stage, q) {
        if (q is! ClockQuestion) return;
        final st = Stages.clock[stage - 1];
        expect((q.find, q.answer.half), (st.find, st.half));
        expect(q.choices, hasLength(st.choiceCount));
        // 들은 시각을 찾는 문제에서 보기를 읽으면 답을 알려 주는 셈이다
        expect(q.readsChoices, !q.find);
        for (final a in q.choices) {
          for (final b in q.choices) {
            if (a == b || a.half != b.half) continue;
            expect(
              ClockQuestion.distance(a, b),
              greaterThanOrEqualTo(st.apart),
            );
          }
        }
      });
    });

    test('읽기: 세 시, 열두 시 반 / 조사도 맞게', () {
      const p = Phrases.ko;
      const t = ClockTime(12, half: true);
      expect(p.sayTime(const ClockTime(3)), '세 시!');
      expect(p.findTime(const ClockTime(3)), '세 시를 찾아볼까요?');
      expect(p.findTime(t), '열두 시 반을 찾아볼까요?');
      expect(p.thisIsTime(const ClockTime(11)), '이건 열한 시예요.');
      expect(p.thisIsTime(t), '이건 열두 시 반이에요.');
      expect(Phrases.en.sayTime(const ClockTime(3)), "Three o'clock!");
      expect(Phrases.en.findTime(t), 'Can you find twelve thirty?');
    });
  });

  group('동전 놀이', () {
    test('보기의 금액은 모두 다르고 정답 금액은 하나뿐', () {
      _everyQuestion((g, stage, q) {
        if (q is! MoneyQuestion) return;
        final st = Stages.money[stage - 1];
        expect((q.ask, q.coins.length), (st.ask, st.coins));
        final totals = q.choices.map(MoneyQuestion.total).toList();
        expect(totals.toSet(), hasLength(st.choiceCount));
        final sum = q.coins.fold(0, (a, b) => a + b);
        expect(totals[q.answerIndex], sum);
        expect(totals.where((t) => t == sum), hasLength(1));
        expect(q.coins.every(MoneyQuestion.units.contains), isTrue);
        // 이름을 말해 주는 문제와 그림을 맞춰 보는 문제는 읽어 주지 않는다
        expect(q.readsChoices, q.ask == MoneyAsk.sum);
        if (q.ask == MoneyAsk.sum) {
          expect(q.steps, hasLength(q.coins.length));
          expect(q.steps.last, Phrases.current.sayWon(sum));
        }
      });
    });

    test('읽기: 백 원, 백오십 원 (일백 원이 아니다)', () {
      final ko = Phrases.ko, en = Phrases.en;
      expect([10, 50, 100, 500].map(ko.sayWon), [
        '십 원!',
        '오십 원!',
        '백 원!',
        '오백 원!',
      ]);
      expect(ko.sayWon(110), '백십 원!');
      expect(ko.thisIsWon(660), '이건 육백육십 원이에요.');
      expect(ko.findWon(100), '백 원을 찾아볼까요?');
      expect(en.sayWon(150), 'One hundred fifty won!');
      expect(en.findWon(10), 'Can you find ten won?');
    });

    test('앱 안의 코인·상점·결제와 이어지지 않는다', () {
      for (final f in Directory('lib/games/money_game').listSync()) {
        final src = File(f.path).readAsStringSync();
        for (final word in [
          'CoinIcon',
          'shop',
          'billing',
          'entitlement',
          'state.coins',
          'spend',
        ]) {
          expect(src, isNot(contains(word)), reason: '${f.path}: $word');
        }
      }
      for (final code in ['ko', 'en']) {
        final lines = pickGameLines(code).join(' ').toLowerCase();
        for (final word in ['코인', '사 ', '살까요', '가격', 'coin', 'buy', 'price']) {
          expect(lines, isNot(contains(word)));
        }
      }
    });
  });

  group('저장 v11과 예전 진행', () {
    test('v10 저장값: 다섯 놀이의 진행은 그대로, 새 놀이는 1단계부터', () {
      final d = SaveData.fromJson(
        SaveData.migrate({
          'version': 10,
          'nickname': '보리',
          'coins': 42,
          'numberStageUnlocked': 6,
          'numberStageCleared': [1, 2, 3, 4, 5],
          'matchStageUnlocked': 3,
          'matchStageCleared': [1, 2],
          'lastGame': 'match',
          'lastStage': 3,
        }),
      );
      expect(
        (d.coins, d.numberStageUnlocked, d.matchStageUnlocked),
        (42, 6, 3),
      );
      expect(d.numberStageCleared, {1, 2, 3, 4, 5});
      expect((d.lastGame, d.lastStage), ('match', 3));
      expect(d.plays, isEmpty);
    });

    test('새 놀이 진행은 저장하고 다시 읽으며, 이상한 값은 걸러 낸다', () {
      final d = SaveData.initial();
      for (final g in _newGames) {
        d.play(g.name)
          ..unlocked = 3
          ..cleared.addAll({1, 2});
      }
      final back = SaveData.decode(d.encode());
      for (final g in _newGames) {
        expect(back.play(g.name).unlocked, 3, reason: g.name);
        expect(back.play(g.name).cleared, {1, 2}, reason: g.name);
      }
      final json = jsonDecode(d.encode()) as Map<String, Object?>;
      for (final bad in [
        'x',
        [1],
        {'hangul': 'x', '없는 놀이': <String, Object?>{}},
        {
          'hangul': {
            'unlocked': 99,
            'cleared': [0, 1, 'a', 77],
          },
        },
      ]) {
        final got = SaveData.decode(jsonEncode({...json, 'plays': bad}));
        final p = got.play('hangul');
        expect(p.unlocked, inInclusiveRange(1, 5), reason: '$bad');
        expect(p.cleared.difference({1, 2, 3, 4, 5}), isEmpty, reason: '$bad');
        expect(got.plays.containsKey('없는 놀이'), isFalse);
      }
    });
  });

  group('영어에서는 한글 놀이를 숨긴다', () {
    test('놀이터 쪽과 또 하기', () async {
      final s = await l10nState('en');
      L10n.use(const Locale('en'));
      expect(
        PlaygroundScreen.pages.expand((p) => p),
        isNot(contains(GameKind.hangul)),
      );
      await s.rememberPlay(GameKind.hangul, 2);
      expect(s.lastGame, isNull);
      L10n.use(const Locale('ko'));
      expect(s.lastGame, GameKind.hangul);
      expect(PlaygroundScreen.pages.first, GameKind.values.take(5));
      expect(
        PlaygroundScreen.pages.expand((p) => p),
        unorderedEquals(GameKind.values),
      );
    });
  });

  group('화면', () {
    for (final g in _newGames) {
      for (var stage = 1; stage <= 5; stage++) {
        testWidgets('${g.name} $stage: 듣고, 틀리고, 맞히면 다음 문제', (t) async {
          t.view.physicalSize = const Size(844, 390);
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.reset);
          final s = await l10nState('ko');
          final audio = s.audio as RecordingAudio;
          await t.pumpWidget(
            l10nApp(s, gameScreen(g, stage, random: Random(stage)), 'ko'),
          );
          await _wait(t, 2700);
          final dynamic game = t.state(
            find.byWidgetPredicate((w) => w is PickGame),
          );
          PickQuestion question() => game.round.question as PickQuestion;
          final q = question();
          expect(audio.spoken.join(' '), contains(q.prompt));
          // 머뭇거리면: 읽어 주는 문제만 보기를 왼쪽부터 읽는다
          audio.spoken.clear();
          await _wait(t, 12000);
          expect(
            audio.spoken,
            q.readsChoices
                ? [for (var i = 0; i < q.choiceCount; i++) q.choiceLine(i)]
                : isEmpty,
          );
          // 칸은 60px 이상
          for (final e in find.byType(QuizTile).evaluate()) {
            expect(e.size!.shortestSide, greaterThanOrEqualTo(60));
          }
          final coins = s.coins;
          audio.spoken.clear();
          await t.tap(find.byType(QuizTile).at(q.answerIndex == 0 ? 1 : 0));
          await _wait(t, 600);
          expect(audio.spoken.first, q.wrongLine(q.answerIndex == 0 ? 1 : 0));
          expect(s.coins, coins, reason: '틀려도 그대로');
          // 설명하는 사이에도 바로 다시 고를 수 있다
          await t.tap(find.byType(QuizTile).at(q.answerIndex));
          await _wait(t, 15000);
          expect(s.coins, greaterThan(coins));
          expect(audio.spoken, contains(q.praise));
          expect(identical(question(), q), isFalse, reason: '다음 문제');
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 20));
        });
      }
    }

    testWidgets('다시 듣기: 첫 글자 문제는 이어서 보기를 읽는다', (t) async {
      final s = await l10nState('ko');
      await t.pumpWidget(
        l10nApp(s, gameScreen(GameKind.hangul, 5, random: Random(1)), 'ko'),
      );
      await _wait(t, 1500);
      final audio = s.audio as RecordingAudio;
      audio.spoken.clear();
      await t.tap(find.byType(ReplayButton));
      await _wait(t, 3500);
      expect(audio.spoken, hasLength(4));
      expect(find.byType(ChoiceReader), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 12));
    });

    testWidgets('놀이터: 큰 화살표로 쪽을 넘기고 화살표도 말한다', (t) async {
      final s = await l10nState('ko');
      await t.pumpWidget(l10nApp(s, const PlaygroundScreen(), 'ko'));
      await _wait(t, 800);
      final audio = s.audio as RecordingAudio;
      expect(t.getSize(find.byType(PageArrow)).shortestSide, greaterThan(60));
      audio.spoken.clear();
      await turnTo(t, _newGames.first);
      expect(audio.spoken, contains(L10n.current.playground_moreSay));
      for (final g in _newGames) {
        expect(
          find.byWidgetPredicate(
            (w) => w is Pressable && w.semanticLabel == g.title,
          ),
          findsOneWidget,
        );
      }
      await turnTo(t, GameKind.number);
      expect(audio.spoken, contains(L10n.current.playground_firstSay));
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 12));
    });
  });
}
