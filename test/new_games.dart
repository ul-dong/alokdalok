// 보기 고르기 놀이(한글·셈·시계·동전) 테스트에서 함께 쓰는 도구
import 'dart:math';

import 'package:alokdalok/data/stages.dart';
import 'package:alokdalok/games/clock_game/clock_round.dart';
import 'package:alokdalok/games/common/pick_game.dart';
import 'package:alokdalok/games/hangul_game/hangul_round.dart';
import 'package:alokdalok/games/money_game/money_round.dart';
import 'package:alokdalok/games/sum_game/sum_round.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/widgets/common.dart';
import 'package:alokdalok/widgets/paged_grid.dart';
import 'package:flutter_test/flutter_test.dart';

/// 놀이터에서 [kind]가 있는 쪽이 나올 때까지 큰 화살표를 누른다
Future<void> turnTo(WidgetTester t, GameKind kind) async {
  final ride = find.byWidgetPredicate(
    (w) => w is Pressable && w.semanticLabel == kind.title,
  );
  if (ride.evaluate().isNotEmpty) return;
  await t.tap(find.byType(PageArrow));
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  expect(ride, findsOneWidget);
}

/// 단계마다 이어지는 문제 [count]개
Map<(GameKind, int), List<PickQuestion>> pickQuestions(
  Random rng, {
  int count = 5,
}) {
  List<PickQuestion> chain<Q extends PickQuestion>(Q Function(Q? previous) f) {
    final out = <Q>[];
    while (out.length < count) {
      out.add(f(out.isEmpty ? null : out.last));
    }
    return out;
  }

  return {
    for (final s in Stages.hangul)
      (GameKind.hangul, s.id): chain<HangulQuestion>(
        (p) => HangulQuestion.generate(s, rng, previous: p),
      ),
    for (final s in Stages.sum)
      (GameKind.sum, s.id): chain<SumQuestion>(
        (p) => SumQuestion.generate(s, rng, previous: p),
      ),
    for (final s in Stages.clock)
      (GameKind.clock, s.id): chain<ClockQuestion>(
        (p) => ClockQuestion.generate(s, rng, previous: p),
      ),
    for (final s in Stages.money)
      (GameKind.money, s.id): chain<MoneyQuestion>(
        (p) => MoneyQuestion.generate(s, rng, previous: p),
      ),
  };
}

/// 이 언어의 새 놀이가 실제로 하는 말
Iterable<String> pickGameLines(String code) sync* {
  final rng = Random(11);
  for (var seed = 0; seed < 12; seed++) {
    for (final MapEntry(:key, value: list) in pickQuestions(rng).entries) {
      if (!GameKind.playable(code).contains(key.$1)) continue;
      for (final q in list) {
        yield q.prompt;
        yield q.praise;
        yield* q.steps;
        for (var i = 0; i < q.choiceCount; i++) {
          yield q.choiceLine(i);
          if (i != q.answerIndex) yield q.wrongLine(i);
        }
      }
    }
  }
}
