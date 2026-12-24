import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../core/palette.dart';
import '../core/paper.dart';
import '../core/slow_clock.dart';
import '../l10n/l10n.dart';
import '../services/audio_service.dart';
import '../services/game_state.dart';
import 'button_voice.dart';
import 'rotate_phone.dart';

/// 앱 어디서나 GameState를 꺼내 쓰기 위한 범위 위젯
class AppScope extends InheritedNotifier<GameState> {
  const AppScope({super.key, required GameState state, required super.child})
    : super(notifier: state);

  static GameState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  static GameState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// 앱 밖(테스트에서 위젯 하나만 띄운 때 등)이면 null
  static GameState? maybeRead(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()?.notifier;
}

/// 부드러운 화면 전환 (짧은 페이드)
Route<T> softRoute<T>(Widget page) => PageRouteBuilder<T>(
  transitionDuration: const Duration(milliseconds: 260),
  reverseTransitionDuration: const Duration(milliseconds: 200),
  pageBuilder: (_, _, _) => page,
  transitionsBuilder: (_, a, _, child) => FadeTransition(
    opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
    child: child,
  ),
);

/// 길게 누르기 시간. 3세 손가락 기준으로 기본 길게 누르기(500ms)보다 조금 짧게 시작한다.
/// 놀이터 그림·홈 "또 하기"를 이만큼 누르고 있으면 들어가지 않고 놀이 이름을 말해 준다.
abstract final class LongPress {
  static const sayName = Duration(milliseconds: 400);
}

/// 누르면 살짝 눌리는 버튼. 탭 효과음 포함. 최소 72dp.
/// [speak]가 있으면 누를 때 그 이름을 말한다 (녹음이 없는 말은 기기 음성으로).
/// [onLongPress]가 있으면 [LongPress.sayName]만큼 누르고 있을 때 그것을 부르고, 짧은 누르기
/// ([onTap])는 일어나지 않는다.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    required this.onTap,
    this.sound = Sfx.tap,
    this.semanticLabel,
    this.enabled = true,
    this.speak,
    this.onLongPress,
    this.holdIsTap = false,
  });

  final Widget child;
  final VoidCallback? onTap;

  /// true면 길게 누르기를 따로 받지 않는다: 오래 누르고 있다가 떼도 짧은 누르기([onTap])로 처리한다.
  /// 쪽 넘기기 화살표처럼 "누르면 반드시 그 일이 일어나야 하는" 버튼에 쓴다
  /// (아이는 천천히 누르는 일이 많아서, 길게 누르기가 이기면 말만 하고 넘어가지 않았다).
  final bool holdIsTap;

  /// 누르는 동안 손가락이 이만큼(px)까지 움직여도 짧은 누르기로 받는다 (기본 18px의 두 배)
  static const slop = 36.0;

  /// 길게 누르기 ([LongPress.sayName]). 효과음 없이 이것만 부른다.
  /// 없으면 [ButtonVoice]에 있는 버튼 이름을 말한다.
  final VoidCallback? onLongPress;
  final Sfx? sound;
  final String? semanticLabel;
  final bool enabled;

  /// 누를 때 말할 이름 (null이면 말하지 않는다)
  final String? speak;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  Widget _button(BuildContext context) {
    final active = widget.enabled && widget.onTap != null;
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      enabled: active,
      // 아이 손가락은 누르는 동안 조금 미끄러진다. 기본(18px)보다 넉넉히([Pressable.slop])
      // 움직여도 짧은 누르기로 받는다 (아이 화면에는 옆으로 밀기·스크롤이 없다).
      // 탭은 손을 떼는 순간 바로 처리하고, 효과음·이름 말하기는 기다리지 않는다.
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: {
          TapGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                () => TapGestureRecognizer(
                  preAcceptSlopTolerance: Pressable.slop,
                  postAcceptSlopTolerance: Pressable.slop,
                ),
                (r) => r
                  ..onTapDown = active
                      ? (_) => setState(() => _down = true)
                      : null
                  ..onTapCancel = (() => setState(() => _down = false))
                  ..onTapUp = active
                      ? (_) => setState(() => _down = false)
                      : null
                  ..onTap = active
                      ? () {
                          final audio = AppScope.read(context).audio;
                          if (widget.sound != null) audio.play(widget.sound!);
                          if (widget.speak != null) audio.say(widget.speak!);
                          widget.onTap!();
                        }
                      : null,
              ),
        },
        child: PressDown(down: _down, child: widget.child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final button = _button(context);
    // 글자를 못 읽는 아이: 꾹 누르면 버튼 이름을 말해 준다
    final name = ButtonVoice.of(widget.semanticLabel);
    final long =
        widget.onLongPress ??
        (name == null ? null : () => AppScope.read(context).audio.say(name));
    if (long == null || !widget.enabled || widget.holdIsTap) return button;
    // 길게 누르기가 이기면 짧은 누르기는 취소된다 (onTapCancel → 눌림 풀림)
    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: {
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer(duration: LongPress.sayName),
              (r) => r.onLongPress = long,
            ),
      },
      child: button,
    );
  }
}

