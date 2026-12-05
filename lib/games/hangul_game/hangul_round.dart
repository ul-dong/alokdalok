import 'dart:math';

import '../../data/stages.dart';
import '../../l10n/ko/hangul_letters.dart';
import '../common/pick_game.dart';

export '../../l10n/ko/hangul_letters.dart';

/// 한글 문제 한 개
class HangulQuestion extends PickQuestion {
  const HangulQuestion(this.ask, this.choices, this.answer);

  final HangulAsk ask;
  final List<HangulLetter> choices;
  final HangulLetter answer;

  @override
  int get choiceCount => choices.length;
  @override
  int get answerIndex => choices.indexOf(answer);

  @override
  String get prompt => switch (ask) {
    HangulAsk.same => HangulLetter.findSame,
    HangulAsk.heard => answer.findHeard,
    HangulAsk.first => answer.askFirst,
  };

  @override
  String get title => switch (ask) {
    HangulAsk.same => prompt,
    HangulAsk.heard => HangulLetter.titleHeard,
    HangulAsk.first => HangulLetter.titleFirst,
  };

  @override
  String choiceLine(int i) => choices[i].say;

  /// 첫 글자 찾기만 읽어 준다: 문제는 "가방"만 말하므로 소리를 견주어 보아야 한다.
  @override
  bool get readsChoices => ask == HangulAsk.first;

  @override
  String wrongLine(int i) => ask == HangulAsk.same
      ? '${choices[i].asIn} ${HangulLetter.findSameAgain}'
      : '${choices[i].asIn} ${HangulLetter.findAgain}';

  @override
  String get praise => '${answer.asIn} ${HangulLetter.praise}';

  static HangulQuestion generate(
    HangulStage stage,
    Random rng, {
    HangulQuestion? previous,
  }) {
    final letters = [
      for (final l in HangulLetter.values.take(stage.letters))
        if (switch (stage.ask) {
          HangulAsk.same => true,
          HangulAsk.heard => l.word != null,
          HangulAsk.first => l.clearAlone,
        })
          l,
    ]..shuffle(rng);
    // 바로 앞 문제와 같은 글자를 정답으로 내지 않는다
    if (letters.first == previous?.answer) letters.add(letters.removeAt(0));
    final choices = letters.take(stage.choiceCount).toList();
    final answer = choices.first;
    return HangulQuestion(stage.ask, choices..shuffle(rng), answer);
  }
}
