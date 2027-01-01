import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/palette.dart';
import '../../data/stages.dart';
import '../../services/game_state.dart';
import '../common/number_colors.dart';
import '../common/pic_art.dart';
import '../common/pick_game.dart';
import '../common/quiz_widgets.dart';
import '../common/stamp.dart';
import 'sum_round.dart';

/// 셈 놀이: 동물이 더 오거나 떠나는 장면을 보고 몇 마리인지 고른다.
class SumGameScreen extends PickGame {
  const SumGameScreen({super.key, required super.stageId, super.random});

  @override
  State<SumGameScreen> createState() => _SumGameScreenState();
}

class _SumGameScreenState extends PickGameState<SumGameScreen, SumQuestion> {
  late final SumStage stage = Stages.sum[widget.stageId - 1];

  /// 동물이 오거나 떠난 뒤인지 (말에 맞춰 바뀐다)
  bool _moved = false;

  @override
  GameKind get kind => GameKind.sum;
  @override
  Widget nextStageScreen() => SumGameScreen(stageId: stage.id + 1);
  @override
  SumQuestion makeQuestion(SumQuestion? previous) {
    _moved = false;
    return SumQuestion.generate(stage, rng, previous: previous);
  }

  @override
  Future<void> tell(SumQuestion q, int token) async {
    if (_moved) setState(() => _moved = false);
    for (final (i, line) in q.story.indexed) {
      if (i == 1) setState(() => _moved = true);
      // 소리를 꺼도 장면은 차례로 보이게
      await Future.wait([
        state.audio.say(line),
        if (i < 2) Future<void>.delayed(const Duration(milliseconds: 900)),
      ]);
      if (!alive(token)) return;
    }
  }

  /// 장면 도중에 보기를 누르면 장면을 끝까지 보여 준다
  @override
  void picked() => _moved = true;

  @override
  Widget face(SumQuestion q, int i) => BigText(
    '${q.choices[i]}',
    color: NumberColors.of(q.choices[i]),
    like: q.choices.map((n) => '$n'),
  );

  @override
  Widget picture(SumQuestion q) => SumScene(
    // 문제마다 새 장면: 앞 문제의 동물 위젯을 다시 쓰면 새 문제가 시작될 때
    // 동물이 미끄러져 나가거나(더하기) 들어왔다(빼기)
    key: ObjectKey(q),
    question: q,
    moved: _moved,
    step: step,
  );

  /// 식은 장면이 끝난 뒤 문제 옆에 작게
  @override
  Widget? hint(SumQuestion q) => _moved
      ? QuizHintBox(child: BigText(q.equation, color: Palette.text))
      : null;
  @override
  double get hintAspect => 1.7;
}

/// 동물 장면: 먼저 있던 동물 자리에 이어 오는 동물이 들어오고, 떠난 자리는 그림자만 남는다.
class SumScene extends StatelessWidget {
  const SumScene({
    super.key,
    required this.question,
    required this.moved,
    this.step = 0,
  });

  final SumQuestion question;
  final bool moved;
  final int step;

  static const _time = Duration(milliseconds: 650);

  @override
  Widget build(BuildContext context) {
    final q = question;
    final total = max(q.start, q.answer);
    return Container(
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: const Color(0xFFE4F5D8),
        borderRadius: BorderRadius.circular(Radii.lg),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          // 그림이 가장 커지는 줄 수
          var cols = total, cell = 0.0;
          for (var rows = 1; rows <= 2; rows++) {
            final n = (total / rows).ceil();
            final s = min(c.maxWidth / n, c.maxHeight / rows);
            if (s > cell) (cols, cell) = (n, s);
          }
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var from = 0; from < total; from += cols)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = from; i < min(total, from + cols); i++)
                        SizedBox.square(
                          dimension: cell,
                          child: Padding(
                            padding: EdgeInsets.all(cell * .04),
                            child: _animal(i, cell * .92, c.maxWidth / cell),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// [away]: 화면 밖까지의 거리 (칸 수)
  Widget _animal(int i, double size, double away) {
    final q = question;
    final pic = PicIcon(q.animal, size: size);
    if (i < min(q.start, q.answer)) {
      return Stamped(
        number: step > i ? i + 1 : null,
        badgeSize: size * .46,
        corner: true,
        child: pic,
      );
    }
    final here = q.plus == moved;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (!q.plus) Opacity(opacity: .16, child: pic),
        AnimatedSlide(
          offset: Offset(here ? 0 : away, 0),
          duration: _time,
          curve: Curves.easeInOut,
          child: Stamped(
            number: here && step > i ? i + 1 : null,
            badgeSize: size * .46,
            corner: true,
            child: pic,
          ),
        ),
      ],
    );
  }
}

/// 단계 카드 그림: 동물과 그 단계에 나올 만한 식
class SumStageArt extends StatelessWidget {
  const SumStageArt(this.stage, {super.key});
  final SumStage stage;

  static const _samples = ['1+1', '2+3', '5-2', '6+3', '9-4'];

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      PicIcon(
        SumQuestion.animals[(stage.id - 1) % SumQuestion.animals.length],
        size: 66,
      ),
      Text(
        _samples[stage.id - 1],
        style: const TextStyle(fontSize: 40, height: 1.1, color: Palette.text),
      ),
    ],
  );
}