/// 눌렸을 때 모든 버튼이 똑같이 반응하게: 윗면이 두께([Depth.press])만큼 아래로 가라앉고,
/// 아래 두께는 그만큼 줄어든다 (원래 두께 아랫선 밑으로 내려간 부분을 잘라 낸다).
/// [sink]가 false면(누르면 이름을 말하는 물건) 예전처럼 살짝 작아지며 조금만 내려간다.
class PressDown extends StatelessWidget {
  const PressDown({
    super.key,
    required this.down,
    required this.child,
    this.sink = true,
  });
  final bool down;
  final Widget child;
  final bool sink;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: down ? 1 : 0),
    duration: const Duration(milliseconds: 80),
    curve: Curves.easeOut,
    builder: (_, t, child) {
      if (!sink) {
        return Transform.translate(
          offset: Offset(0, 3 * t),
          child: Transform.scale(scale: 1 - .05 * t, child: child),
        );
      }
      final moved = Transform.translate(
        offset: Offset(0, Depth.press * t),
        child: child,
      );
      return t == 0
          ? moved
          : ClipRect(clipper: const _BelowEdgeClipper(), child: moved);
    },
    child: child,
  );
}

/// 단추 칸 아래로 두께([Depth.edge])까지만 보이게 자른다 (옆·위는 넉넉히 둔다: 빛나는 테두리 등)
class _BelowEdgeClipper extends CustomClipper<Rect> {
  const _BelowEdgeClipper();

  @override
  Rect getClip(Size s) =>
      Rect.fromLTRB(-200, -200, s.width + 200, s.height + Depth.edge);

  @override
  bool shouldReclip(_BelowEdgeClipper old) => false;
}

/// 놀이 화면의 물건(세는 물건, 견본 그림)을 누르면 이름을 말해 준다. (사양 UI 원칙 1)
/// 정답 보기 칸에는 쓰지 않는다 — 보기를 누르는 것은 답을 고르는 동작이다.
/// 효과음 없이 살짝 작아지기만 하고, [enabled]가 false면(같이 세는 중 등) 아무 일도 하지 않는다.
/// 버튼이 아니라 덤으로 듣는 것이라 물건 크기 그대로 둔다 (많이 섞인 단계에서는 물건이 작다).
class SayName extends StatefulWidget {
  const SayName({
    super.key,
    required this.name,
    required this.child,
    this.enabled = true,
    this.semanticLabel,
  });

  /// 말할 이름 (녹음 조각에 있는 문장, 예: "사과!")
  final String name;
  final Widget child;
  final bool enabled;

  /// 화면 읽기용 이름 (없으면 [name])
  final String? semanticLabel;

  @override
  State<SayName> createState() => _SayNameState();
}

class _SayNameState extends State<SayName> {
  bool _down = false;

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.semanticLabel ?? widget.name,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.enabled ? (_) => setState(() => _down = true) : null,
      onTapUp: widget.enabled ? (_) => setState(() => _down = false) : null,
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.enabled
          ? () => AppScope.read(context).audio.say(widget.name)
          : null,
      child: PressDown(down: _down, sink: false, child: widget.child),
    ),
  );
}

