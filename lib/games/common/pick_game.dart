import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/economy.dart';
import '../../data/game_kinds.dart';
import '../../l10n/l10n.dart';
import '../../services/audio_service.dart';
import '../number_game/choice_reader.dart';
import '../number_game/number_round.dart' show AnswerOutcome;
import 'quiz_session.dart';
import 'quiz_widgets.dart';
import 'stamp.dart';

export '../number_game/number_round.dart' show AnswerOutcome;

/// 보기 중 하나를 고르는 문제 (한글·셈·시계·동전 놀이 공통).
abstract class PickQuestion {
  const PickQuestion();

  int get choiceCount;

  /// 하나뿐인 정답
  int get answerIndex;

  /// 들려주는 문제
  String get prompt;

  /// 문제 카드에 쓰는 글 (들려주는 말이 길면 짧게)
  String get title => prompt;

  /// 보기를 읽는 말 ("세 시!")
  String choiceLine(int index);

  /// 머뭇거리면 보기를 하나씩 읽어 줄지.
  /// 문제가 답의 이름을 말하거나("세 시를 찾아볼까요?") 그림만 맞춰 보면 되는 문제는 읽지 않는다:
  /// 읽어 주면 문제와 같은 소리가 나는 칸을 누르기만 하면 되기 때문이다.
  bool get readsChoices;

  /// 한 칸씩 짚으며 같이 세는 말 (없으면 세지 않는다)
  List<String> get steps => const [];

  /// 틀렸을 때 하는 말 ([steps]보다 먼저)
  String wrongLine(int picked);

  /// 맞혔을 때 하는 말 ([steps]보다 나중)
  String get praise;
}

class PickRound<Q extends PickQuestion> {
  PickRound(this.question);

  final Q question;
  final Set<int> wrongPicks = {};
  bool solved = false;

  bool get firstTry => wrongPicks.isEmpty;

  /// 한 번 틀리면 그림 힌트
  bool get showHint => wrongPicks.length >= Economy.hintAfterWrong;

  /// 두 번 틀리면 정답이 빛난다
  bool get highlightAnswer => wrongPicks.length >= Economy.hintAfterWrong + 1;

  bool isDisabled(int index) => wrongPicks.contains(index) || solved;

  AnswerOutcome answer(int index) {
    if (index < 0 || index >= question.choiceCount || isDisabled(index)) {
      return AnswerOutcome.ignored;
    }
    if (index == question.answerIndex) {
      solved = true;
      return AnswerOutcome.correct;
    }
    wrongPicks.add(index);
    return AnswerOutcome.wrong;
  }
}

abstract class PickGame extends StatefulWidget {
  const PickGame({super.key, required this.stageId, this.random});

  final int stageId;

  /// 테스트에서 문제를 고정하기 위한 난수
  final Random? random;
}

