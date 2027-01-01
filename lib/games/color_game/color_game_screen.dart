import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/stages.dart';
import '../../l10n/l10n.dart';
import '../../l10n/phrases.dart';
import '../../services/audio_service.dart';
import '../../services/game_state.dart';
import '../../services/round_memo.dart';
import '../../widgets/common.dart';
import '../common/game_frame.dart';
import '../common/object_art.dart';
import '../common/quiz_widgets.dart';
import '../common/retry_bubble.dart';
import '../common/scene_game.dart';
import 'color_round.dart';

/// 색깔 놀이: 말한 색의 사물을 찾아 누르기.
class ColorGameScreen extends StatefulWidget {
  const ColorGameScreen({super.key, required this.stageId, this.random});

  final int stageId;
  final Random? random;

  @override
  State<ColorGameScreen> createState() => _ColorGameScreenState();
}

class _ColorGameScreenState extends State<ColorGameScreen> {
  late final ColorStage stage = Stages.color[widget.stageId - 1];
  late final Season season = seasonForStage(widget.stageId);

  /// 한 판의 문제 수 (1~3단계 3, 4단계부터 5)
  late final int total = GameKind.color.questionsAt(widget.stageId);
  int _musicId = 0;
  late final AudioService _audio = AppScope.read(context).audio;
  late final Random rng = widget.random ?? Random();
  final _tileKeys = <int, GlobalKey>{};

  late ColorRound round;
  int done = 0;
  int sessionCoins = 0;
  int sessionStars = 0;
  int cheer = 0;
  int coinPopTrigger = 0;
  int coinPopAmount = 0;

  /// 한 번에 맞혔다: 코인에 금빛 반짝이, 장면에 큰 금별을 더한다 (보상은 그대로)
  bool coinPopSparkle = false;
  int wobbleIndex = -1;
  int wobbleTrigger = 0;
  String? bubble;
  final _retryBubble = RetryBubble();
  SessionSummary? summary;
  SceneGame? scene;
  bool busy = false;
  Timer? _nextTimer;

  GameState get state => AppScope.read(context);

  ColorRound _newRound([ColorQuestion? prev]) => ColorRound(
    ColorQuestion.generate(stage, rng, previous: prev),
    swatchFromStart: stage.swatchFromStart,
  );

  @override
  void initState() {
    super.initState();
    // 홈의 "또 하기" 자리에 띄울 마지막 놀이·단계
    AppScope.read(context).rememberPlay(GameKind.color, widget.stageId);
    _musicId = _audio.playMusic(season.track);
    round = _newRound();
    _resume();
    WidgetsBinding.instance.addPostFrameCallback((_) => _ask());
  }

  /// 화면이 다시 만들어졌으면(세로로 돌렸다 오기, 집에 갔다가 이어 하기) 화면 밖에 기억해 둔
  /// 문제·발자국에서 이어 간다 ([GameState.rounds]). 맞히고 넘어가던 중이었으면 다음 문제부터.
  void _resume() {
    final saved = state.rounds.peek(GameKind.color, widget.stageId);
    if (saved != null && saved.done < total && saved.round is ColorRound) {
      round = saved.round as ColorRound;
      done = saved.done;
      sessionCoins = saved.coins;
      sessionStars = saved.stars;
      if (saved.solved) round = _newRound(round.question);
    }
    _memo();
  }

  /// 지금 진행을 화면 밖에 남긴다
  void _memo({bool solved = false}) => state.rounds.save(
    GameKind.color,
    widget.stageId,
    RoundSnapshot(
      done: done,
      coins: sessionCoins,
      stars: sessionStars,
      round: round,
      solved: solved,
    ),
  );

  @override
  void dispose() {
    _nextToken++;
    _audio.stopMusic(_musicId);
    _nextTimer?.cancel();
    _retryBubble.cancel();
    super.dispose();
  }

  void _ask() {
    if (mounted) state.audio.say(round.question.prompt);
  }

  Future<void> _onPick(int index) async {
    if (busy) return;
    final outcome = round.answer(index);
    if (outcome == AnswerOutcome.ignored) return;
    final picked = round.question.choices[index];
    final target = round.question.target;

    if (outcome == AnswerOutcome.correct) {
      busy = true;
      final firstTry = round.firstTry;
      final amount = await state.rewardCorrect(firstTry: firstTry);
      if (!mounted) return;
      setState(() {
        done++;
        sessionCoins += amount;
        if (firstTry) sessionStars++;
        cheer++;
        coinPopAmount = amount;
        coinPopTrigger++;
        coinPopSparkle = firstTry;
        bubble = L10n.current.game_praiseSay;
      });
      _memo(solved: true);
      final box =
          _tileKeys[index]?.currentContext?.findRenderObject() as RenderBox?;
      scene?.celebrateWith(
        at: box != null && box.hasSize
            ? box.localToGlobal(box.size.center(Offset.zero))
            : null,
        sparkle: firstTry,
      );
      state.audio.play(Sfx.correct);
      HapticFeedback.lightImpact(); // 맞혔을 때 살짝 '톡' (휴대폰·태블릿)
      _afterSpeech(state.audio.say(Phrases.current.colorPraise(target.color)));
    } else {
      state.audio.play(Sfx.tryAgain);
      setState(() {
        wobbleIndex = index;
        wobbleTrigger++;
        bubble = L10n.current.game_oneMore;
      });
      _retryBubble.start(() {
        if (mounted && bubble == L10n.current.game_oneMore) {
          setState(() => bubble = null);
        }
      });
      // 누른 색의 이름을 알려 주며 다시 찾아보게 한다 (틀렸다고 강조하지 않음)
      state.audio.say(Phrases.current.colorWrong(picked.color, target.color));
    }
  }