/// 흰 색종이 둥근 카드 패널
class CreamCard extends StatelessWidget {
  const CreamCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color = Palette.panel,
    this.radius = Radii.xl,
  });

  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      boxShadow: Depth.raised(Palette.panelEdge, depth: 5),
    ),
    // 테두리는 위에 덧그린다 (안쪽 자리를 줄이지 않게)
    foregroundDecoration: BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: Palette.panelLine, width: 2.5),
    ),
    child: child,
  );
}

/// 둥근 알약형 버튼 (아래쪽 두께감)
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.child,
    required this.onTap,
    this.color = Colors.white,
    this.edge = Palette.panelEdge,
    this.height = 76,
    this.width,
    this.sound = Sfx.tap,
    this.semanticLabel,
    this.enabled = true,
    this.glow = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 22),
    this.radius,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  /// 모서리 반경 (없으면 알약 모양: 높이의 절반)
  final double? radius;
  final VoidCallback? onTap;
  final Color color;
  final Color edge;
  final double height;
  final double? width;
  final Sfx? sound;
  final String? semanticLabel;
  final bool enabled;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      sound: sound,
      enabled: enabled,
      semanticLabel: semanticLabel,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        width: width,
        height: height,
        alignment: width != null ? Alignment.center : null,
        padding: padding,
        decoration: Raised.box(
          color,
          radius: radius ?? height / 2,
          edge: edge == Palette.panelEdge ? null : edge,
          line: glow ? Palette.yellowDeep : null,
          lineWidth: glow ? 5 : Raised.line,
          extra: [
            if (glow)
              const BoxShadow(color: Color(0x99FFD45C), spreadRadius: 7),
          ],
        ),
        child: width != null ? child : Align(widthFactor: 1, child: child),
      ),
    );
  }
}

/// 동그란 아이콘 버튼 (일시정지, 뒤로 등)
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 72,
    this.label,
    this.color = Palette.panel,
    this.speakLabel = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final String? label;
  final Color color;

  /// 누르면 [label]을 말한다
  final bool speakLabel;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    semanticLabel: label,
    speak: speakLabel ? label : null,
    child: Container(
      width: size,
      height: size,
      decoration: Raised.box(color, shape: BoxShape.circle),
      child: Icon(
        icon,
        size: size * .48,
        color: color == Palette.panel ? Palette.text : Colors.white,
        shadows: color == Palette.panel
            ? null
            : [Shadow(color: Raised.lineOf(color), offset: const Offset(0, 1.5))],
      ),
    ),
  );
}

/// 코인 그림 (새싹 무늬 금화)
class CoinIcon extends StatelessWidget {
  const CoinIcon({super.key, this.size = 36});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _CoinPainter()),
  );
}

class _CoinPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final r = s.width / 2;
    final o = Offset(r, r);
    c.drawCircle(o, r, Paint()..color = Palette.coinDeep);
    c.drawCircle(o, r * .86, Paint()..color = Palette.coin);
    c.drawCircle(o, r * .66, Paint()..color = const Color(0xFFF7C65A));
    final deep = Paint()..color = Palette.coinDeep;
    final stem = Paint()
      ..color = Palette.coinDeep
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .13
      ..strokeCap = StrokeCap.round;
    // 새싹: 줄기 + 동그란 잎 두 장
    c.drawLine(o + Offset(0, r * .42), o + Offset(0, -r * .05), stem);
    c.save();
    c.translate(o.dx - r * .2, o.dy - r * .16);
    c.rotate(-.5);
    c.drawOval(
      Rect.fromCenter(center: Offset.zero, width: r * .42, height: r * .24),
      deep,
    );
    c.restore();
    c.save();
    c.translate(o.dx + r * .2, o.dy - r * .2);
    c.rotate(.5);
    c.drawOval(
      Rect.fromCenter(center: Offset.zero, width: r * .42, height: r * .24),
      deep,
    );
    c.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class StarIcon extends StatelessWidget {
  const StarIcon({super.key, this.size = 34, this.color = Palette.yellow});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _StarPainter(color)),
  );
}

class _StarPainter extends CustomPainter {
  _StarPainter(this.color);
  final Color color;

