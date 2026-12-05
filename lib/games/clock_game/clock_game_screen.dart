import 'package:flutter/material.dart';

import '../../core/palette.dart';
import '../../data/stages.dart';
import '../../l10n/phrases.dart';
import '../../services/game_state.dart';
import '../common/pick_game.dart';
import 'clock_art.dart';
import 'clock_round.dart';

/// 시계 놀이: 시계를 보고 몇 시인지 고르거나, 들은 시각의 시계를 찾는다.
class ClockGameScreen extends PickGame {
  const ClockGameScreen({super.key, required super.stageId, super.random});

  @override
  State<ClockGameScreen> createState() => _ClockGameScreenState();
}

class _ClockGameScreenState
    extends PickGameState<ClockGameScreen, ClockQuestion> {
  late final ClockStage stage = Stages.clock[widget.stageId - 1];

  @override
  GameKind get kind => GameKind.clock;
  @override
  Widget nextStageScreen() => ClockGameScreen(stageId: stage.id + 1);
  @override
  ClockQuestion makeQuestion(ClockQuestion? previous) =>
      ClockQuestion.generate(stage, rng, previous: previous);

  @override
  Widget face(ClockQuestion q, int i) => q.find
      // 찾기에서 틀리면 보기마다 시침이 가리키는 숫자를 보여 준다
      ? ClockFace(q.choices[i], showHour: round.showHint)
      : BigText(
          Phrases.current.timeLabel(q.choices[i]),
          color: Palette.text,
          like: q.choices.map(Phrases.current.timeLabel),
        );

  @override
  int get pictureFlex => 5;

  @override
  Widget? picture(ClockQuestion q) =>
      q.find ? null : ClockFace(q.answer, showHour: round.showHint);
}

/// 단계 카드 그림
class ClockStageArt extends StatelessWidget {
  const ClockStageArt(this.stage, {super.key});
  final ClockStage stage;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      ClockFace(ClockTime(stage.id * 2 + 1, half: stage.half), size: 92),
      if (stage.find)
        const Icon(Icons.volume_up_rounded, size: 34, color: Palette.text),
    ],
  );
}
