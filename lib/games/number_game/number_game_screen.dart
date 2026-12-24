import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/economy.dart';
import '../../core/palette.dart';
import '../../data/game_kinds.dart';
import '../../data/game_objects.dart';
import '../../data/stages.dart';
import '../../l10n/l10n.dart';
import '../../l10n/phrases.dart';
import '../../services/audio_service.dart';
import '../../services/game_state.dart';
import '../../services/round_memo.dart';
import '../../widgets/common.dart';
import '../common/game_frame.dart';
import '../common/number_colors.dart';
import '../common/pick_game.dart' show BigText;
import '../common/object_art.dart';
import '../common/quiz_widgets.dart';
import '../common/retry_bubble.dart';
import '../common/scene_game.dart';
import '../common/stamp.dart';
import 'choice_reader.dart';
import 'number_round.dart';

/// 숫자 놀이: 화면의 사물 개수를 세어 맞히기.
class NumberGameScreen extends StatefulWidget {
  const NumberGameScreen({super.key, required this.stageId, this.random});

  final int stageId;

  /// 테스트에서 문제를 고정하기 위한 난수
  final Random? random;

  /// 같이 세는 숫자판 제목 (틀렸을 때 말로도 읽어 준다)
  static String get boardTitle => L10n.current.number_countTogetherSay;

  /// 정답 때 마지막 숫자에 이어 말하는 칭찬 ("셋, 정말 잘했어요!")
  static String get praise => L10n.current.game_praiseSay;

  /// 보기 버튼 묶음의 투명도 (숫자판이 뜨기 전에 사라진다)
  static const choicesKey = ValueKey('numberChoices');

  @override
  State<NumberGameScreen> createState() => _NumberGameScreenState();
}

class _NumberGameScreenState extends State<NumberGameScreen> {
  late final NumberStage stage = Stages.number[widget.stageId - 1];
  late final Season season = seasonForStage(widget.stageId);
  int _musicId = 0;
  late final AudioService _audio = AppScope.read(context).audio;
  late final Random rng = widget.random ?? Random();
  final _choiceKeys = <int, GlobalKey>{};

  late NumberRound round;
  int done = 0;
  int sessionCoins = 0;
  int sessionStars = 0;
  int cheer = 0;
  int coinPopTrigger = 0;
  int coinPopAmount = 0;

  /// 한 번에 맞혔다: 코인에 금빛 반짝이, 장면에 큰 금별을 더한다 (보상은 그대로)
  bool coinPopSparkle = false;
  int hintShown = 0;
  String? bubble;
  final _retryBubble = RetryBubble();

  SessionSummary? summary;
  SceneGame? scene;
  bool busy = false;

  /// 같이 세는 중 (물건을 눌러도 이름을 말하지 않는다: 세는 소리를 끊지 않게)
  bool counting = false;

  /// 보기 자리를 덮는 큰 숫자판을 보여 줄지
  bool boardUp = false;

  /// 보기 버튼을 걷었다 (숫자판이 뜨기 전에 먼저 사라지고, 판이 내려가면 다시 나타난다).
  /// 반투명한 판이 사라지는 중인 버튼 위에 겹쳐 보이지 않게, 버튼이 다 사라진 뒤에 판을 띄운다.
  bool choicesOut = false;

  /// 숫자판에 쓰인 숫자 (0이면 아직 세기 전: 제목만)
  int boardNumber = 0;

  /// 숫자판 아래 말 (정답 때 "셋! 정말 잘했어요!")
  String? boardPraise;

  GameState get state => AppScope.read(context);

  @override
  void initState() {
    super.initState();
    // 홈의 "또 하기" 자리에 띄울 마지막 놀이·단계
    AppScope.read(context).rememberPlay(GameKind.number, widget.stageId);
    _musicId = _audio.playMusic(season.track);
    round = NumberRound(NumberQuestion.generate(stage, rng));
    _resume();
    WidgetsBinding.instance.addPostFrameCallback((_) => _ask());
  }

  /// 화면이 다시 만들어졌으면(세로로 돌렸다 오기, 집에 갔다가 이어 하기) 화면 밖에 기억해 둔
  /// 문제·발자국에서 이어 간다 ([GameState.rounds]). 맞히고 넘어가던 중이었으면 다음 문제부터.
  void _resume() {
    final saved = state.rounds.peek(GameKind.number, widget.stageId);
    if (saved != null &&
        saved.done < Economy.questionsPerSession &&
        saved.round is NumberRound) {
      round = saved.round as NumberRound;
      done = saved.done;
      sessionCoins = saved.coins;
      sessionStars = saved.stars;
      if (saved.solved) {
        round = NumberRound(
          NumberQuestion.generate(stage, rng, previous: round.question),
        );
      }
    }
    _memo();
  }

  /// 지금 진행을 화면 밖에 남긴다
  void _memo({bool solved = false}) => state.rounds.save(
    GameKind.number,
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
    _countToken++;
    _retryBubble.cancel();
    _reading.dispose();
    _audio.stopMusic(_musicId);
    super.dispose();
  }