  @override
  void paint(Canvas c, Size s) {
    final r = s.width / 2;
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final a = -pi / 2 + i * pi / 5;
      final rr = i.isEven ? r : r * .5;
      final pt = Offset(r + cos(a) * rr * .9, r * 1.06 + sin(a) * rr * .9);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    p.close();
    // 모서리를 둥글린 별 + 오른쪽 아래 진한 면
    final round = Paint()
      ..color = Depth.edgeOf(color)
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .2
      ..strokeJoin = StrokeJoin.round;
    c.drawPath(p, round);
    c.drawPath(p, paper(Depth.edgeOf(color)));
    final up = p.shift(Offset(-r * .04, -r * .08));
    c.drawPath(up, round..color = color);
    c.drawPath(up, paper(color));
  }

  @override
  bool shouldRepaint(_StarPainter old) => old.color != color;
}

/// 상단 상태 칩(코인·별·발자국·화면 이름)의 공통 모양: 흰 종이 알약 + 얇은 두께
/// 시안3: 누르지 않는 정보라 납작하게 (얇은 하늘색 테두리, 두께는 아주 얇게)
BoxDecoration chipDecoration({Color color = Palette.panel}) =>
    Raised.info(color: color);

/// 화면 이름표 (놀이터, 숫자 놀이, 꾸미기 상점 …). 모든 화면에서 같은 모양.
class TitleChip extends StatelessWidget {
  const TitleChip(this.text, {super.key, this.height = 58});
  final String text;
  final double height;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    padding: const EdgeInsets.symmetric(horizontal: 22),
    alignment: Alignment.center,
    decoration: chipDecoration(),
    child: Text(
      text,
      maxLines: 1,
      style: const TextStyle(
        fontSize: TextSizes.heading,
        color: Palette.text,
        height: 1.1,
      ),
    ),
  );
}

/// 코인·별 개수 배지 (큰 숫자)
class CountBadge extends StatelessWidget {
  const CountBadge({
    super.key,
    required this.icon,
    required this.value,
    this.label,
  });

  final Widget icon;
  final int value;
  final String? label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label != null ? '$label $value' : null,
    child: Container(
      height: 58,
      padding: const EdgeInsets.fromLTRB(10, 6, 18, 6),
      decoration: chipDecoration(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          icon,
          const SizedBox(width: 8),
          TweenAnimationBuilder<double>(
            tween: Tween(end: value.toDouble()),
            duration: const Duration(milliseconds: 500),
            builder: (_, v, _) => Text(
              '${v.round()}',
              style: const TextStyle(
                fontSize: TextSizes.number,
                color: Palette.text,
                height: 1,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// 글자 없이 진행을 보여 주는 발자국 표시
class PawProgress extends StatelessWidget {
  const PawProgress({
    super.key,
    required this.total,
    required this.done,
    this.color = Palette.pink,
  });

  final int total;
  final int done;

  /// 지나온 발자국 색 (놀이마다 자기 색)
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.common_progress(total, done),
    child: Container(
      height: 58,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: chipDecoration(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < total; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: AnimatedScale(
                scale: i == done - 1 ? 1.15 : 1,
                duration: const Duration(milliseconds: 300),
                child: PawIcon(size: 30, filled: i < done, color: color),
              ),
            ),
        ],
      ),
    ),
  );
}

class PawIcon extends StatelessWidget {
  const PawIcon({
    super.key,
    this.size = 30,
    this.filled = true,
    this.color = Palette.pink,
  });
  final double size;
  final bool filled;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(
      painter: _PawPainter(filled ? color : const Color(0xFFCFDDED)),
    ),
  );
}

class _PawPainter extends CustomPainter {
  _PawPainter(this.color);
  final Color color;

  @override
  void paint(Canvas c, Size s) {
    final u = s.width / 30;
    final p = Paint()..color = color;
    c.drawOval(
      Rect.fromCenter(
        center: Offset(15 * u, 20 * u),
        width: 15 * u,
        height: 12 * u,
      ),
      p,
    );
    for (final o in const [
      Offset(6, 11),
      Offset(11.5, 6),
      Offset(18.5, 6),
      Offset(24, 11),
    ]) {
      c.drawCircle(Offset(o.dx * u, o.dy * u), 3.4 * u, p);
    }
  }

  @override
  bool shouldRepaint(_PawPainter old) => old.color != color;
}

/// 작은 화면에서 넘치지 않도록 내용을 줄여 맞추는 래퍼
class FitBox extends StatelessWidget {
  const FitBox({
    super.key,
    required this.child,
    this.alignment = Alignment.center,
  });
  final Widget child;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) =>
      FittedBox(fit: BoxFit.scaleDown, alignment: alignment, child: child);
}

/// 넓은 화면(태블릿·웹)에서 가운데에 폭을 제한
class PhoneWidth extends StatelessWidget {
  const PhoneWidth({super.key, required this.child, this.maxWidth = 560});
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}

/// 가로 화면용 기본 틀: 배경 장면 + 안전 영역 + 넓은 화면에서는 가운데 정렬
class LandscapePage extends StatelessWidget {
  const LandscapePage({
    super.key,
    required this.child,
    this.background,
    this.maxWidth = 1180,
    this.padding = const EdgeInsets.fromLTRB(16, 10, 16, 12),
  });

