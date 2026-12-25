import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../character/animal_painter.dart';
import '../../character/character_view.dart';
import '../../core/economy.dart';
import '../../core/palette.dart';
import '../../core/paper.dart';
import '../../data/game_kinds.dart';
import '../../l10n/l10n.dart';
import '../../services/audio_service.dart';
import '../../services/eye_guard.dart';
import '../../services/game_state.dart';
import '../../widgets/common.dart';
import '../../widgets/hold_button.dart';
import '../../widgets/poke_character.dart';
import '../../vehicle/ride_view.dart';
import 'fence.dart';
import 'paw_stones.dart' show SandPathPainter;
import 'scene_game.dart';
import '../../theme/app_widgets.dart';

/// 모든 놀이의 공통 화면 틀 (시안3, 2026-12-25 디자인 정리): 하늘·풀밭 배경, 왼쪽 위 멈춤
/// ([AppIconButton])·오른쪽 위 코인, 위 말풍선([SpeechBubble], 문제), 가운데 문제 칸([QuestionCard]),
/// 왼쪽 아래 큰 친구, 아래 진행 트랙([ProgressTrack]: 발자국 자리와 골인 깃발), 멈춤·결과 화면.
class GameFrame extends StatefulWidget {
  const GameFrame({
    super.key,
    this.kind,
    required this.done,
    required this.card,
    required this.cheer,
    required this.bubble,
    required this.onReady,
    this.season,
    required this.result,
    required this.onReplay,
    this.onNext,
    this.total = Economy.questionsPerSession,
    this.mood = CharMood.normal,
  });

  /// 놀이 종류: 발자국·깃발·결과 화면이 이 놀이의 색을 쓴다
  final GameKind? kind;
  final int done;
  final int total;

  /// 문제 카드 (문제 + 보기)
  final Widget card;
  final int cheer;
  final String? bubble;
  final CharMood mood;
  final ValueChanged<SceneGame> onReady;

  /// 이 단계의 계절 (배경과 음악). null이면 오늘 날짜의 계절.
  final Season? season;

  /// 결과 (null이면 아직 놀이 중)
  final SessionSummary? result;
  final VoidCallback onReplay;
  final VoidCallback? onNext;

  @override
  State<GameFrame> createState() => _GameFrameState();
}

class SessionSummary {
  const SessionSummary({
    required this.coins,
    required this.stars,
    required this.reward,
    this.total = Economy.questionsPerSession,
  });
  final int coins;

  /// 한 번에 맞힌 문제 수 (= 노란 별 수)
  final int stars;

  /// 한 판의 문제 수 (= 별 칸 수)
  final int total;
  final SessionReward reward;
}

class _GameFrameState extends State<GameFrame> {
  bool _paused = false;

  /// 눈 지킴이: 놀이 화면은 아이 화면(카메라 켬), 멈춤 화면이 열리면 끈다
  EyeGuard? _eye;

  /// 세로 창 안내가 덮였는지 ([GameState.rotatedAway])
  ValueNotifier<bool>? _rotated;
  GameState? _state;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = _state = AppScope.read(context);
    final eye = state.eye;
    if (!identical(eye, _eye)) {
      _eye?.hidePlay(this);
      _eye = eye..showPlay(this, paused: _paused);
    }
    if (!identical(state.rotatedAway, _rotated)) {
      _rotated?.removeListener(_onRotated);
      _rotated = state.rotatedAway..addListener(_onRotated);
    }
  }

  /// 세로로 돌리면 멈춤 화면을 띄운다. 놀이 화면과 진행(문제·발자국)은 그대로 있고,
  /// 가로로 돌아오면 멈춤 화면의 "계속"으로 같은 문제를 이어 간다.
  void _onRotated() {
    if (!mounted || _rotated?.value != true) return;
    if (_paused || widget.result != null) return;
    _setPaused(true);
  }

  @override
  void dispose() {
    // 멈춘 채 화면을 떠나면(집으로) 기다리던 흐름이 끝나도록 풀어 둔다
    if (_paused) _state?.gameHeld.value = false;
    _rotated?.removeListener(_onRotated);
    _eye?.hidePlay(this);
    super.dispose();
  }

  void _setPaused(bool on) {
    setState(() => _paused = on);
    _eye?.showPlay(this, paused: on);
    _state?.gameHeld.value = on;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    // 멈춤·결과 화면이 덮고 있으면 뒤의 배경(구름·새)과 캐릭터 움직임을 멈춘다 (다시 그리지 않게)
    final still = _paused || widget.result != null;
    final accent = widget.kind?.color ?? Palette.pink;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _setPaused(true);
      },
      child: Scaffold(
        body: Stack(
          children: [
            Positioned.fill(
              child: TickerMode(
                enabled: !still,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: SceneBackground(
                        groundLevel: .78,
                        season: widget.season,
                        onReady: widget.onReady,
                      ),
                    ),
                    SafeArea(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1180),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                            child: LayoutBuilder(
                              builder: (context, c) =>
                                  _stage(context, state, c.biggest, accent),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_paused) _PauseOverlay(onResume: () => _setPaused(false)),
            if (widget.result != null)
              _ResultOverlay(
                summary: widget.result!,
                color: widget.kind?.color ?? Palette.yellow,
                onReplay: widget.onReplay,
                onNext: widget.onNext,
              ),
          ],
        ),
      ),
    );
  }
}

