import 'package:flutter/material.dart';

import '../../core/palette.dart';
import '../../data/stages.dart';
import '../../l10n/phrases.dart';
import '../../services/game_state.dart';
import '../common/pick_game.dart';
import '../common/quiz_widgets.dart';
import 'money_art.dart';
import 'money_round.dart';

/// 동전 놀이: 동전을 구별하고 합쳐 본다. 사고파는 장면이 없고 앱 안의 코인과도 상관없다.
class MoneyGameScreen extends PickGame {
  const MoneyGameScreen({super.key, required super.stageId, super.random});

  @override
  State<MoneyGameScreen> createState() => _MoneyGameScreenState();
}

class _MoneyGameScreenState
    extends PickGameState<MoneyGameScreen, MoneyQuestion> {
  late final MoneyStage stage = Stages.money[widget.stageId - 1];

  @override
  GameKind get kind => GameKind.money;
  @override
  Widget nextStageScreen() => MoneyGameScreen(stageId: stage.id + 1);
  @override
  MoneyQuestion makeQuestion(MoneyQuestion? previous) =>
      MoneyQuestion.generate(stage, rng, previous: previous);

  @override
  Widget face(MoneyQuestion q, int i) => q.ask == MoneyAsk.sum
      ? BigText(
          '${MoneyQuestion.total(q.choices[i])}',
          color: Palette.text,
          like: q.choices.map((c) => '${MoneyQuestion.total(c)}'),
        )
      : MoneyRow(q.choices[i]);

  @override
  int get pictureFlex => 8;

  /// 견본은 동전 순서를 바꿔 놓아 그림이 아니라 동전을 보게 한다
  @override
  Widget? sample(MoneyQuestion q) => q.ask == MoneyAsk.same
      ? QuizHintBox(child: MoneyRow(q.coins.reversed.toList()))
      : null;

  @override
  Widget? picture(MoneyQuestion q) =>
      q.ask == MoneyAsk.sum ? MoneyRow(q.coins, step: step) : null;

  /// 합치기: 짚은 동전까지의 금액. 동전 찾기: 한 번 틀리면 그 동전의 숫자.
  @override
  Widget? hint(MoneyQuestion q) {
    final won = switch (q.ask) {
      MoneyAsk.sum => MoneyQuestion.total(q.coins.sublist(0, step)),
      MoneyAsk.find when round.showHint => MoneyQuestion.total(q.coins),
      _ => 0,
    };
    if (won == 0) return null;
    return QuizHintBox(
      child: BigText(Phrases.current.wonLabel(won), color: Palette.text),
    );
  }

  @override
  double get hintAspect => 1.7;
}

/// 단계 카드 그림
class MoneyStageArt extends StatelessWidget {
  const MoneyStageArt(this.stage, {super.key});
  final MoneyStage stage;

  static const _samples = [
    [100],
    [10, 500],
    [100, 100],
    [100, 50],
    [100, 50, 10],
  ];

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: 130, height: 84, child: MoneyRow(_samples[stage.id - 1]));
}
