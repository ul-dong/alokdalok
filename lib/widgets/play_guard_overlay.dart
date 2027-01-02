import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../character/character_view.dart';
import '../core/palette.dart';
import '../core/slow_clock.dart';
import '../l10n/l10n.dart';
import '../screens/children_screen.dart';
import '../services/game_state.dart';
import '../services/play_clock.dart';
import 'common.dart';
import 'parental_gate.dart';
import '../theme/app_widgets.dart';

/// 놀이 시간·눈 쉬기 덮개. 앱 전체 화면 위에 올린다 (`app.dart`).
///
/// - 1초마다 [GameState.tickPlay]로 논 시간을 세고, 앱이 뒤로 가면 멈춘다.
/// - 이어서 오래 놀면 20초 동안 "잠깐 쉬어요" (친구 + 줄어드는 고리), 끝나면 저절로 사라진다.
/// - 하루 놀이 시간이 다 되면 "오늘은 여기까지!". 부모 확인을 통과하면 15분 더,
///   또는 (아이가 둘 이상이면) 다른 아이로 바꾸기.
/// - 눈 지킴이 경고가 끝나지 않으면(아이가 떠남·너무 오래) 카메라를 끄고 "쉬어 가기":
///   눈 쉬기 화면을 그대로 쓰고, 화면을 한 번 누르면 돌아온다 (부모 확인 없음).
class PlayGuardOverlay extends StatefulWidget {
  const PlayGuardOverlay({super.key});

  static const tick = Duration(seconds: 1);

  @override
  State<PlayGuardOverlay> createState() => _PlayGuardOverlayState();
}

