import 'dart:math';

import '../../data/pic_kinds.dart';
import '../../data/stages.dart';
import '../../l10n/l10n.dart';
import '../../l10n/phrases.dart';
import '../common/pick_game.dart';

/// 셈 문제 한 개: 동물 [start]마리가 있다가 [change]마리가 오거나(+) 떠난다(−)
class SumQuestion extends PickQuestion {
  const SumQuestion(this.animal, this.start, this.change, this.choices);

  final PicKind animal;
  final int start;
  final int change;
  final List<int> choices;

  static const animals = [
    PicKind.duck,
    PicKind.fish,
    PicKind.butterfly,
    PicKind.squirrel,
  ];

  /// 한 번에 오거나 떠나는 가장 많은 수
  static const maxChange = 5;

  bool get plus => change > 0;
  int get answer => start + change;

  /// 그림 옆에 작게 쓰는 식 (답은 쓰지 않는다)
  String get equation => '$start ${plus ? '+' : '-'} ${change.abs()}';

  /// 장면 순서대로 말하는 세 문장
  List<String> get story {
    final p = Phrases.current;
    return [
      p.sumThere(animal, start),
      plus ? p.sumCame(change) : p.sumWent(-change),
      title,
    ];
  }

  @override
  int get choiceCount => choices.length;
  @override
  int get answerIndex => choices.indexOf(answer);
  @override
  String get prompt => story.join(' ');
  @override
  String get title =>
      plus ? Phrases.current.sumAskAll : Phrases.current.sumAskRest;
  @override
  String choiceLine(int i) => Phrases.current.count(choices[i]);
  @override
  bool get readsChoices => true;
  @override
  List<String> get steps => [
    for (var n = 1; n <= answer; n++) Phrases.current.count(n),
  ];
  @override
  String wrongLine(int i) => L10n.current.number_countTogetherSay;
  @override
  String get praise =>
      '${Phrases.current.sumAnswer(animal, answer)} '
      '${L10n.current.game_praiseSay}';

  static SumQuestion generate(
    SumStage stage,
    Random rng, {
    SumQuestion? previous,
  }) {
    final kinds = [
      for (final k in animals)
        if (k != previous?.animal) k,
    ];
    final animal = kinds[rng.nextInt(kinds.length)];
    final plus = stage.plus && (!stage.minus || rng.nextBool());
    final all = stage.min + rng.nextInt(stage.max - stage.min + 1);
    // 처음에도 나중에도 한 마리는 있다
    final change = 1 + rng.nextInt(min(maxChange, all - 1));
    final answer = plus ? all : all - change;
    final near = [
      for (var n = 1; n <= stage.max; n++)
        if (n != answer && (n - answer).abs() <= 3) n,
    ]..shuffle(rng);
    return SumQuestion(
      animal,
      plus ? all - change : all,
      plus ? change : -change,
      [answer, ...near.take(stage.choiceCount - 1)]..shuffle(rng),
    );
  }
}
