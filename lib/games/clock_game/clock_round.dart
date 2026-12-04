import 'dart:math';

import '../../data/clock_time.dart';
import '../../data/stages.dart';
import '../../l10n/l10n.dart';
import '../../l10n/phrases.dart';
import '../common/pick_game.dart';

export '../../data/clock_time.dart';

/// 시계 문제 한 개
class ClockQuestion extends PickQuestion {
  const ClockQuestion(this.find, this.choices, this.answer);

  /// 들은 시각의 시계 찾기 (아니면 시계를 보고 몇 시인지 고르기)
  final bool find;
  final List<ClockTime> choices;
  final ClockTime answer;

  static Phrases get _p => Phrases.current;

  @override
  int get choiceCount => choices.length;
  @override
  int get answerIndex => choices.indexOf(answer);
  @override
  String get prompt => find ? _p.findTime(answer) : _p.askTime;
  @override
  String choiceLine(int i) => _p.sayTime(choices[i]);

  /// 시계 찾기에서 보기를 읽으면 문제와 같은 말이 나는 칸이 답이 되므로 읽지 않는다.
  @override
  bool get readsChoices => !find;

  @override
  String wrongLine(int i) => find
      ? '${_p.thisIsTime(choices[i])} ${L10n.current.game_tryAgainSay}'
      : '${_p.lookShortHand}${answer.half ? ' ${_p.halfHint}' : ''}';

  @override
  String get praise => '${_p.sayTime(answer)} ${L10n.current.game_praiseSay}';

  /// 두 시각이 시계판에서 떨어진 정도 (시간, 0~6)
  static double distance(ClockTime a, ClockTime b) {
    final d = ((a.hour + a.minute / 60) - (b.hour + b.minute / 60)).abs();
    return min(d, 12 - d);
  }

  static ClockQuestion generate(
    ClockStage stage,
    Random rng, {
    ClockQuestion? previous,
  }) {
    final times = [
      for (final t in ClockTime.all)
        if (t.half == stage.half) t,
    ]..shuffle(rng);
    final answer = times.firstWhere((t) => t != previous?.answer);
    final choices = [answer];
    // 마지막 단계는 같은 시의 정각도 섞어 긴 바늘까지 보게 한다
    if (stage.half && stage.find) choices.add(ClockTime(answer.hour));
    for (final t in times) {
      if (choices.length == stage.choiceCount) break;
      if (!choices.contains(t) &&
          choices.every(
            (c) => c.half != t.half || distance(c, t) >= stage.apart,
          )) {
        choices.add(t);
      }
    }
    return ClockQuestion(stage.find, choices..shuffle(rng), answer);
  }
}