  /// 보기 읽어 주기 (숫자를 못 읽는 아이)
  final _reader = GlobalKey<ChoiceReaderState>();
  final _reading = ValueNotifier<int?>(null);
  int _askToken = 0;

  /// 문제를 말하고, 이어서 보기 읽기를 준비한다. [replay]는 "다시 듣기".
  Future<void> _ask({bool replay = false}) async {
    if (!mounted) return;
    final token = ++_askToken;
    final reader = _reader.currentState?..stop();
    final touches = reader?.touches;
    final asked = round;
    await state.audio
        .say(asked.question.prompt)
        .timeout(const Duration(seconds: 8), onTimeout: () {});
    if (!mounted || token != _askToken || !identical(asked, round)) return;
    if (busy || counting || summary != null) return;
    _reader.currentState?.arm(now: replay && touches == reader?.touches);
  }

  /// 세는 한 박자의 가장 짧은 길이 (말이 짧거나 소리가 꺼져 있어도 이만큼은 기다린다)
  static const slowBeat = Duration(milliseconds: 520);
  static const fastBeat = Duration(milliseconds: 300);

  /// 틀렸을 때: 다 센 뒤 판을 내리기까지 기다리는 시간
  static const boardHold = Duration(milliseconds: 900);

  /// 보기 버튼이 사라지는 시간. 숫자판은 이만큼 기다린 뒤에 뜬다 (겹쳐 보이지 않게).
  static const choicesFade = Duration(milliseconds: 220);

  /// 세기를 시작하거나 화면이 사라질 때마다 올라간다 (지난 세기를 멈춘다)
  int _countToken = 0;
  bool _alive(int token) => mounted && token == _countToken;

  Future<void> _onPick(int choice) async {
    if (busy || counting) return;
    final outcome = round.answer(choice);
    if (outcome == AnswerOutcome.ignored) return;
    _askToken++;
    _reader.currentState?.stop();

    if (outcome == AnswerOutcome.correct) {
      busy = true;
      final token = ++_countToken;
      final firstTry = round.firstTry;
      final amount = await state.rewardCorrect(firstTry: firstTry);
      if (!_alive(token)) return;
      setState(() {
        done++;
        sessionCoins += amount;
        if (firstTry) sessionStars++;
        cheer++;
        coinPopAmount = amount;
        coinPopTrigger++;
        coinPopSparkle = firstTry;
        bubble = NumberGameScreen.praise;
        choicesOut = true;
      });
      _memo(solved: true);
      _celebrateAt(choice, sparkle: firstTry);
      state.audio.play(Sfx.correct);
      HapticFeedback.lightImpact(); // 맞혔을 때 살짝 '톡' (휴대폰·태블릿)
      // 버튼이 다 사라진 뒤(choicesFade < 350ms) 판을 띄워
      // 빠르게 같이 세고, 마지막 숫자에 칭찬을 이어 말한다: "셋! 정말 잘했어요!"
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (!_alive(token)) return;
      final ok = await _countAlong(token, fast: true);
      if (!ok) return;
      await Future<void>.delayed(const Duration(milliseconds: 700));
      if (!_alive(token)) return;
      await state.untilPlaying();
      if (_alive(token)) await _next();
    } else {
      state.audio.play(Sfx.tryAgain);
      final token = ++_countToken;
      setState(() {
        bubble = NumberGameScreen.boardTitle;
        counting = true; // 버튼이 사라지는 동안에도 다시 고르지 못하게
        choicesOut = true;
      });
      // 1) 버튼이 다 사라지면 판을 띄우고 "같이 세어 볼까요?"
      await Future<void>.delayed(choicesFade);
      if (!_alive(token)) return;
      _raiseBoard();
      await Future.wait([
        state.audio
            .say(NumberGameScreen.boardTitle)
            .timeout(const Duration(seconds: 4), onTimeout: () {}),
        Future<void>.delayed(const Duration(milliseconds: 1100)),
      ]);
      if (!_alive(token)) return;
      // 2) 하나, 둘, 셋 …
      final ok = await _countAlong(token, fast: false);
      if (!ok) return;
      // 3) 잠깐 보여 준 뒤 판을 내리고 다시 고르게 한다
      await Future<void>.delayed(boardHold);
      if (!_alive(token)) return;
      await state.untilPlaying();
      if (!_alive(token)) return;
      setState(() {
        boardUp = false;
        counting = false;
        choicesOut = false;
        // 말풍선에 "같이 세어 볼까요?"가 남지 않게: 이제 다시 고를 차례
        bubble = L10n.current.game_tryAgainSay;
      });
      _retryBubble.start(() {
        if (mounted && bubble == L10n.current.game_tryAgainSay) {
          setState(() => bubble = null);
        }
      });
      _reader.currentState?.arm();
    }
  }

  void _raiseBoard() => setState(() {
    boardUp = true;
    choicesOut = true;
    boardNumber = 0;
    boardPraise = null;
    hintShown = 0;
    counting = true;
  });

