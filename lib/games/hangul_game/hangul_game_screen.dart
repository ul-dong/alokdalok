import 'package:flutter/material.dart';

import '../../core/palette.dart';
import '../../data/game_kinds.dart';
import '../../data/pic_kinds.dart';
import '../../data/stages.dart';
import '../../services/game_state.dart';
import '../common/pic_art.dart';
import '../common/pick_game.dart';
import '../common/quiz_widgets.dart';
import 'hangul_round.dart';

/// 한글 놀이: 소리와 그림으로 글자를 만난다 (한국어에서만).
class HangulGameScreen extends PickGame {
  const HangulGameScreen({super.key, required super.stageId, super.random});

  @override
  State<HangulGameScreen> createState() => _HangulGameScreenState();
}

class _HangulGameScreenState
    extends PickGameState<HangulGameScreen, HangulQuestion> {
  late final HangulStage stage = Stages.hangul[widget.stageId - 1];

  @override
  GameKind get kind => GameKind.hangul;
  @override
  Widget nextStageScreen() => HangulGameScreen(stageId: stage.id + 1);
  @override
  HangulQuestion makeQuestion(HangulQuestion? previous) =>
      HangulQuestion.generate(stage, rng, previous: previous);

  /// 보기는 모두 같은 색이라 글자 모양만 보고 고른다. 견본은 다른 색.
  @override
  Widget face(HangulQuestion q, int i) =>
      BigText(q.choices[i].text, color: Palette.text);

  Widget _letter(HangulLetter l) => QuizHintBox(
    label: l.text,
    say: l.say,
    child: BigText(l.text, color: GameKind.hangul.color),
  );

  Widget _picture(HangulLetter l) => QuizHintBox(
    label: l.word,
    say: l.sayWord,
    child: PicIcon(l.pic!, size: double.infinity),
  );

  @override
  Widget? sample(HangulQuestion q) => switch (q.ask) {
    HangulAsk.same => _letter(q.answer),
    HangulAsk.heard => null,
    HangulAsk.first => _picture(q.answer),
  };

  /// 들은 글자 찾기: 그림을 처음부터 보여 주고, 한 번 틀리면 글자도.
  /// 첫 글자 찾기: 한 번 틀리면 글자를 보여 준다.
  @override
  Widget? hint(HangulQuestion q) => switch (q.ask) {
    HangulAsk.same => null,
    HangulAsk.heard => Row(
      children: [
        Expanded(child: _picture(q.answer)),
        if (round.showHint) ...[
          const SizedBox(width: Gaps.sm),
          Expanded(child: _letter(q.answer)),
        ],
      ],
    ),
    HangulAsk.first => round.showHint ? _letter(q.answer) : null,
  };

  @override
  double get hintAspect =>
      round.question.ask == HangulAsk.heard && round.showHint ? 2.1 : 1;
}

/// 단계 카드 그림
class HangulStageArt extends StatelessWidget {
  const HangulStageArt(this.stage, {super.key});
  final HangulStage stage;

  static Widget _letter(HangulLetter l, Color color) => Container(
    width: 58,
    height: 58,
    margin: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(Radii.sm),
    ),
    child: BigText(l.text, color: color),
  );

  @override
  Widget build(BuildContext context) {
    final pink = GameKind.hangul.color;
    final letters = HangulLetter.values;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: switch (stage.ask) {
        HangulAsk.same => [
          _letter(letters[(stage.id - 1) * 7], pink),
          _letter(letters[(stage.id - 1) * 7], Palette.text),
        ],
        HangulAsk.heard => [
          const Icon(Icons.volume_up_rounded, size: 52, color: Palette.text),
          _letter(letters[stage.id], Palette.text),
        ],
        HangulAsk.first => [
          const PicIcon(PicKind.banana, size: 66),
          _letter(HangulLetter.ba, Palette.text),
        ],
      },
    );
  }
}