extension on _GameFrameState {
  /// 시안3 배치: 왼쪽 위 멈춤, 오른쪽 위 코인, 위 말풍선(문제 카드가 그린다), 왼쪽 아래 큰 친구,
  /// 아래 모래 길의 발자국 돌과 골인 깃발. 문제 카드는 [GameStage]로 이 자리들을 알고 비켜 놓는다.
  Widget _stage(
    BuildContext context,
    GameState state,
    Size size,
    Color accent,
  ) {
    final m = GameStage.measure(size, riding: state.ride != null);
    final friendBottom = m.ground * .3;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // 풀밭의 하얀 울타리 (시안3): 친구 뒤에서 시작해 문제 그림 뒤를 지나 모래 길 바로 위에 선다
        Positioned(
          key: GameStage.fenceKey,
          left: m.friendWidth * .75,
          width: max(0, size.width * .62 - m.friendWidth * .75),
          bottom: m.ground - (m.ground + 60) * .1,
          height: (size.height * .15).clamp(40.0, 110.0).toDouble(),
          child: const FenceDecor(),
        ),
        // 모래 길 (화면 양 끝까지)
        Positioned(
          left: -600,
          right: -600,
          bottom: -60,
          height: m.ground + 60,
          child: const CustomPaint(painter: SandPathPainter()),
        ),
        Positioned.fill(
          child: GameStage(
            metrics: m,
            bubble: widget.bubble,
            child: widget.card,
          ),
        ),
        // 진행 트랙 (모든 놀이 하나): 문제 칸 위에 그려 골인 깃발이 가려지지 않게. 누르기는 지나간다.
        Positioned(
          left: m.friendWidth + 4,
          right: 0,
          bottom: 0,
          height: m.ground,
          child: IgnorePointer(
            child: ProgressTrack(
              total: widget.total,
              done: widget.done,
              color: accent,
            ),
          ),
        ),
        // 말하는 친구: 크게 왼쪽 아래 (탈것을 고르면 정면으로 타고 있다). 맞히면 폴짝.
        Positioned(
          left: 0,
          bottom: friendBottom,
          width: m.friendWidth,
          child: Center(
            key: GameStage.friendKey,
            child: state.ride != null
                ? SizedBox(
                    width: m.friendWidth,
                    height: m.friendWidth * GameStage.rideScale * 2 / 3,
                    child: OverflowBox(
                      maxWidth: m.friendWidth * GameStage.rideScale,
                      child: RideView(
                        width: m.friendWidth * GameStage.rideScale,
                        cheer: widget.cheer,
                      ),
                    ),
                  )
                : CharacterView(
                    equipped: state.equipped,
                    cheer: widget.cheer,
                    mood: widget.mood,
                    size: m.friendWidth,
                  ),
          ),
        ),
        Positioned(
          left: 0,
          top: (m.top - m.pause) / 2,
          child: AppIconButton(
            icon: Icons.pause_rounded,
            label: context.l10n.game_pause,
            size: m.pause,
            onTap: () {
              state.audio.stopVoice();
              _setPaused(true);
            },
          ),
        ),
        Positioned(
          right: 0,
          top: 0,
          width: m.coin,
          height: min(m.top, 64),
          child: FitBox(
            alignment: Alignment.centerRight,
            child: CountBadge(
              icon: const CoinIcon(size: 32),
              value: state.coins,
              label: context.l10n.common_coins,
            ),
          ),
        ),
      ],
    );
  }
}

