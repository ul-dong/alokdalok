import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/economy.dart';
import '../../l10n/l10n.dart';
import '../../services/audio_service.dart';
import '../../services/game_state.dart';
import '../../services/round_memo.dart';
import '../../widgets/common.dart';
import 'game_frame.dart';
import 'retry_bubble.dart';
import 'scene_game.dart';

/// 모양·크기·짝 맞추기 놀이가 함께 쓰는 한 판 흐름.
///
/// 문제 읽기 → (오답: 부드러운 안내) → 정답: 효과음·칭찬·코인 → 다음 문제,
/// [questionCount]문제(기본 5, 짝 맞추기 3)를 끝내면 별·코인 결과와 "또 하기 / 다음 단계 / 집으로".
/// 단계마다 계절 배경과 음악이 바뀐다.
mixin QuizSession<T extends StatefulWidget> on State<T> {
  /// 놀이 종류 (진행 저장 위치)
  GameKind get kind;
  int get stageId;

  /// 지금 문제를 읽어 주는 말
  String get promptLine;

  /// 새 문제를 만든다 (setState 안에서 불린다)
  void nextQuestion();

  /// 다음 단계 화면
  Widget nextStageScreen();

  /// 지금 문제 (화면 밖 진행 기억 [GameState.rounds]에 넣는다. 틀린 보기도 함께)
  Object get roundState;

  /// 기억해 둔 문제로 되돌린다 (initState 안). 이 놀이의 문제가 아니면 false.
  bool adoptRound(Object saved);

  /// 한 판의 문제 수 (발자국·골인 길·결과 별이 모두 이 수를 따른다)
  int get questionCount => Economy.questionsPerSession;

  late final Season season = seasonForStage(stageId);
  late final AudioService _quizAudio = AppScope.read(context).audio;
  int _musicId = 0;
  int _nextToken = 0;

  int done = 0;
  int sessionCoins = 0;
  int sessionStars = 0;
  int cheer = 0;
  int coinPopTrigger = 0;
  int coinPopAmount = 0;

  /// 한 번에 맞혔다: 코인에 금빛 반짝이, 장면에 큰 금별을 더한다 (보상은 그대로)
  bool coinPopSparkle = false;
  String? bubble;
  final _retryBubble = RetryBubble();
  SessionSummary? summary;
  SceneGame? scene;

  /// 정답 뒤 다음 문제로 넘어가는 동안은 누르기를 막는다
  bool busy = false;

  GameState get state => AppScope.read(context);

  /// initState에서 부른다: 계절 음악을 켜고 첫 문제를 읽는다.
  void startQuiz() {
    // 홈의 "또 하기" 자리에 띄울 마지막 놀이·단계
    state.rememberPlay(kind, stageId);
    _resume();
    _musicId = _quizAudio.playMusic(season.track);
    WidgetsBinding.instance.addPostFrameCallback((_) => ask());
  }

  /// 화면이 다시 만들어졌으면(세로로 돌렸다 오기, 집에 갔다가 이어 하기) 기억해 둔 문제·발자국에서
  /// 이어 간다. 맞히고 넘어가던 중이었으면 다음 문제부터.
  void _resume() {
    final saved = state.rounds.peek(kind, stageId);
    if (saved != null &&
        saved.done < questionCount &&
        adoptRound(saved.round)) {
      done = saved.done;
      sessionCoins = saved.coins;
      sessionStars = saved.stars;
      if (saved.solved) nextQuestion();
    }
    memo();
  }

  /// 지금 진행을 화면 밖에 남긴다
  void memo({bool solved = false}) => state.rounds.save(
    kind,
    stageId,
    RoundSnapshot(
      done: done,
      coins: sessionCoins,
      stars: sessionStars,
      round: roundState,
      solved: solved,
    ),
  );

  /// dispose에서 부른다.
  void stopQuiz() {
    _nextToken++;
    _retryBubble.cancel();
    _quizAudio.stopMusic(_musicId);
  }

  void ask() {
    if (mounted) state.audio.say(promptLine);
  }

  /// 정답: 효과음 → 칭찬 → 코인 → (말이 끝나면) 다음 문제
  ///
  /// [explain]이 있으면 칭찬 대신 부른다 (같이 세고 칭찬까지 말한다).
  Future<void> onSolved({
    required bool firstTry,
    required String praise,
    GlobalKey? at,
    Future<void> Function()? explain,
  }) async {
    busy = true;
    state.audio.play(Sfx.correct);
    HapticFeedback.lightImpact();
    final speech = explain?.call() ?? state.audio.say(praise);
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
    memo(solved: true);
    final box = at?.currentContext?.findRenderObject() as RenderBox?;
    scene?.celebrateWith(
      at: box != null && box.hasSize
          ? box.localToGlobal(box.size.center(Offset.zero))
          : null,
      sparkle: firstTry,
    );
    unawaited(_afterSpeech(speech, explain == null ? 6 : 25));
  }

  /// 오답: 혼내지 않고 "다시 찾아볼까요?" 하고 부드럽게 다시 이끈다.
  void onWrong(String line) {
    state.audio.play(Sfx.tryAgain);
    showTryAgain();
    state.audio.say(line);
  }

  /// 말풍선에 "다시 찾아볼까요?"를 띄우고, [RetryBubble.showFor] 뒤 문제 글로 돌린다.
  void showTryAgain() {
    final said = L10n.current.game_tryAgainSay;
    setState(() => bubble = said);
    _retryBubble.start(() {
      if (mounted && bubble == said) setState(() => bubble = null);
    });
  }

  /// 칭찬을 끝까지 들려준 뒤 다음 문제로 (최소 1.6초는 기뻐할 시간)
  Future<void> _afterSpeech(Future<void> speech, int seconds) async {
    final token = ++_nextToken;
    await Future.wait([
      speech.timeout(Duration(seconds: seconds), onTimeout: () {}),
      Future<void>.delayed(const Duration(milliseconds: 1600)),
    ]);
    // 멈춤 화면(멈춤 단추·세로로 돌리기)이 떠 있으면 "계속"까지 기다린다
    if (mounted) await state.untilPlaying();
    if (mounted && token == _nextToken) await _next();
  }

  Future<void> _next() async {
    if (!mounted) return;
    if (done >= questionCount) {
      state.rounds.finish(kind, stageId);
      final reward = await state.completeSession(kind, stageId);
      state.audio.play(Sfx.fanfare);
      state.audio.say(L10n.current.game_doneSay);
      if (!mounted) return;
      setState(() {
        summary = SessionSummary(
          coins: sessionCoins,
          stars: sessionStars,
          total: questionCount,
          reward: reward,
        );
        bubble = null;
      });
      scene?.celebrate();
      return;
    }
    setState(() {
      nextQuestion();
      bubble = null;
      busy = false;
    });
    memo();
    ask();
  }

  /// "또 하기"
  void replayQuiz() {
    _nextToken++;
    setState(() {
      nextQuestion();
      done = 0;
      sessionCoins = 0;
      sessionStars = 0;
      bubble = null;
      summary = null;
      busy = false;
    });
    memo();
    ask();
  }

  /// 공통 놀이 틀 (위 상태줄·가운데 문제 카드·아래 길과 말풍선·결과 화면)
  Widget quizFrame(BuildContext context, {required Widget card}) {
    final unlocked = AppScope.of(context).unlockedStage(kind);
    final hasNext = stageId < kind.stageCount && stageId < unlocked;
    return GameFrame(
      kind: kind,
      done: done,
      total: questionCount,
      cheer: cheer,
      bubble: bubble,
      result: summary,
      onReady: (g) => scene = g,
      season: season,
      onReplay: replayQuiz,
      onNext: hasNext
          ? () =>
                Navigator.of(context)
                    .pushReplacement(softRoute(nextStageScreen()))
          : null,
      card: card,
    );
  }
}