/// 보기 고르기 놀이 화면의 공통 흐름. 놀이는 문제 만들기와 그림만 정한다.
abstract class PickGameState<W extends PickGame, Q extends PickQuestion>
    extends State<W>
    with QuizSession<W> {
  late final Random rng = widget.random ?? Random();
  late PickRound<Q> round;

  /// 같이 세는 중인 칸 (1부터, 0이면 세지 않음)
  int step = 0;

  final _tileKeys = <int, GlobalKey>{};
  final _reader = GlobalKey<ChoiceReaderState>();
  final _reading = ValueNotifier<int?>(null);
  int _wobbleIndex = -1;
  int _wobbles = 0;

  /// 말하는 차례: 새 문제·누르기·화면 닫기마다 올라가 앞의 말을 멈춘다
  int _token = 0;
  bool alive(int token) => mounted && token == _token;

  Q makeQuestion(Q? previous);

  /// 보기 하나의 그림
  Widget face(Q q, int index);

  /// 보기 왼쪽에 크게 놓는 문제 그림 (없으면 보기만)
  Widget? picture(Q q) => null;

  /// 문제 그림의 너비 (보기는 10)
  int get pictureFlex => 11;

  /// 보기와 나란히 놓는 견본
  Widget? sample(Q q) => null;

  /// 다시 듣기 옆의 작은 그림 힌트
  Widget? hint(Q q) => null;
  double get hintAspect => 1;

  /// 문제를 들려준다 (장면이 있는 놀이는 말에 맞춰 장면을 바꾼다)
  Future<void> tell(Q q, int token) => state.audio.say(q.prompt);

  /// 보기를 고른 순간 (장면이 있는 놀이가 장면을 마무리한다)
  void picked() {}

  @override
  int get stageId => widget.stageId;
  @override
  String get promptLine => round.question.prompt;

  @override
  Object get roundState => round;
  @override
  bool adoptRound(Object saved) {
    if (saved is! PickRound<Q>) return false;
    round = saved;
    return true;
  }

  @override
  void nextQuestion() {
    _token++;
    round = PickRound(makeQuestion(round.question));
    _wobbleIndex = -1;
    step = 0;
  }

  @override
  void initState() {
    super.initState();
    round = PickRound(makeQuestion(null));
    startQuiz();
  }

  @override
  void dispose() {
    _token++;
    _reading.dispose();
    stopQuiz();
    super.dispose();
  }

  @override
  Future<void> ask({bool replay = false}) async {
    if (!mounted || busy) return;
    final token = ++_token;
    if (step > 0) setState(() => step = 0);
    final reader = _reader.currentState?..stop();
    final touches = reader?.touches;
    await tell(
      round.question,
      token,
    ).timeout(const Duration(seconds: 15), onTimeout: () {});
    if (!alive(token)) return;
    _arm(now: replay && touches == reader?.touches);
  }

  void _arm({bool now = false}) {
    if (round.question.readsChoices && summary == null) {
      _reader.currentState?.arm(now: now);
    }
  }

  void _onPick(int i) {
    if (busy) return;
    final q = round.question;
    final outcome = round.answer(i);
    if (outcome == AnswerOutcome.ignored) return;
    final token = ++_token;
    _reader.currentState?.stop();
    picked();
    if (outcome == AnswerOutcome.correct) {
      onSolved(
        firstTry: round.firstTry,
        praise: q.praise,
        at: _tileKeys[i],
        explain: q.steps.isEmpty
            ? null
            : () => _countAlong(token, then: q.praise),
      );
    } else {
      setState(() {
        _wobbleIndex = i;
        _wobbles++;
        bubble = L10n.current.game_tryAgainSay;
      });
      state.audio.play(Sfx.tryAgain);
      _explain(token, q.wrongLine(i));
    }
  }

  /// 틀렸을 때: 부드러운 말 → 같이 세기 → 다시 고르기. 도중에 보기를 누르면 바로 그만둔다.
  Future<void> _explain(int token, String line) async {
    await _say(line);
    if (!alive(token)) return;
    if (round.question.steps.isNotEmpty) {
      await _countAlong(token);
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (!alive(token)) return;
      setState(() => step = 0);
    }
    _arm();
  }

  /// 한 칸씩 도장을 찍으며 센다. [then]이 있으면 마지막에 이어 말한다.
  Future<void> _countAlong(int token, {String? then}) async {
    final words = round.question.steps;
    final fast = then != null;
    if (fast) await Future<void>.delayed(const Duration(milliseconds: 350));
    for (final (i, word) in words.indexed) {
      if (!alive(token)) return;
      // 멈춤 화면(멈춤 단추·세로로 돌리기)이 떠 있으면 "계속"까지 기다린다
      await state.untilPlaying();
      if (!alive(token)) return;
      setState(() => step = i + 1);
      await Future<void>.delayed(Stamped.impactDelay);
      if (!alive(token)) return;
      state.audio.play(Sfx.stamp);
      await Future.wait([
        _say(word),
        Future<void>.delayed(Duration(milliseconds: fast ? 300 : 520)),
      ]);
    }
    if (then != null && alive(token)) await _say(then);
  }

  Future<void> _say(String line) => state.audio
      .say(line)
      .timeout(const Duration(seconds: 8), onTimeout: () {});

  @override
  Widget build(BuildContext context) {
    final q = round.question;
    final picture = this.picture(q);
    final grid = QuizGrid(
      count: q.choiceCount,
      // 문제 그림과 나란하면 보기는 한 줄로
      maxRows: picture == null ? 3 : 1,
      builder: _tile,
    );
    return quizFrame(
      context,
      card: QuizCard(
        tint: kind.tint,
        prompt: q.title,
        onReplay: () => ask(replay: true),
        coinPopAmount: coinPopAmount,
        coinPopTrigger: coinPopTrigger,
        coinPopSparkle: coinPopSparkle,
        sample: sample(q),
        hint: hint(q),
        hintAspect: hintAspect,
        hintId: (q, round.showHint),
        body: ChoiceReader(
          key: _reader,
          question: round,
          values: () => [
            for (var i = 0; i < q.choiceCount; i++)
              if (!round.isDisabled(i)) i,
          ],
          say: q.choiceLine,
          reading: _reading,
          child: picture == null
              ? grid
              : Row(
                  children: [
                    Expanded(flex: pictureFlex, child: picture),
                    const SizedBox(width: 10),
                    Expanded(flex: 10, child: grid),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _tile(int i, double w, double h) {
    final q = round.question;
    return ValueListenableBuilder(
      valueListenable: _reading,
      // 읽는 보기만 잠깐 커진다
      builder: (_, reading, child) => AnimatedScale(
        scale: reading == i ? 1.1 : 1,
        duration: const Duration(milliseconds: 180),
        child: child,
      ),
      child: QuizTile(
        key: _tileKeys.putIfAbsent(i, GlobalKey.new),
        width: w,
        height: h,
        semanticLabel: q.choiceLine(i),
        faded: round.wrongPicks.contains(i),
        glow: round.highlightAnswer && i == q.answerIndex && !round.solved,
        wobble: _wobbleIndex == i ? _wobbles : 0,
        enabled: !round.isDisabled(i),
        onTap: () => _onPick(i),
        child: face(q, i),
      ),
    );
  }
}

/// 보기 칸에 크게 쓰는 글자·숫자. [like]에 한 문제의 보기를 모두 주면 가장 긴 글에 맞춰
/// 모두 같은 크기로 쓴다 (하나만 커 보이면 정답 힌트가 된다).
class BigText extends StatelessWidget {
  const BigText(
    this.text, {
    super.key,
    required this.color,
    this.like = const [],
    this.widthFactor = .82,
    this.heightFactor = .92,
  });

  final String text;
  final Color color;
  final Iterable<String> like;
  final double widthFactor;
  final double heightFactor;

  @override
  Widget build(BuildContext context) {
    // FittedBox가 칸에 맞추므로 기기 글자 크기는 따르지 않는다
    const scaler = TextScaler.noScaling;
    final style = TextStyle(fontSize: 60, height: 1, color: color);
    var width = 0.0;
    for (final t in like) {
      final tp = TextPainter(
        text: TextSpan(
          text: t,
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      width = max(width, tp.width);
      tp.dispose();
    }
    return Center(
      child: FractionallySizedBox(
        widthFactor: widthFactor,
        heightFactor: heightFactor,
        child: FittedBox(
          // Jua는 글자가 줄 위쪽에 붙어 있어 위를 비워야 가운데로 보인다
          child: Container(
            constraints: BoxConstraints(minWidth: width),
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              text,
              maxLines: 1,
              textAlign: TextAlign.center,
              textScaler: scaler,
              style: style,
            ),
          ),
        ),
      ),
    );
  }
}