  /// 같이 세기: 물건마다 숫자 도장이 떨어지기 시작하는 그 순간 숫자판의 숫자도 함께 바뀌고
  /// (판의 숫자도 도장처럼 크게 나타났다 [Stamped.impactDelay] 동안 내려앉는다),
  /// 도장이 "쾅" 닿는 순간 도장 소리·진동·목소리("하나")가 함께 나온다.
  /// 말이 끝나야(그리고 [slowBeat]/[fastBeat]가 지나야) 다음 숫자로 넘어간다.
  /// [fast]면 정답 축하용: 박자가 빠르고 마지막 숫자에 칭찬을 붙인다.
  /// 도중에 화면이 사라지거나 새 세기가 시작되면 false.
  Future<bool> _countAlong(int token, {required bool fast}) async {
    final n = round.question.count;
    if (!boardUp) _raiseBoard();
    for (var i = 1; i <= n; i++) {
      if (!_alive(token)) return false;
      // 멈춤 화면(멈춤 단추·세로로 돌리기)이 떠 있으면 "계속"까지 기다린다
      await state.untilPlaying();
      if (!_alive(token)) return false;
      final last = i == n;
      // 도장이 떨어지기 시작: 사과 위 숫자와 판의 큰 숫자가 같은 순간에 바뀐다
      setState(() {
        hintShown = i;
        boardNumber = i;
        if (fast && last) boardPraise = NumberGameScreen.praise;
      });
      await Future<void>.delayed(Stamped.impactDelay);
      if (!_alive(token)) return false;
      final word = Phrases.current.count(i);
      state.audio.play(Sfx.stamp);
      HapticFeedback.mediumImpact();
      final spoken = state.audio.say(
        fast && last ? '$word, ${NumberGameScreen.praise}' : word,
      );
      await Future.wait([
        spoken.timeout(
          Duration(seconds: fast && last ? 6 : 3),
          onTimeout: () {},
        ),
        Future<void>.delayed(fast ? fastBeat : slowBeat),
      ]);
    }
    return _alive(token);
  }

  void _celebrateAt(int choice, {bool sparkle = false}) {
    final box =
        _choiceKeys[choice]?.currentContext?.findRenderObject() as RenderBox?;
    final center = box != null && box.hasSize
        ? box.localToGlobal(box.size.center(Offset.zero))
        : null;
    scene?.celebrateWith(at: center, sparkle: sparkle);
  }

  Future<void> _next() async {
    if (!mounted) return;
    if (done >= Economy.questionsPerSession) {
      state.rounds.finish(GameKind.number, stage.id);
      final reward = await state.completeSession(GameKind.number, stage.id);
      state.audio.play(Sfx.fanfare);
      state.audio.say(L10n.current.game_doneSay);
      if (!mounted) return;
      setState(() {
        summary = SessionSummary(
          coins: sessionCoins,
          stars: sessionStars,
          reward: reward,
        );
        _lowerBoard();
        bubble = null;
      });
      scene?.celebrate();
      return;
    }
    setState(() {
      round = NumberRound(
        NumberQuestion.generate(stage, rng, previous: round.question),
      );
      _lowerBoard();
      bubble = null;
      busy = false;
    });
    _memo();
    _ask();
  }

  /// 한 가지 물건만 세는 단계: 색을 바꿀 수 있는 물건은 문제마다 다른 원색으로 칠한다.
  /// 단계가 올라가면 쓰는 색도 달라진다 (1단계 빨·노·파 → 2단계 초록·주황·보라 …).
  static const _stageTints = [
    [GameColor.red, GameColor.yellow, GameColor.blue],
    [GameColor.green, GameColor.orange, GameColor.purple, GameColor.red],
    [
      GameColor.pink,
      GameColor.blue,
      GameColor.yellow,
      GameColor.green,
      GameColor.orange,
    ],
  ];
  final _tints = Expando<Color>();
  final _tintRng = Random();

  Color? _tintFor(NumberQuestion q) {
    if (!q.kind.tintable) return null;
    return _tints[q] ??= () {
      final set = _stageTints[(stage.id - 1) % _stageTints.length];
      return set[_tintRng.nextInt(set.length)].color;
    }();
  }

  /// 판을 내리고 도장을 지운다 (setState 안에서 부른다)
  void _lowerBoard() {
    _countToken++;
    hintShown = 0;
    counting = false;
    boardUp = false;
    choicesOut = false;
    boardNumber = 0;
    boardPraise = null;
  }

  void _replay() {
    setState(() {
      round = NumberRound(
        NumberQuestion.generate(stage, rng, previous: round.question),
      );
      done = 0;
      sessionCoins = 0;
      sessionStars = 0;
      _lowerBoard();
      bubble = null;
      summary = null;
      busy = false;
    });
    _memo();
    _ask();
  }