/// 놀이 화면의 자리 크기 (시안3 배치). [GameFrame]이 재고, 문제 카드([QuizCard])가 읽어서
/// 말풍선은 멈춤·코인 사이 위 줄에, 보기는 친구 오른쪽·모래 길 위에 놓는다.
class StageMetrics {
  const StageMetrics({
    this.top = 72,
    this.pause = 60,
    this.coin = 0,
    this.friendWidth = 0,
    this.ground = 0,
    this.tailGap = 12,
    this.tail = 0,
  });

  /// 위 줄(말풍선) 높이
  final double top;

  /// 멈춤 단추 지름 (말풍선은 그 오른쪽에서 시작)
  final double pause;

  /// 오른쪽 위 코인 자리 너비
  final double coin;

  /// 왼쪽 아래 친구(또는 탈것 탄 친구) 칸 너비
  final double friendWidth;

  /// 아래 모래 길(발자국 돌) 높이
  final double ground;

  /// 말풍선 아래 보기 자리까지의 틈
  final double tailGap;

  /// 말풍선 꼬리 길이 (친구 머리 위까지, 0이면 꼬리 없음)
  final double tail;
}

/// 놀이 화면 틀이 문제 카드에게 알려 주는 자리와 친구의 말 ([bubble]: 칭찬·"다시 찾아볼까요?").
class GameStage extends InheritedWidget {
  const GameStage({
    super.key,
    required this.metrics,
    this.bubble,
    required super.child,
  });

  final StageMetrics metrics;
  final String? bubble;

  /// 왼쪽 아래 친구 자리 (테스트용)
  static const friendKey = ValueKey('stageFriend');

  /// 풀밭 울타리 자리 (테스트용)
  static const fenceKey = ValueKey('stageFence');

  static GameStage? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GameStage>();

  /// 탈것 그림을 친구 칸보다 넓게 그리는 배율 (그림 양옆의 빈 곳이 칸 밖으로 나간다)
  static const rideScale = 1.4;

  /// 화면 크기에 맞춘 자리 크기
  static StageMetrics measure(Size size, {bool riding = false}) {
    final w = size.width, h = size.height;
    // 위 말풍선·아래 모래 길은 조금 얇게: 문제 그림과 보기가 쓸 높이를 넓힌다
    final top = (h * .18).clamp(68.0, 100.0).toDouble();
    final ground = (h * .14).clamp(44.0, 88.0).toDouble();
    final tailGap = (h * .03).clamp(8.0, 20.0).toDouble();
    // 친구 키(= 너비 × 1.2): 말풍선 꼬리 아래에 머리가 오도록
    final room = h - top - tailGap - 8 - ground * .3;
    // 좁은 휴대폰에서는 보기가 60px 아래로 줄지 않게 친구 칸을 조금 좁힌다.
    // 휴대폰 가로(844)는 문제 그림·보기에 너비를 더 주려고 조금 좁게, 태블릿은 넉넉하게.
    final share = w < 700 ? .2 : (w < 1000 ? .205 : .23);
    final walkW = min(min(h * .58, room) / 1.2, w * share);
    // 탈것 칸: 탈것 그림([RideView], 높이 = 너비 × 2/3)은 양옆이 비어 있어서
    // 칸보다 [rideScale]배 넓게 그려 칸을 꽉 채운다 (탈것은 그림 폭의 70% 안쪽)
    final rideW = min(
      min(h * .58, room) * 1.5 / rideScale,
      w * (w < 700 ? .21 : .22),
    );
    final friendW = riding ? rideW : walkW;
    final friendH = riding ? friendW * rideScale * 2 / 3 : friendW * 1.2;
    // 꼬리는 친구 머리 바로 위까지 내려온다 (그림 위쪽 여백만큼 조금 더)
    final friendTop = h - ground * .3 - friendH * .9;
    final tail = (friendTop - top - 4).clamp(tailGap, h * .3).toDouble();
    return StageMetrics(
      top: top,
      pause: min(top - 4, 72.0),
      coin: (w * .16).clamp(110.0, 180.0).toDouble(),
      friendWidth: friendW,
      ground: ground,
      tailGap: tailGap,
      tail: tail,
    );
  }