  final Widget child;
  final Widget? background;
  final double maxWidth;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Scaffold(
    resizeToAvoidBottomInset: false,
    body: Stack(
      children: [
        if (background != null) Positioned.fill(child: background!),
        SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Padding(padding: padding, child: child),
            ),
          ),
        ),
      ],
    ),
  );
}

/// 세로로 들고 있을 때(웹·큰 화면 Android 창) 지금 화면 위에 덮는 "가로로 돌려 주세요" 안내.
/// 세로로 선 휴대폰이 옆으로 눕는 그림([RotatePhonePainter])을 몇 번 보여 주고, 누운 모습으로 멈춘다.
/// 밑 화면의 공용 시계는 멈춰 있으므로 덮개 전용 시계([SlowClock.cover], 같은 20fps)로 움직인다.
class RotateHint extends StatefulWidget {
  const RotateHint({super.key});

  /// 한 바퀴(세로 → 눕기 → 해) 길이와 되풀이 수 (사양 원칙 8: 계속 돌지 않는다)
  static const periodMs = 2600;
  static const cycles = 4;

  @override
  State<RotateHint> createState() => _RotateHintState();
}

class _RotateHintState extends State<RotateHint> {
  int _ticks = 0;
  double _value = 0;
  bool _listening = false;

  @override
  void initState() {
    super.initState();
    SlowClock.cover.addListener(_onClock);
    _listening = true;
  }

  void _onClock() {
    if (!mounted) return;
    // 시계 한 번 = 50ms (공용 시계 박자로 센다)
    final ms = ++_ticks * SlowClock.interval.inMilliseconds;
    if (ms >= RotateHint.periodMs * RotateHint.cycles) {
      // 다 보여 줬으면 누워서 해가 뜬 모습으로 멈추고 시계에서 빠진다
      _stop();
      setState(() => _value = .99);
      return;
    }
    setState(() => _value = (ms % RotateHint.periodMs) / RotateHint.periodMs);
  }

  void _stop() {
    if (!_listening) return;
    SlowClock.cover.removeListener(_onClock);
    _listening = false;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  // MaterialApp.builder 안(Navigator 밖)이라 Material 이 없다 → 직접 깔아야 글자가 앱 글꼴(Jua)로,
  // 노란 밑줄 없이 나온다 (Android 16 큰 화면 세로 창에서도 보이는 화면).
  Widget build(BuildContext context) => Material(
    color: Palette.skyBottom,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: 190,
              child: CustomPaint(painter: RotatePhonePainter(_value)),
            ),
            const SizedBox(height: 20),
            Text(
              context.l10n.common_rotate,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 26, color: Palette.text),
            ),
          ],
        ),
      ),
    ),
  );
}

/// 화면이 열려 있는 동안 배경 음악을 튼다. 닫히면 아래 화면의 음악으로 돌아간다.
mixin ScreenMusic<T extends StatefulWidget> on State<T> {
  /// 이 화면의 곡 ('home', 'shop', 'spring' …)
  String get musicTrack;

  int _musicId = 0;
  late final AudioService _musicAudio = AppScope.read(context).audio;

  @override
  void initState() {
    super.initState();
    _musicId = _musicAudio.playMusic(musicTrack);
  }

  @override
  void dispose() {
    _musicAudio.stopMusic(_musicId);
    super.dispose();
  }
}