  /// 칭찬하는 말을 끝까지 들려준 뒤 다음 문제로 (말이 짧아도 최소 1.6초는 기뻐할 시간)
  Future<void> _afterSpeech(Future<void> speech) async {
    final token = ++_nextToken;
    await Future.wait([
      speech.timeout(const Duration(seconds: 6), onTimeout: () {}),
      Future<void>.delayed(const Duration(milliseconds: 1600)),
    ]);
    // 멈춤 화면(멈춤 단추·세로로 돌리기)이 떠 있으면 "계속"까지 기다린다
    if (mounted) await state.untilPlaying();
    if (mounted && token == _nextToken) await _next();
  }

  int _nextToken = 0;

  Future<void> _next() async {
    if (!mounted) return;
    if (done >= total) {
      state.rounds.finish(GameKind.color, stage.id);
      final reward = await state.completeSession(GameKind.color, stage.id);
      state.audio.play(Sfx.fanfare);
      state.audio.say(L10n.current.game_doneSay);
      if (!mounted) return;
      setState(() {
        summary = SessionSummary(
          coins: sessionCoins,
          stars: sessionStars,
          reward: reward,
          total: total,
        );
        bubble = null;
      });
      scene?.celebrate();
      return;
    }
    setState(() {
      round = _newRound(round.question);
      bubble = null;
      wobbleIndex = -1;
      busy = false;
    });
    _memo();
    _ask();
  }

  void _replay() {
    setState(() {
      round = _newRound(round.question);
      done = 0;
      sessionCoins = 0;
      sessionStars = 0;
      bubble = null;
      summary = null;
      wobbleIndex = -1;
      busy = false;
    });
    _memo();
    _ask();
  }

  @override
  Widget build(BuildContext context) {
    final unlocked = AppScope.of(context).unlockedStage(GameKind.color);
    final hasNext = stage.id < Stages.color.length && stage.id < unlocked;
    final q = round.question;
    return GameFrame(
      kind: GameKind.color,
      done: done,
      total: total,
      cheer: cheer,
      bubble: bubble,
      result: summary,
      onReady: (g) => scene = g,
      season: season,
      onReplay: _replay,
      onNext: hasNext
          ? () => Navigator.of(
              context,
            ).pushReplacement(softRoute(ColorGameScreen(stageId: stage.id + 1)))
          : null,
      // 색을 찾는 놀이: 카드와 보기 바탕은 정답 색과 헷갈리지 않게 중립색
      card: QuizCard(
        prompt: q.prompt,
        onReplay: _ask,
        coinPopAmount: coinPopAmount,
        coinPopTrigger: coinPopTrigger,
        coinPopSparkle: coinPopSparkle,
        hintId: q.target.color.id,
        hint: round.showSwatch
            ? SayName(
                name: '${q.target.color.name}!',
                child: _Swatch(color: q.target.color.color),
              )
            : null,
        body: QuizGrid(
          count: q.choices.length,
          builder: (i, w, h) {
            final c = q.choices[i];
            return QuizTile(
              key: _tileKeys.putIfAbsent(i, GlobalKey.new),
              width: w,
              height: h,
              semanticLabel: Phrases.current.objectLabel(c.kind, c.color),
              faded: round.wrongPicks.contains(i),
              glow:
                  round.highlightAnswer && i == q.answerIndex && !round.solved,
              wobble: wobbleIndex == i ? wobbleTrigger : 0,
              enabled: !round.isDisabled(i),
              onTap: () => _onPick(i),
              child: ObjectIcon(
                c.kind,
                color: c.color.color,
                size: double.infinity,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 찾을 색을 크게 보여 주는 물감 방울
class _Swatch extends StatelessWidget {
  const _Swatch({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(3),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 4),
      ),
      child: const Align(
        alignment: Alignment(-.45, -.45),
        child: FractionallySizedBox(
          widthFactor: .28,
          heightFactor: .2,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Color(0xB3FFFFFF),
              borderRadius: BorderRadius.all(Radius.circular(20)),
            ),
          ),
        ),
      ),
    ),
  );
}
