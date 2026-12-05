import 'dart:math';

import '../../data/stages.dart';
import '../../l10n/l10n.dart';
import '../../l10n/phrases.dart';
import '../common/pick_game.dart';

/// 동전 문제 한 개
class MoneyQuestion extends PickQuestion {
  const MoneyQuestion(this.ask, this.coins, this.choices);

  final MoneyAsk ask;

  /// 정답 동전 (같은 금액 찾기의 견본, 합치기의 문제)
  final List<int> coins;

  /// 보기마다 놓는 동전. 금액은 모두 다르다.
  final List<List<int>> choices;

  static const units = [10, 50, 100, 500];

  static int total(List<int> coins) => coins.fold(0, (a, b) => a + b);

  /// 동전 [n]개를 고르는 방법 (큰 동전부터). 오백 원은 한 개까지만 써서 천 원을 넘지 않는다.
  static List<List<int>> groups(int n) {
    if (n == 0) return const [[]];
    return [
      for (final rest in groups(n - 1))
        for (final u in units)
          if (rest.isEmpty || u < 500 && u <= rest.last) [...rest, u],
    ];
  }

  static Phrases get _p => Phrases.current;

  @override
  int get choiceCount => choices.length;
  @override
  int get answerIndex => choices.indexWhere((c) => total(c) == total(coins));

  @override
  String get prompt => switch (ask) {
    MoneyAsk.find => _p.findWon(total(coins)),
    MoneyAsk.same => _p.findSameWon,
    MoneyAsk.sum => _p.askWon,
  };

  @override
  String choiceLine(int i) => _p.sayWon(total(choices[i]));

  /// 들은 동전 찾기와 같은 금액 찾기는 읽어 주면 답을 알려 주는 셈이라 읽지 않는다.
  @override
  bool get readsChoices => ask == MoneyAsk.sum;

  /// 합치기: 동전을 하나씩 더한 금액 ("백 원!" "백오십 원!")
  @override
  List<String> get steps => ask == MoneyAsk.sum
      ? [
          for (var n = 1; n <= coins.length; n++)
            _p.sayWon(total(coins.sublist(0, n))),
        ]
      : const [];

  @override
  String wrongLine(int i) => ask == MoneyAsk.sum
      ? L10n.current.number_countTogetherSay
      : '${_p.thisIsWon(total(choices[i]))} ${L10n.current.game_tryAgainSay}';

  @override
  String get praise =>
      '${_p.sayWon(total(coins))} ${L10n.current.game_praiseSay}';

  static MoneyQuestion generate(
    MoneyStage stage,
    Random rng, {
    MoneyQuestion? previous,
  }) {
    final all = groups(stage.coins)..shuffle(rng);
    final before = previous == null ? null : total(previous.coins);
    final coins = all.firstWhere((g) => total(g) != before);
    final choices = [coins];
    for (final g in all) {
      if (choices.length == stage.choiceCount) break;
      if (choices.every((c) => total(c) != total(g))) choices.add(g);
    }
    return MoneyQuestion(stage.ask, coins, choices..shuffle(rng));
  }
}