  @override
  bool updateShouldNotify(GameStage old) =>
      old.bubble != bubble ||
      old.metrics.top != metrics.top ||
      old.metrics.friendWidth != metrics.friendWidth ||
      old.metrics.ground != metrics.ground ||
      old.metrics.coin != metrics.coin;
}

class _PauseOverlay extends StatelessWidget {
  const _PauseOverlay({required this.onResume});
  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: Container(
      color: const Color(0x8033305A),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(Gaps.lg),
      child: FitBox(
        child: AppCard(
          padding: const EdgeInsets.all(28),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _BigChoice(
                icon: Icons.play_arrow_rounded,
                label: context.l10n.game_resume,
                color: AppColors.accent,
                onTap: onResume,
              ),
              const SizedBox(width: 24),
              // 실수로 나가지 않게 약 1초 꾹 눌러야 집으로 간다 (고리가 차오름)
              HoldToConfirm(
                icon: Icons.home_rounded,
                label: context.l10n.common_home,
                color: AppColors.card,
                onConfirmed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _BigChoice extends StatelessWidget {
  const _BigChoice({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.size = 104,
  });
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    semanticLabel: label,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: Raised.box(color, shape: BoxShape.circle),
          child: Icon(icon, size: size * .58, color: Palette.text),
        ),
        const SizedBox(height: Gaps.sm + 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: TextSizes.label,
            color: Palette.text,
          ),
        ),
      ],
    ),
  );
}

class _ResultOverlay extends StatefulWidget {
  const _ResultOverlay({
    required this.summary,
    required this.color,
    required this.onReplay,
    this.onNext,
  });
  final SessionSummary summary;

  /// 그 놀이의 색 (축하 장면 전체가 이 색을 쓴다)
  final Color color;
  final VoidCallback onReplay;
  final VoidCallback? onNext;

  @override
  State<_ResultOverlay> createState() => _ResultOverlayState();
}