class _PlayGuardOverlayState extends State<PlayGuardOverlay>
    with WidgetsBindingObserver {
  Timer? _timer;
  GameState? _state;
  PlayBlock _shown = PlayBlock.none;
  _LimitStep _step = _LimitStep.card;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(PlayGuardOverlay.tick, (_) => _state?.tickPlay());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = AppScope.read(context);
    if (!identical(s, _state)) {
      _state?.removeListener(_changed);
      _state = s..addListener(_changed);
      _shown = s.playBlock;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _state?.removeListener(_changed);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    final state = _state;
    if (state == null) return;
    switch (s) {
      case AppLifecycleState.resumed:
        state.resumePlay();
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        state.pausePlay();
      case AppLifecycleState.inactive:
        break;
    }
  }

  void _changed() {
    final state = _state!;
    final b = state.playBlock;
    if (b == _shown) return;
    final was = _shown;
    setState(() {
      _shown = b;
      if (b != PlayBlock.limit) _step = _LimitStep.card;
    });
    switch (b) {
      case PlayBlock.limit:
        state.audio.say(L10n.current.play_limitSay);
      case PlayBlock.eyeBreak:
      case PlayBlock.eyeRest:
        if (was != PlayBlock.eyeBreak && was != PlayBlock.eyeRest) {
          state.audio.say(L10n.current.play_breakSay);
        }
      case PlayBlock.none:
        if (was == PlayBlock.eyeBreak || was == PlayBlock.eyeRest) {
          state.audio.say(L10n.current.play_restedSay);
        } else if (was == PlayBlock.limit) {
          state.audio.say(L10n.current.play_moreSay);
        }
    }
  }

  void _go(_LimitStep step) => setState(() => _step = step);

  Widget _limit(GameState state) {
    switch (_step) {
      case _LimitStep.card:
        return PlayLimitCard(
          onParent: () => _go(_LimitStep.more),
          onChange: state.hasSiblings ? () => _go(_LimitStep.change) : null,
        );
      case _LimitStep.more:
      case _LimitStep.change:
        return Material(
          color: PlayLimitCard.background,
          child: ParentalGate(
            onResult: (ok) {
              if (!ok) {
                _go(_LimitStep.card);
              } else if (_step == _LimitStep.more) {
                state.extendPlay();
              } else {
                _go(_LimitStep.pick);
                state.audio.say(L10n.current.zodiac_askSay);
              }
            },
          ),
        );
      case _LimitStep.pick:
        return Material(
          color: PlayLimitCard.background,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: ChildPicker(
                onBack: () => _go(_LimitStep.card),
                onPick: (c) => c.id == state.currentChild
                    ? _go(_LimitStep.card)
                    : state.switchChild(c.id),
              ),
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = _shown;
    return IgnorePointer(
      ignoring: b == PlayBlock.none,
      child: AnimatedOpacity(
        opacity: b == PlayBlock.none ? 0 : 1,
        duration: const Duration(milliseconds: 250),
        child: switch (b) {
          PlayBlock.none => const SizedBox.expand(),
          PlayBlock.eyeBreak => EyeBreakCard(play: _state!.play),
          PlayBlock.eyeRest => EyeBreakCard(onWake: _state!.wakeFromEyeRest),
          PlayBlock.limit => _limit(_state!),
        },
      ),
    );
  }
}

/// "오늘은 여기까지!" 덮개에서 지금 보이는 것. [more]·[change]는 부모 확인 판.
enum _LimitStep { card, more, change, pick }

/// "오늘은 여기까지!" 덮개
class PlayLimitCard extends StatelessWidget {
  const PlayLimitCard({super.key, required this.onParent, this.onChange});
  final VoidCallback onParent;

  /// 부모님: 다른 아이로 바꾸기 (아이가 한 명이면 없음)
  final VoidCallback? onChange;

  static const background = Color(0xFFEDE7FA);

  Widget _parentButton(String label, VoidCallback onTap) => FitBox(
    child: AppPillButton(
      height: 60,
      onTap: onTap,
      semanticLabel: label,
      child: Text(
        label,
        style: const TextStyle(
          fontSize: TextSizes.button,
          color: Palette.textSoft,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Expanded(
                flex: 4,
                child: LayoutBuilder(
                  builder: (context, c) {
                    final size = min(
                      c.maxHeight / 1.25,
                      c.maxWidth * .9,
                    ).clamp(70.0, 260.0);
                    return Center(
                      child: SizedBox(
                        width: size * 1.1,
                        height: size * 1.2,
                        child: Stack(
                          alignment: Alignment.bottomCenter,
                          children: [
                            CharacterView(
                              equipped: AppScope.of(context).equipped,
                              size: size,
                            ),
                            Positioned(
                              top: 0,
                              right: 0,
                              child: SizedBox.square(
                                dimension: size * .34,
                                child: const CustomPaint(
                                  painter: MoonPainter(),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              Expanded(
                flex: 6,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FitBox(
                      child: Text(
                        context.l10n.play_limitTitle,
                        style: const TextStyle(
                          fontSize: 48,
                          color: Palette.text,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    FitBox(
                      child: Text(
                        context.l10n.play_limitSub,
                        style: const TextStyle(
                          fontSize: TextSizes.heading,
                          color: Palette.textSoft,
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    _parentButton(context.l10n.play_parentMore, onParent),
                    if (onChange != null) ...[
                      const SizedBox(height: Gaps.lg),
                      _parentButton(context.l10n.children_change, onChange!),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "잠깐 쉬어요" 덮개 (눈 쉬기, 2027-01-02 사용자 결정 시안 A): 크림색 언덕 위에 지금 친구가 서 있고
/// 하트·별이 살랑살랑 떠 있다. 오른쪽에 "쉬는 시간" 이름표, 제목, "기지개 쭉~ 펴요", 남은 시간 고리.
/// 눈 지킴이 경고(연하늘, 느낌표, 부모님 버튼)와 헷갈리지 않게 느낌표·부모님 버튼이 없다. 20초 뒤 저절로 사라진다.
///
/// [onWake]를 주면 "쉬어 가기" (눈 지킴이 경고가 끝나지 않아 카메라를 끈 때): 고리 대신
/// 누르는 손 그림을 보여 주고, 화면 어디든 한 번 누르면 [onWake]. 막 뜬 순간(1초)의 터치는 무시한다
/// (경고 화면을 두드리던 손가락에 바로 닫히지 않게).
class EyeBreakCard extends StatefulWidget {
  const EyeBreakCard({super.key, this.play, this.onWake})
    : assert((play == null) != (onWake == null));
  final PlayClock? play;
  final VoidCallback? onWake;

  /// 쉬어 가기 화면이 뜬 뒤 이만큼은 터치를 받지 않는다
  static const wakeDelay = Duration(seconds: 1);

  /// 크림색 바탕
  static const background = Color(0xFFFFF4DF);

  @override
  State<EyeBreakCard> createState() => _EyeBreakCardState();
}

class _EyeBreakCardState extends State<EyeBreakCard> {
  // 남은 시간 고리는 1초에 한 번만 다시 그린다
  Timer? _tick, _ready;

  // 하트·별 떠다니기: 밑 화면의 공용 시계는 멈춰 있으므로 덮개 전용 시계([SlowClock.cover])로 움직이고,
  // 쉬는 시간(20초)만큼만 움직인 뒤 멈춘다 (사양 원칙 8: 계속 돌지 않는다)
  final _float = ValueNotifier<double>(0);
  int _ticks = 0;
  bool _listening = false;

  @override
  void initState() {
    super.initState();
    if (widget.onWake != null) {
      _ready = Timer(EyeBreakCard.wakeDelay, () => _ready = null);
    }
    if (widget.play != null) {
      _tick = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
    SlowClock.cover.addListener(_onClock);
    _listening = true;
  }

  void _onClock() {
    final ms = ++_ticks * SlowClock.interval.inMilliseconds;
    if (ms >= SafetyRules.breakLength.inMilliseconds) {
      _stopFloat();
      return;
    }
    _float.value = ms / 1000;
  }

  void _stopFloat() {
    if (!_listening) return;
    SlowClock.cover.removeListener(_onClock);
    _listening = false;
  }

  @override
  void dispose() {
    _tick?.cancel();
    _ready?.cancel();
    _stopFloat();
    _float.dispose();
    super.dispose();
  }

  void _tap() {
    if (_ready != null) return; // 막 떴다
    widget.onWake?.call();
  }

  @override
  Widget build(BuildContext context) {
    final card = _card();
    if (widget.onWake == null) return card;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _tap,
      child: Semantics(
        button: true,
        label: context.l10n.play_tapToPlay,
        child: card,
      ),
    );
  }

  Widget _friend() => LayoutBuilder(
    builder: (context, c) {
      final size = min(c.maxHeight / 1.15, c.maxWidth * .78).clamp(70.0, 250.0);
      return Align(
        alignment: const Alignment(0, .55),
        child: SizedBox(
          width: size * 1.5,
          height: size * 1.1,
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              Positioned.fill(
                child: CustomPaint(painter: RestFloatiesPainter(_float)),
              ),
              CharacterView(
                equipped: AppScope.of(context).equipped,
                size: size,
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget _ring(PlayClock play) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 170, maxHeight: 170),
    child: AspectRatio(
      aspectRatio: 1,
      child: Builder(
        builder: (context) {
          final left = play.breakLeft ?? Duration.zero;
          final f =
              left.inMilliseconds / SafetyRules.breakLength.inMilliseconds;
          return CustomPaint(
            painter: ShrinkingRingPainter(f.clamp(0.0, 1.0)),
            child: Center(
              child: FitBox(
                child: Text(
                  '${(left.inMilliseconds / 1000).ceil()}',
                  style: const TextStyle(fontSize: 52, color: Palette.text),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );

  Widget _card() {
    final play = widget.play;
    return Material(
      color: EyeBreakCard.background,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const CustomPaint(painter: RestBackdropPainter()),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(Gaps.lg),
              child: Row(
                children: [
                  Expanded(flex: 5, child: _friend()),
                  const SizedBox(width: Gaps.lg),
                  Expanded(
                    flex: 5,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const _BreakTag(),
                        const SizedBox(height: Gaps.sm),
                        FitBox(
                          child: Text(
                            context.l10n.play_breakTitle,
                            style: const TextStyle(
                              fontSize: 40,
                              color: Palette.text,
                            ),
                          ),
                        ),
                        const SizedBox(height: Gaps.xs),
                        FitBox(
                          child: Text(
                            context.l10n.play_breakSub,
                            style: const TextStyle(
                              fontSize: TextSizes.button,
                              color: Palette.textSoft,
                            ),
                          ),
                        ),
                        const SizedBox(height: Gaps.md),
                        Flexible(
                          child: play == null
                              ? const _TapToPlay()
                              : _ring(play),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "쉬는 시간" 이름표 (흰 알약 + 작은 하트)
class _BreakTag extends StatelessWidget {
  const _BreakTag();

  @override
  Widget build(BuildContext context) => FitBox(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.favorite_rounded, size: 18, color: Palette.pink),
          const SizedBox(width: 6),
          Text(
            context.l10n.play_breakTag,
            style: const TextStyle(
              fontSize: TextSizes.small,
              color: Palette.textSoft,
            ),
          ),
        ],
      ),
    ),
  );
}

/// 쉬어 가기: "다 쉬었으면 눌러요" (누르는 손)
class _TapToPlay extends StatelessWidget {
  const _TapToPlay();

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Flexible(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 130, maxHeight: 130),
          child: AspectRatio(
            aspectRatio: 1,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                color: Palette.mint,
                shape: BoxShape.circle,
              ),
              child: LayoutBuilder(
                builder: (context, c) => Icon(
                  Icons.touch_app_rounded,
                  size: c.maxWidth * .6,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 10),
      FitBox(
        child: Text(
          context.l10n.play_restDone,
          style: const TextStyle(fontSize: 24, color: Palette.textSoft),
        ),
      ),
    ],
  );
}

/// 남은 시간만큼 남는 고리 (12시 방향부터 시계 방향)
class ShrinkingRingPainter extends CustomPainter {
  const ShrinkingRingPainter(this.fraction);
  final double fraction;

  @override
  void paint(Canvas c, Size s) {
    final r = min(s.width, s.height) / 2;
    final stroke = r * .2;
    final o = Offset(s.width / 2, s.height / 2);
    final rect = Rect.fromCircle(center: o, radius: r - stroke / 2);
    c.drawCircle(o, r - stroke, Paint()..color = AppColors.card);
    c.drawCircle(
      o,
      r - stroke / 2,
      Paint()
        ..color = Palette.panelEdge
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (fraction <= 0) return;
    c.drawArc(
      rect,
      -pi / 2,
      2 * pi * fraction,
      false,
      Paint()
        ..color = Palette.mint
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke,
    );
  }

  @override
  bool shouldRepaint(ShrinkingRingPainter old) => old.fraction != fraction;
}

/// "잠깐 쉬어요" 바탕: 왼쪽 위 해, 왼쪽 아래 초록 언덕 (크림색 위)
class RestBackdropPainter extends CustomPainter {
  const RestBackdropPainter();

  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    // 해 (왼쪽 위 모서리에 반쯤 걸친 동그라미)
    c.drawCircle(
      Offset(w * .03, h * .06),
      h * .26,
      Paint()..color = const Color(0xFFFFE08A),
    );
    // 언덕: 왼쪽 아래를 덮는 낮은 타원
    c.drawOval(
      Rect.fromCenter(
        center: Offset(w * .26, h * 1.12),
        width: w * .95,
        height: h * .62,
      ),
      Paint()..color = Palette.grass,
    );
  }

  @override
  bool shouldRepaint(RestBackdropPainter old) => false;
}

/// 친구 둘레에 살랑살랑 떠 있는 하트·별 ([t] = 흐른 초)
class RestFloatiesPainter extends CustomPainter {
  RestFloatiesPainter(this.t) : super(repaint: t);
  final ValueListenable<double> t;

  // (x, y, 크기, 하트?, 위상): 칸 크기에 대한 비율
  static const _items = [
    (.2, .16, .055, true, 0.0),
    (.84, .08, .045, true, 1.7),
    (.08, .62, .05, false, .9),
    (.92, .56, .045, false, 2.6),
  ];

  @override
  void paint(Canvas c, Size s) {
    final sec = t.value;
    final u = min(s.width, s.height);
    for (final (x, y, k, heart, ph) in _items) {
      final dy = sin(sec * 1.6 + ph) * u * .025;
      final o = Offset(s.width * x, s.height * y + dy);
      final r = u * k;
      if (heart) {
        _heart(c, o, r);
      } else {
        _star(c, o, r);
      }
    }
  }

  static void _heart(Canvas c, Offset o, double r) {
    final p = Path()
      ..moveTo(o.dx, o.dy + r)
      ..cubicTo(
        o.dx - r * 1.6,
        o.dy,
        o.dx - r * .9,
        o.dy - r * 1.2,
        o.dx,
        o.dy - r * .45,
      )
      ..cubicTo(
        o.dx + r * .9,
        o.dy - r * 1.2,
        o.dx + r * 1.6,
        o.dy,
        o.dx,
        o.dy + r,
      )
      ..close();
    c.drawPath(p, Paint()..color = Palette.pink);
  }

  static void _star(Canvas c, Offset o, double r) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final a = -pi / 2 + i * pi / 5;
      final rr = i.isEven ? r : r * .45;
      final q = o + Offset(cos(a) * rr, sin(a) * rr);
      i == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
    }
    p.close();
    c.drawPath(p, Paint()..color = Palette.coin);
  }

  @override
  bool shouldRepaint(RestFloatiesPainter old) => old.t != t;
}

/// 초승달과 별 (잘 시간)
class MoonPainter extends CustomPainter {
  const MoonPainter();

  @override
  void paint(Canvas c, Size s) {
    final r = s.width * .36;
    final o = Offset(s.width * .5, s.height * .5);
    final moon = Path()..addOval(Rect.fromCircle(center: o, radius: r));
    final bite = Path()
      ..addOval(
        Rect.fromCircle(center: o + Offset(r * .55, -r * .3), radius: r * .85),
      );
    c.drawPath(
      Path.combine(PathOperation.difference, moon, bite),
      Paint()..color = Palette.yellow,
    );
    final star = Paint()..color = Palette.coin;
    for (final (x, y, k) in const [(.85, .2, .07), (.9, .75, .05)]) {
      c.drawCircle(Offset(s.width * x, s.height * y), s.width * k, star);
    }
  }

  @override
  bool shouldRepaint(MoonPainter old) => false;
}
