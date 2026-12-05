import '../data/clock_time.dart';
import '../games/money_game/money_round.dart';
import '../games/sum_game/sum_round.dart';
import 'phrases.dart';

/// 셈·시계·동전 놀이에서 나올 수 있는 말 전부 (두 언어가 같이 쓴다).
/// 문장 하나가 녹음 하나이고, 놀이는 이 문장들을 이어서 말한다.
Iterable<String> playLines(Phrases p) sync* {
  yield p.sumAskAll;
  yield p.sumAskRest;
  for (final k in SumQuestion.animals) {
    for (var n = 1; n <= 10; n++) {
      yield p.sumThere(k, n);
      yield p.sumAnswer(k, n);
    }
  }
  for (var n = 1; n <= SumQuestion.maxChange; n++) {
    yield p.sumCame(n);
    yield p.sumWent(n);
  }
  yield p.askTime;
  yield p.lookShortHand;
  yield p.halfHint;
  for (final t in ClockTime.all) {
    yield p.sayTime(t);
    yield p.findTime(t);
    yield p.thisIsTime(t);
  }
  yield p.findSameWon;
  yield p.askWon;
  for (final won in MoneyQuestion.units) {
    yield p.findWon(won);
  }
  final totals = {
    for (var n = 1; n <= 3; n++)
      for (final coins in MoneyQuestion.groups(n)) MoneyQuestion.total(coins),
  };
  for (final won in totals) {
    yield p.sayWon(won);
    yield p.thisIsWon(won);
  }
}