  @override
  Widget build(BuildContext context) {
    final unlocked = AppScope.of(context).unlockedStage(GameKind.number);
    final hasNext = stage.id < Stages.number.length && stage.id < unlocked;
    final q = round.question;
    return GameFrame(
      kind: GameKind.number,
      done: done,
      cheer: cheer,
      bubble: bubble,
      result: summary,
      onReady: (g) => scene = g,
      season: season,
      onReplay: _replay,
      onNext: hasNext
          ? () => Navigator.of(context).pushReplacement(
              softRoute(NumberGameScreen(stageId: stage.id + 1)),
            )
          : null,
      card: QuizCard(
        tint: GameKind.number.tint,
        prompt: q.prompt,
        onReplay: () => _ask(replay: true),
        coinPopAmount: coinPopAmount,
        coinPopTrigger: coinPopTrigger,
        coinPopSparkle: coinPopSparkle,
        body: ChoiceReader(
          key: _reader,
          question: round,
          values: () => [
            for (final ch in q.choices)
              if (!round.isDisabled(ch)) ch,
          ],
          say: Phrases.current.count,
          reading: _reading,
          child: LayoutBuilder(
            builder: (context, c) {
              // 시안3: 왼쪽에 셀 사물(장면 속), 오른쪽에 큰 보기 버튼.
              // 물건과 보기가 함께 가장 크게 보이는 비율로 나눈다 (보기는 60px 이상)
              final split = numberFieldShare(
                c.biggest,
                objects: q.scattered ? q.scene.length : q.count,
                choices: q.choices.length,
              );
              return Row(
                children: [
                  SizedBox(
                    width: (c.maxWidth - 10) * split.share,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (q.scattered)
                          ScatterField(
                            key: ValueKey(q),
                            question: q,
                            hintShown: hintShown,
                            canName: !busy && !counting,
                          )
                        else
                          ObjectField(
                            key: ValueKey(q),
                            kind: q.kind,
                            tint: _tintFor(q),
                            count: q.count,
                            hintShown: hintShown,
                            canName: !busy && !counting,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, cc) {
                        final n = q.choices.length;
                        const gap = numberChoiceGap;
                        final g = numberChoiceGrid(
                          n,
                          cc.biggest,
                          column: split.column,
                        );
                        final perRow = g.cols;
                        final rows = g.rows;
                        // 시안3: 둥근 네모 단추 (줄 높이를 다 쓰되 너무 길쭉하지 않게)
                        final (cellW, bh) = numberChoiceCell(g, cc.biggest);
                        Widget button(int ch) => AnimatedOpacity(
                          duration: const Duration(milliseconds: 300),
                          opacity: round.wrongPicks.contains(ch) ? .35 : 1,
                          child: PillButton(
                            key: _choiceKeys.putIfAbsent(ch, GlobalKey.new),
                            height: bh,
                            radius: min(cellW, bh) * .24,
                            // 시안3: 숫자 색의 밝은 파스텔 볼록 단추
                            color: Color.lerp(
                              NumberColors.of(ch),
                              Colors.white,
                              .66,
                            )!,
                            edge: Color.lerp(
                              NumberColors.of(ch),
                              Colors.white,
                              .25,
                            )!,
                            sound: null,
                            semanticLabel: '$ch',
                            enabled: !round.isDisabled(ch),
                            glow:
                                round.wrongPicks.length >= 2 &&
                                ch == q.count &&
                                !round.solved,
                            onTap: () => _onPick(ch),
                            // 좁은 휴대폰에서도 숫자가 크게 보이게 안쪽 여백을 줄인다
                            padding: const EdgeInsets.symmetric(
                              horizontal: 3,
                              vertical: 5,
                            ),
                            child: _ChoiceFace(value: ch, choices: q.choices),
                          ),
                        );
                        // 문제가 바뀌어 단추 배치(한 줄 ↔ 세로 한 칸)가 바뀌면 단추 높이가 잠깐
                        // 움직이며 바뀐다: 그동안 자리를 넘쳐도 오류 없이 가운데에 그린다
                        final choices = OverflowBox(
                          maxHeight: double.infinity,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var r = 0; r < rows; r++) ...[
                                if (r > 0) const SizedBox(height: gap),
                                // 칸 너비를 모두 같게 (마지막 줄이 덜 차면 가운데로)
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    for (
                                      var i = r * perRow;
                                      i < min(n, (r + 1) * perRow);
                                      i++
                                    ) ...[
                                      if (i > r * perRow)
                                        const SizedBox(width: gap),
                                      SizedBox(
                                        width: cellW,
                                        child: ValueListenableBuilder(
                                          valueListenable: _reading,
                                          // 읽는 보기만 잠깐 커진다
                                          builder: (_, reading, child) =>
                                              AnimatedScale(
                                                scale: reading == q.choices[i]
                                                    ? 1.12
                                                    : 1,
                                                duration: const Duration(
                                                  milliseconds: 180,
                                                ),
                                                child: child,
                                              ),
                                          child: button(q.choices[i]),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ],
                          ),
                        );
                        return Stack(
                          clipBehavior: Clip.none,
                          children: [
                            // 판이 뜨기 전에 먼저 사라진다 (판과 겹쳐 보이지 않게)
                            IgnorePointer(
                              ignoring: choicesOut,
                              child: AnimatedOpacity(
                                key: NumberGameScreen.choicesKey,
                                duration: choicesFade,
                                opacity: choicesOut ? 0 : 1,
                                child: choices,
                              ),
                            ),
                            // 같이 세는 동안 보기 자리 전체를 덮는 큰 숫자판
                            // (보기 버튼의 아래 테두리까지 가린다)
                            // 세는 동안은 보기를 고를 수 없다: 판을 누르면 살짝 흔들려
                            // 지금은 막혀 있다는 걸 보여 준다 (아무 반응 없으면 고장 난 줄 안다)
                            if (boardUp)
                              Positioned.fill(
                                bottom: -Depth.edge - 2,
                                child: BlockedNudge(
                                  onNudge: () => state.audio.play(Sfx.tap),
                                  child: CountBoard(
                                    // 맞혔을 때는 "같이 세어 볼까요?" 대신 별 (칭찬은 아래 줄에)
                                    title: busy
                                        ? null
                                        : NumberGameScreen.boardTitle,
                                    number: boardNumber,
                                    praise: boardPraise,
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// 같이 세는 동안 보기 자리를 덮는 큰 숫자판.
/// 위에 제목("같이 세어 볼까요?"), 가운데에 지금 센 숫자를 아주 크게, 아래에 한글 읽기("셋").
/// 정답 축하 때는 마지막 숫자 아래에 칭찬("셋! 정말 잘했어요!")을 쓴다.
class CountBoard extends StatelessWidget {
  const CountBoard({
    super.key,
    required this.title,
    required this.number,
    this.praise,
  });

  /// 위 제목. null이면(정답을 같이 세는 중) 글 대신 반짝이는 별 셋 ([cheerKey])
  final String? title;

  /// 지금 센 숫자 (0이면 아직 세기 전)
  final int number;
  final String? praise;

  static const numberKey = ValueKey('countBoardNumber');
  static const readingKey = ValueKey('countBoardReading');
  static const cheerKey = ValueKey('countBoardCheer');

  /// 제목 자리: 글 또는 (정답일 때) 별 셋
  Widget _title(double fontSize, {Alignment align = Alignment.center}) {
    final t = title;
    return FitBox(
      alignment: align,
      child: t != null
          ? Text(
              t,
              style: TextStyle(
                fontSize: fontSize,
                height: 1.15,
                color: Palette.text,
              ),
            )
          : Row(
              key: cheerKey,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) SizedBox(width: fontSize * .15),
                  StarIcon(size: fontSize * (i == 1 ? 1.25 : 1)),
                ],
              ],
            ),
    );
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 260),
    curve: Curves.easeOutBack,
    builder: (_, t, child) => Transform.scale(
      scale: .85 + .15 * t,
      child: Opacity(opacity: t.clamp(0.0, 1.0), child: child),
    ),
    child: LayoutBuilder(
      builder: (context, c) {
        final h = c.maxHeight;
        final color = number > 0 ? NumberColors.of(number) : Palette.textSoft;
        final reading = number > 0
            ? (praise != null
                  ? '${Phrases.current.count(number)}! $praise'
                  : Phrases.current.count(number))
            : '';
        final compact = h < CountBoard.compactBelow;
        final numberText = TweenAnimationBuilder<double>(
          // 숫자가 바뀔 때마다 사과 위 도장처럼 크게 나타났다가 도장이 "쾅" 닿는 순간
          // ([Stamped.impactDelay]) 제자리에 내려앉는다
          key: ValueKey(number),
          tween: Tween(begin: number > 0 ? 1.5 : 1, end: 1),
          duration: Stamped.impactDelay,
          curve: Curves.easeIn,
          builder: (_, s, child) => Transform.scale(scale: s, child: child),
          child: Text(
            number > 0 ? '$number' : ' ',
            key: numberKey,
            style: TextStyle(fontSize: 220, height: 1.0, color: color),
          ),
        );
        if (compact) {
          return _frame(
            h,
            border: 4,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            child: _compactBody(c, numberText, reading, color),
          );
        }
        return _frame(
          h,
          border: 5,
          padding: EdgeInsets.symmetric(horizontal: 10, vertical: h * .04),
          child: Column(
            children: [
              SizedBox(
                height: h * .16,
                width: double.infinity,
                child: _title(40),
              ),
              Expanded(child: FitBox(child: numberText)),
              SizedBox(
                height: h * .2,
                width: double.infinity,
                child: FitBox(
                  child: Text(
                    reading.isEmpty ? ' ' : reading,
                    key: readingKey,
                    style: TextStyle(fontSize: 60, color: color),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );

  /// 판 높이가 이보다 낮으면(568×320 휴대폰) 숫자를 왼쪽에 크게, 제목·한글 읽기를
  /// 오른쪽에 [compactTextSize] 글씨로 놓는다. 위아래로 쌓으면 글씨가 9px까지 작아진다.
  static const compactBelow = 110.0;

  /// 작은 판의 제목·한글 읽기 글씨 크기 (화면 전체가 340 높이 기준으로 줄어도 16px 이상)
  static const compactTextSize = 17.5;

  Widget _compactBody(
    BoxConstraints c,
    Widget numberText,
    String reading,
    Color color,
  ) {
    final innerH = max(0.0, c.maxHeight - 8 - 6);
    final innerW = max(0.0, c.maxWidth - 8 - 16);
    final numberW = min(innerH * 1.15, innerW * .3);
    return Row(
      children: [
        SizedBox(
          width: numberW,
          height: innerH,
          child: FitBox(child: numberText),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _title(compactTextSize, align: Alignment.centerLeft),
              const SizedBox(height: 4),
              FitBox(
                alignment: Alignment.centerLeft,
                child: Text(
                  reading.isEmpty ? ' ' : reading,
                  key: readingKey,
                  style: TextStyle(
                    fontSize: compactTextSize,
                    height: 1.15,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _frame(
    double h, {
    required double border,
    required EdgeInsets padding,
    required Widget child,
  }) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(min(28.0, h * .12)),
      border: Border.all(color: Palette.yellow, width: border),
      boxShadow: const [],
    ),
    padding: padding,
    child: child,
  );
}

/// 보기 버튼: 숫자만 크게 (2026-10-22 사용자 결정으로 주사위 발자국은 뺐다).
/// 숫자를 모르는 아이는 세는 소리·큰 숫자판·틀리면 힌트·두 번 틀리면 정답 빛남으로 돕는다.
/// 숫자는 버튼 안쪽(높이 78%·폭 72%)에 꽉 차게 키운다 (작은 휴대폰에서도, 태블릿에서도).
class _ChoiceFace extends StatelessWidget {
  const _ChoiceFace({required this.value, required this.choices});
  final int value;
  final List<int> choices;

  @override
  Widget build(BuildContext context) => BigText(
    '$value',
    color: NumberColors.of(value),
    like: choices.map((n) => '$n'),
    widthFactor: .72,
    heightFactor: .78,
  );
}

/// 사물 [n]개를 줄로 나누는 방법 (위 줄이 같거나 더 많게). 예: 5 → [3, 2], 7 → [4, 3], 10 → [5, 5]
List<int> objectRows(int n) {
  if (n <= 0) return const [];
  if (n <= 5) return n <= 3 ? [n] : [(n + 1) ~/ 2, n ~/ 2];
  return [(n + 1) ~/ 2, n ~/ 2];
}

/// [n]개를 [r]줄로 고르게 나눈다 (위 줄이 같거나 더 많게). 예: (3, 2) → [2, 1]
List<int> splitRows(int n, int r) =>
    [for (var i = 0; i < r; i++) (n + i) ~/ r].reversed
        .where((k) => k > 0)
        .toList();

/// 물건 [n]개를 [area]에 가장 크게 놓는 줄 나눔 (1~3줄). 줄이 칸보다 많은 세로 줄은 쓰지 않고,
/// 여러 줄이 한 줄보다 뚜렷이(15%) 클 때만 줄을 나눈다 (휴대폰은 한 줄, 태블릿은 3개도 2+1).
List<int> objectFieldRows(int n, Size area) {
  if (n <= 0) return const [];
  var best = splitRows(n, 1);
  var bestCell = min(area.width / n, area.height);
  for (var r = 2; r <= min(3, n); r++) {
    final rows = splitRows(n, r);
    if (rows.first < r) continue;
    final cell = min(area.width / rows.first, area.height / r);
    if (cell > bestCell * 1.15) (best, bestCell) = (rows, cell);
  }
  return best;
}

/// 숫자 놀이 보기 버튼의 줄·칸. 보기 3개까지는 한 줄 또는 (태블릿처럼 높은 자리에서) 한 칸 세로로만
/// 놓는다 (2+1로 들쭉날쭉하지 않게).
TileGrid numberChoiceGrid(int n, Size area, {bool column = false}) => column
    ? TileGrid(n, 1, 0)
    : TileGrid.fit(
        n,
        area,
        aspect: 1.25,
        gap: numberChoiceGap,
        maxRows: n <= 3 ? 1 : TileGrid.quizMaxRows,
      );

/// 숫자 보기 버튼 사이
const numberChoiceGap = 8.0;

/// 숫자 보기 버튼 하나의 (너비, 높이): 줄 높이를 다 쓰되 너비의 1.2배까지
(double, double) numberChoiceCell(TileGrid g, Size area) {
  final rowH = (area.height - numberChoiceGap * (g.rows - 1)) / g.rows;
  var w = (area.width - numberChoiceGap * (g.cols - 1)) / g.cols;
  // 세로 한 칸: 단추가 넓적하지 않게 높이의 1.3배까지
  if (g.cols == 1 && g.rows > 1) w = min(w, rowH * 1.3);
  return (w, min(rowH, w * 1.2));
}

/// 숫자 놀이 보기 자리에서 왼쪽 물건 칸이 차지할 비율과 보기 버튼을 세로 한 칸으로 놓을지.
/// 물건(가장 크게 놓은 칸)과 보기 단추 중 작은 쪽이 가장 커지는 배치를 고른다.
/// 보기 단추는 60px 아래로 줄지 않게 [minButton] 이상을 남긴다.
({double share, bool column}) numberFieldShare(
  Size body, {
  required int objects,
  required int choices,
  double gap = 10,
  double minButton = 72,
}) {
  var best = (share: .45, column: false);
  var bestScore = -1.0;
  for (final column in [false, if (choices <= 3) true]) {
    for (var s = .34; s <= .661; s += .02) {
      final fieldW = (body.width - gap) * s;
      final area = Size(body.width - gap - fieldW, body.height);
      final g = numberChoiceGrid(choices, area, column: column);
      final (bw, bh) = numberChoiceCell(g, area);
      if (min(bw, bh) < minButton) continue;
      final rows = objectFieldRows(objects, Size(fieldW, body.height));
      final cell = rows.isEmpty
          ? 0.0
          : min(fieldW / rows.first, body.height / rows.length);
      final object = min(cell * .9, ObjectField.maxObject);
      // 물건은 단추보다 조금 작아도 괜찮다 (단추는 누르는 자리라 크게)
      final score = min(object * 1.15, bw);
      if (score > bestScore + .5) {
        (best, bestScore) = ((share: s, column: column), score);
      }
    }
  }
  return best;
}

/// 물건 칸 높이가 이보다 낮거나 너비가 [compactFieldNarrower]보다 좁으면(568×320 휴대폰) 작은 화면 배치를 쓴다:
/// 물건을 칸에 꽉 차게 키우고, 도장은 물건보다 작게 오른쪽 위 모서리에 붙인다.
/// 844×390과 1280×800은 예전 배치 그대로.
/// (시안3 배치에서는 왼쪽에 큰 친구가 서서 568 화면의 물건 칸이 좁고 높다)
const compactFieldBelow = 100.0;
const compactFieldNarrower = 250.0;

bool isCompactField(Size area) =>
    area.height < compactFieldBelow || area.width < compactFieldNarrower;

/// 태블릿처럼 높은 물건 칸: 빈칸 없이 나눠 물건을 크게 놓는다
bool isRoomyField(Size area) => area.height >= 260;

/// 작은 화면 도장 크기: 물건의 절반쯤 (물건이 보이게)
double compactBadge(double objectSize) => max(16.0, objectSize * .5);

/// 흩어 놓은 물건 [n]개를 [area]에 가장 크게 놓는 (줄, 칸) 수 (1~3줄)
(int rows, int cols) compactScatterGrid(int n, Size area) {
  var best = (1, max(1, n));
  var bestCell = 0.0;
  for (var r = 1; r <= min(3, max(1, n)); r++) {
    final cols = (n / r).ceil();
    final cell = min(area.width / cols, area.height / r);
    if (cell > bestCell + .5) {
      bestCell = cell;
      best = (r, cols);
    }
  }
  return best;
}

/// 문제 사물 배치. 개수에 따라 줄을 나눠 크게 보여 준다.
/// 그려지는 사물 수는 항상 [count]와 같다 (인덱스를 미리 계산해 실수로 더 그리지 않게 한다).
class ObjectField extends StatelessWidget {
  const ObjectField({
    super.key,
    required this.kind,
    required this.count,
    required this.hintShown,
    this.tint,
    this.canName = true,
  });

  final ObjectKind kind;

  /// 물건을 누르면 이름을 말해 줄지 (세는 중·정답 뒤에는 끈다)
  final bool canName;

  /// 물건 색 (없으면 원래 색)
  final Color? tint;
  final int count;
  final int hintShown;

  /// 물건 하나의 가장 큰 크기 (태블릿에서 물건이 적을 때)
  static const maxObject = 240.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        // 1~3줄 중 물건이 가장 크게 나오는 줄 나눔 (높은 칸에서는 3개도 2+1로 크게)
        final rows = objectFieldRows(count, c.biggest);
        final cols = rows.isEmpty ? 1 : rows.first;
        final cell = min(c.maxWidth / cols, c.maxHeight / max(1, rows.length));
        final compact = isCompactField(c.biggest);
        final size = min(cell * (compact ? .94 : .9), maxObject);
        var start = 0;
        final rowWidgets = <Widget>[];
        for (final n in rows) {
          final first = start;
          rowWidgets.add(
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var k = 0; k < n; k++)
                  _item(first + k, size, cell, compact),
              ],
            ),
          );
          start += n;
        }
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: rowWidgets,
        );
      },
    );
  }

  Widget _item(int i, double size, double cell, bool compact) =>
      TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 380 + i * 90),
        curve: Curves.easeOutBack,
        builder: (_, t, child) =>
            Transform.scale(scale: max(0.0, t), child: child),
        child: SizedBox(
          width: cell,
          height: cell,
          child: SayName(
            name: kind.sayName(),
            enabled: canName,
            child: compact
                // 작은 화면: 물건 크기만 한 상자에 작은 도장을 오른쪽 위 모서리로
                ? Center(
                    child: SizedBox.square(
                      dimension: size,
                      child: Stamped(
                        number: i < hintShown ? i + 1 : null,
                        badgeSize: compactBadge(size),
                        corner: true,
                        child: ObjectIcon(kind, color: tint, size: size),
                      ),
                    ),
                  )
                : Stamped(
                    number: i < hintShown ? i + 1 : null,
                    badgeSize: max(30, size * .4),
                    child: ObjectIcon(kind, color: tint, size: size),
                  ),
          ),
        ),
      );
}

/// 여러 물건을 흩어 놓은 화면. 힌트 때는 세는 물건에만 번호를 붙이고 나머지는 흐리게 한다.
class ScatterField extends StatelessWidget {
  const ScatterField({
    super.key,
    required this.question,
    required this.hintShown,
    this.canName = true,
  });

  final NumberQuestion question;
  final int hintShown;

  /// 물건을 누르면 이름을 말해 줄지 (세는 중·정답 뒤에는 끈다)
  final bool canName;

  @override
  Widget build(BuildContext context) {
    final order = question.targetsInOrder;
    return LayoutBuilder(
      builder: (context, c) {
        final cellW = c.maxWidth / question.cols;
        final cellH = c.maxHeight / question.rows;
        final size = min(min(cellW * .84, cellH * .9), 190.0);
        // 원래 흩어 놓은 자리보다 칸을 다시 나눈 쪽이 물건이 더 크면 그쪽으로
        if (isCompactField(c.biggest) ||
            isRoomyField(c.biggest) ||
            _filledSize(c.biggest) > size * 1.1) {
          return _filled(c.biggest, order);
        }
        final counting = hintShown > 0;
        var i = 0;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            for (final o in question.scene)
              Positioned(
                left: (o.x * c.maxWidth - size / 2).clamp(
                  0.0,
                  max(0.0, c.maxWidth - size),
                ),
                top: (o.y * c.maxHeight - size / 2).clamp(
                  0.0,
                  max(0.0, c.maxHeight - size),
                ),
                width: size,
                height: size,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: Duration(milliseconds: 380 + (i++) * 60),
                  curve: Curves.easeOutBack,
                  builder: (_, t, child) =>
                      Transform.scale(scale: max(0.0, t), child: child),
                  child: SayName(
                    name: o.kind.sayName(o.color),
                    enabled: canName,
                    child: Stamped(
                      number: o.target && order.indexOf(o) < hintShown
                          ? order.indexOf(o) + 1
                          : null,
                      badgeSize: max(28, size * .4),
                      badgeTop: -4,
                      child: ObjectIcon(
                        o.kind,
                        color: o.color?.color,
                        size: size,
                        faded: counting && !o.target,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  /// 작은 화면(568×320)·태블릿, 또는 그쪽이 더 클 때: 칸 수를 화면 비율에 맞게 다시 나눠 물건을 가장 크게 놓는다.
  /// 읽는 순서(위→아래, 왼→오른)는 그대로 두고, 세는 물건은 도장 번호 순서대로 놓아
  /// 1, 2, 3 …이 화면에서도 왼쪽 위부터 차례로 찍힌다. 물건마다 살짝 흔들어 흩어 놓은 느낌을 남긴다.
  /// 칸을 다시 나눠 놓을 때의 물건 크기
  double _filledSize(Size area) {
    final (rows, cols) = compactScatterGrid(question.scene.length, area);
    // 넓은 칸은 흩어진 느낌이 나게 칸에 조금 여유를 둔다
    return min(area.width / cols, area.height / rows) *
        (isCompactField(area) ? .92 : .86);
  }

  Widget _filled(Size area, List<SceneObject> order) {
    final compact = isCompactField(area);
    final n = question.scene.length;
    final (rows, cols) = compactScatterGrid(n, area);
    final cellW = area.width / cols;
    final cellH = area.height / rows;
    final size = _filledSize(area);
    // 원래 자리의 읽는 순서대로 칸에 놓는다 (세는 물건 자리에는 번호 순서대로)
    final reading = [...question.scene]
      ..sort((a, b) {
        final dy = a.y - b.y;
        if (dy.abs() > .12) return dy.sign.toInt();
        return a.x.compareTo(b.x);
      });
    var nextTarget = 0;
    final placed = [
      for (final o in reading) o.target ? order[nextTarget++] : o,
    ];
    // 마지막 줄이 덜 차면 가운데로
    final lastRow = n - (rows - 1) * cols;
    final counting = hintShown > 0;
    final slackX = max(0.0, cellW - size), slackY = max(0.0, cellH - size);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (var k = 0; k < n; k++)
          () {
            final o = placed[k];
            final r = k ~/ cols, col = k % cols;
            final rowShift = r == rows - 1 ? (cols - lastRow) * cellW / 2 : 0.0;
            // 원래 자리의 소수 부분으로 정해지는 작은 흔들림 (그릴 때마다 같다)
            final jx = ((o.x * 97) % 1 - .5) * slackX;
            final jy = ((o.y * 89) % 1 - .5) * slackY;
            final target = o.target ? order.indexOf(o) : -1;
            return Positioned(
              left: col * cellW + rowShift + (cellW - size) / 2 + jx,
              top: r * cellH + (cellH - size) / 2 + jy,
              width: size,
              height: size,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: Duration(milliseconds: 380 + k * 60),
                curve: Curves.easeOutBack,
                builder: (_, t, child) =>
                    Transform.scale(scale: max(0.0, t), child: child),
                child: SayName(
                  name: o.kind.sayName(o.color),
                  enabled: canName,
                  child: Stamped(
                    number: target >= 0 && target < hintShown
                        ? target + 1
                        : null,
                    badgeSize: compact ? compactBadge(size) : size * .4,
                    corner: compact,
                    badgeTop: compact ? 0 : -4,
                    child: ObjectIcon(
                      o.kind,
                      color: o.color?.color,
                      size: size,
                      faded: counting && !o.target,
                    ),
                  ),
                ),
              ),
            );
          }(),
      ],
    );
  }
}