class _ResultOverlayState extends State<_ResultOverlay> {
  int _cheer = 0;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 250), () {
      if (mounted) setState(() => _cheer++);
    });
    _invite = Timer(inviteAfter, () {
      // 덮개(눈 지킴이·쉬기)가 가리고 있으면 말하지 않는다
      if (!TickerMode.valuesOf(context).enabled) return;
      final l = L10n.current;
      AppScope.read(context).audio
          .say(widget.onNext == null ? l.game_oneMore : l.game_nextAskSay);
    });
  }

  /// 글자를 못 읽는 아이에게 다음에 누를 버튼을 한 번 말로 알려 준다.
  /// 칭찬을 다 듣고도 가만히 있을 때만.
  Timer? _invite;
  static const inviteAfter = Duration(seconds: 6);

  @override
  void dispose() {
    _invite?.cancel();
    super.dispose();
  }

  /// 오른쪽 내용(리본·별·코인·버튼)을 그리는 기준 크기. 칸에 맞춰 통째로 줄이거나 키운다.
  static const contentSize = Size(420, 396);

  /// 오른쪽 내용 배율의 범위. 아래 한계는 버튼(104)이 60px 아래로 줄지 않게.
  static const minScale = .6;
  static const maxScale = 1.3;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final s = widget.summary;
    final totalCoins = s.coins + s.reward.total;
    return Positioned.fill(
      // 그 놀이의 연한 색 바탕: 축하하는 밝은 분위기 (번쩍임 없이 한 번 서서히)
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 260),
        builder: (_, t, child) => Opacity(opacity: t, child: child),
        child: Container(
          // 놀이 화면 위를 덮는 어두운 막 (멈춤 화면과 같은 막, 놀이 색은 왼쪽 그림 칸에만)
          color: const Color(0x8033305A),
          child: Stack(
            children: [
              // 화면 가장자리에 흩어진 색종이 (멈춰 있는 그림)
              const Positioned.fill(
                child: CustomPaint(painter: ConfettiPainter()),
              ),
              SafeArea(
                minimum: const EdgeInsets.all(10),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 1120,
                      maxHeight: 660,
                    ),
                    child: AppCard(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 왼쪽: 햇살 무늬 위에 크게 선 내 친구
                          Expanded(flex: 9, child: _hero(state)),
                          const SizedBox(width: 10),
                          // 오른쪽: 리본, 별, 코인, 열린 단계, 버튼
                          Expanded(
                            flex: 11,
                            child: LayoutBuilder(
                              builder: (context, c) {
                                final k = min(
                                  c.maxWidth / contentSize.width,
                                  c.maxHeight / contentSize.height,
                                ).clamp(minScale, maxScale);
                                return Center(
                                  child: SizedBox(
                                    width: contentSize.width * k,
                                    height: contentSize.height * k,
                                    child: FittedBox(
                                      child: SizedBox.fromSize(
                                        size: contentSize,
                                        child: _content(s, totalCoins),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 왼쪽 무대: 놀이 색 바탕 + 햇살 + 색종이 + 큰 캐릭터 (누르면 콕 반응)
  Widget _hero(GameState state) => ClipRRect(
    borderRadius: BorderRadius.circular(Radii.lg),
    child: ColoredBox(
      color: widget.color,
      child: LayoutBuilder(
        builder: (context, c) {
          final size = min(
            c.maxHeight * .86 / 1.2,
            c.maxWidth * .82,
          ).clamp(60.0, 420.0).toDouble();
          return Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: CustomPaint(painter: SunburstPainter(widget.color)),
              ),
              const Positioned.fill(
                child: CustomPaint(
                  painter: ConfettiPainter(
                    count: 16,
                    seed: 11,
                    hole: Size(.62, .7),
                  ),
                ),
              ),
              Positioned(
                bottom: c.maxHeight * .07,
                child: PokeCharacter(
                  child: CharacterView(
                    equipped: state.equipped,
                    cheer: _cheer,
                    size: size,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );

  Widget _content(SessionSummary s, int totalCoins) {
    final next = widget.onNext != null;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _Ribbon(text: context.l10n.game_praiseSay, color: widget.color),
        const SizedBox(height: Gaps.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < s.total; i++)
              _PopIn(
                delayMs: 200 + i * 120,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: StarIcon(
                    // 가운데 별이 가장 크다 (왕관처럼)
                    size: 44 + (2 - (i - (s.total - 1) / 2).abs()) * 5.0,
                    color: i < s.stars
                        ? Palette.yellow
                        : const Color(0xFFD3DFEC),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: Gaps.md),
        FitBox(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _PopIn(
                delayMs: 850,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(14, 8, 22, 8),
                  decoration: chipDecoration(color: Palette.yellowSoft),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CoinIcon(size: 42),
                      const SizedBox(width: Gaps.sm),
                      Text(
                        '+$totalCoins',
                        style: const TextStyle(
                          fontSize: TextSizes.hero,
                          color: Palette.coinDeep,
                          height: 1.1,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (s.reward.unlockedStage != null) ...[
                const SizedBox(width: Gaps.lg),
                const Icon(
                  Icons.lock_open_rounded,
                  size: 26,
                  color: Palette.text,
                ),
                const SizedBox(width: Gaps.xs),
                Text(
                  context.l10n.game_stageOpened(s.reward.unlockedStage!),
                  style: const TextStyle(
                    fontSize: TextSizes.label,
                    color: Palette.text,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: Gaps.lg + 2),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            // 다음에 누를 버튼만 강조색으로 크게 (다음 단계, 없으면 또 하기)
            _BigChoice(
              icon: Icons.replay_rounded,
              label: context.l10n.home_replay,
              color: next ? AppColors.card : AppColors.accent,
              size: next ? 100 : 128,
              onTap: widget.onReplay,
            ),
            if (next) ...[
              const SizedBox(width: Gaps.lg + 4),
              _BigChoice(
                icon: Icons.arrow_forward_rounded,
                label: context.l10n.game_nextStage,
                color: AppColors.accent,
                size: 128,
                onTap: widget.onNext!,
              ),
            ],
            const SizedBox(width: Gaps.lg + 4),
            _BigChoice(
              icon: Icons.home_rounded,
              label: context.l10n.common_home,
              color: AppColors.card,
              size: 100,
              onTap: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ],
    );
  }
}

/// 한 번만 통 튀어나온다 (계속 움직이지 않는다)
class _PopIn extends StatelessWidget {
  const _PopIn({required this.delayMs, required this.child});
  final int delayMs;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final total = delayMs + 360;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      builder: (_, t, c) {
        final local = ((t * total - delayMs) / 360).clamp(0.0, 1.0);
        return Transform.scale(
          scale: Curves.easeOutBack.transform(local),
          child: c,
        );
      },
      child: child,
    );
  }
}

/// 놀이 색 리본 이름표 (양 끝이 V자로 갈라진 띠)
class _Ribbon extends StatelessWidget {
  const _Ribbon({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _RibbonPainter(color),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(56, 10, 56, 16),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: TextSizes.heading + 2,
          color: Palette.text,
          height: 1.1,
        ),
      ),
    ),
  );
}

class _RibbonPainter extends CustomPainter {
  const _RibbonPainter(this.color);
  final Color color;

  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height - 6;
    // 뒤쪽 꼬리 (조금 어둡게)
    final tailColor = Depth.edgeOf(color);
    for (final left in [true, false]) {
      final x0 = left ? 0.0 : w;
      final d = left ? 1.0 : -1.0;
      final tail = Path()
        ..moveTo(x0 + d * 30, 12)
        ..lineTo(x0, 12)
        ..lineTo(x0 + d * 14, h * .5 + 10)
        ..lineTo(x0, h + 6)
        ..lineTo(x0 + d * 30, h + 6)
        ..close();
      c.drawPath(tail, Paint()..color = tailColor);
    }
    final band = RRect.fromRectAndRadius(
      Rect.fromLTWH(20, 0, w - 40, h),
      const Radius.circular(14),
    );
    c.drawRRect(band.shift(const Offset(0, 4)), Paint()..color = tailColor);
    c.drawRRect(band, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_RibbonPainter old) => old.color != color;
}

/// 캐릭터 뒤의 햇살과 발밑 언덕 (멈춰 있는, 바탕보다 조금 밝은 색종이)
class SunburstPainter extends CustomPainter {
  const SunburstPainter(this.color);
  final Color color;

  @override
  void paint(Canvas c, Size s) {
    final o = Offset(s.width / 2, s.height * .5);
    final r = s.longestSide;
    final ray = paper(Color.lerp(color, Colors.white, .16)!);
    for (var i = 0; i < 12; i++) {
      final a = i * pi / 6;
      c.drawPath(
        Path()
          ..moveTo(o.dx, o.dy)
          ..lineTo(o.dx + cos(a - .13) * r, o.dy + sin(a - .13) * r)
          ..lineTo(o.dx + cos(a + .13) * r, o.dy + sin(a + .13) * r)
          ..close(),
        ray,
      );
    }
    c.drawCircle(
      o,
      s.shortestSide * .42,
      paper(Color.lerp(color, Colors.white, .5)!),
    );
    c.drawOval(
      Rect.fromLTRB(
        -s.width * .15,
        s.height * .8,
        s.width * 1.15,
        s.height * 1.4,
      ),
      paper(Color.lerp(color, Colors.white, .74)!),
    );
  }

  @override
  bool shouldRepaint(SunburstPainter old) => old.color != color;
}

/// 결과 화면의 색종이·별 (정해진 자리, 움직이지 않음).
/// [hole]은 가운데를 비워 둘 타원 크기(칸에 대한 비율)로, 그 안에는 뿌리지 않는다.
class ConfettiPainter extends CustomPainter {
  const ConfettiPainter({this.count = 40, this.seed = 3, this.hole});

  final int count;
  final int seed;
  final Size? hole;

  static const _colors = [
    Color(0xFFF59AB5),
    Color(0xFFFFCF4D),
    Color(0xFF8ED6B5),
    Color(0xFF6FB7E8),
    Color(0xFFC6B5E8),
    Color(0xFFFF9A5A),
  ];

  @override
  void paint(Canvas c, Size s) {
    final rnd = Random(seed);
    for (var i = 0; i < count; i++) {
      var x = 0.0, y = 0.0;
      // 가운데 구멍 밖에 떨어질 때까지 몇 번 다시 뽑는다
      for (var tries = 0; tries < 8; tries++) {
        x = 8 + rnd.nextDouble() * (s.width - 16);
        y = 8 + rnd.nextDouble() * (s.height - 16);
        final h = hole;
        if (h == null) break;
        final dx = (x - s.width / 2) / (s.width * h.width / 2);
        final dy = (y - s.height / 2) / (s.height * h.height / 2);
        if (dx * dx + dy * dy > 1) break;
      }
      final col = _colors[i % _colors.length];
      c.save();
      c.translate(x, y);
      c.rotate(rnd.nextDouble() * pi);
      switch (i % 3) {
        case 0:
          c.drawRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTWH(-7, -3.5, 14, 7),
              const Radius.circular(2),
            ),
            Paint()..color = col,
          );
        case 1:
          c.drawCircle(Offset.zero, 5, Paint()..color = col);
        default:
          final p = Path();
          for (var k = 0; k < 10; k++) {
            final a = -pi / 2 + k * pi / 5;
            final rr = k.isEven ? 9.0 : 4.0;
            k == 0
                ? p.moveTo(cos(a) * rr, sin(a) * rr)
                : p.lineTo(cos(a) * rr, sin(a) * rr);
          }
          c.drawPath(p..close(), Paint()..color = col);
      }
      c.restore();
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 정답 때 "+2" 코인이 위로 떠오르는 작은 표시
class CoinPop extends StatelessWidget {
  const CoinPop({
    super.key,
    required this.amount,
    required this.trigger,
    this.sparkle = false,
  });
  final int amount;
  final int trigger;

  /// 한 번에 맞혔다: 코인 둘레에 금빛 반짝이가 더 터진다 (힌트 뒤에 맞혀도 코인·발자국은 그대로 받는다)
  final bool sparkle;

  static const sparkleKey = ValueKey('coinPopSparkle');

  @override
  Widget build(BuildContext context) {
    if (trigger == 0) return const SizedBox.shrink();
    return TweenAnimationBuilder<double>(
      key: ValueKey(trigger),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1100),
      builder: (_, t, child) => Opacity(
        // t가 딱 .7이면 (1 - .7) / .3이 1을 살짝 넘으므로 0~1로 묶는다
        opacity: t < .7 ? 1 : ((1 - t) / .3).clamp(0.0, 1.0),
        child: Transform.translate(offset: Offset(0, -40 * t), child: child),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (sparkle)
            TweenAnimationBuilder<double>(
              key: sparkleKey,
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 900),
              builder: (_, t, child) => CustomPaint(
                foregroundPainter: FirstTrySparklePainter(t),
                child: child,
              ),
              child: const CoinIcon(size: 34),
            )
          else
            const CoinIcon(size: 34),
          const SizedBox(width: 4),
          Text(
            '+$amount',
            style: const TextStyle(
              fontSize: TextSizes.number,
              color: Palette.coinDeep,
            ),
          ),
        ],
      ),
    );
  }
}

/// 한 번에 맞혔을 때 코인 둘레에 퍼지는 금빛 반짝이 (네 갈래 빛 6개가 커졌다 사라진다)
class FirstTrySparklePainter extends CustomPainter {
  const FirstTrySparklePainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final grow = Curves.easeOutCubic.transform(t.clamp(0.0, 1.0));
    final fade = t < .6 ? 1.0 : ((1 - t) / .4).clamp(0.0, 1.0);
    final ring = size.shortestSide * (.55 + .45 * grow);
    for (var i = 0; i < 6; i++) {
      final a = -pi / 2 + i * pi / 3 + t * .6;
      final p = c + Offset(cos(a), sin(a)) * ring;
      final r = size.shortestSide * (i.isEven ? .26 : .18) * (.4 + .6 * grow);
      _twinkle(
        canvas,
        p,
        r,
        (i.isEven ? Palette.yellow : Colors.white).withValues(alpha: fade),
      );
    }
  }

  static void _twinkle(Canvas c, Offset o, double r, Color color) {
    final w = r * .28;
    final path = Path()
      ..moveTo(o.dx, o.dy - r)
      ..quadraticBezierTo(o.dx + w * .3, o.dy - w * .3, o.dx + r, o.dy)
      ..quadraticBezierTo(o.dx + w * .3, o.dy + w * .3, o.dx, o.dy + r)
      ..quadraticBezierTo(o.dx - w * .3, o.dy + w * .3, o.dx - r, o.dy)
      ..quadraticBezierTo(o.dx - w * .3, o.dy - w * .3, o.dx, o.dy - r)
      ..close();
    c.drawPath(
      path,
      Paint()
        ..color = Palette.coinDeep.withValues(alpha: color.a * .5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * .12,
    );
    c.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(FirstTrySparklePainter old) => old.t != t;
}

/// 효과음 + 음성을 한 번에
extension Speak on AudioService {
  Future<void> cheer(String text) async {
    await play(Sfx.correct);
    await say(text);
  }
}
