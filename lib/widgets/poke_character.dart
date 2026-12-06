import 'dart:math';

import 'package:flutter/material.dart';

import '../character/zodiac.dart';
import '../core/slow_clock.dart';
import '../l10n/l10n.dart';
import 'common.dart';
import 'live_transform.dart';

/// 캐릭터를 콕 눌렀을 때 하는 짧은 몸짓
enum PokeMotion {
  /// 폴짝 뛰기
  hop,

  /// 좌우로 흔들기
  wiggle,

  /// 몸을 쭉 늘렸다 줄이기
  stretch,
}

/// 캐릭터 그림을 감싸서, 누르면 한 번 짧게 움직이고 귀여운 소리를 낸다.
///
/// - 누를 때마다 [PokeMotion]이 폴짝 → 흔들 → 쭉 순서로 번갈아 나온다.
/// - 약 0.8초 동안 한 번만 움직이고 멈춘다 (계속 도는 움직임 없음).
///   움직임은 공용 20fps 시계([SlowClock])의 박자로만 그린다.
/// - 누를 때마다 `poke.wav`를 내고, 두 번에 한 번은 그 동물의 소리("어흥!" ↔ "어흥 어흥!")를 번갈아 낸다
///   (자꾸 눌러도 말이 쏟아지지 않게 두 번에 한 번만).
/// - 꾹 누르면(길게 누르기) 이름을 알려 준다: "나는 호랑이야!" (처음 만날 때 친구 고르기에서 하는 말과 같다).
/// - 터치 칸은 감싼 그림 전체이고, 그림이 작아도 [minTouch] 이상으로 잡는다.
///   몸짓은 그림만 움직이고 터치 칸은 그대로라서 옆 버튼과 겹치지 않는다.
/// - 그림 코드(CharacterView)는 건드리지 않는다.
class PokeCharacter extends StatefulWidget {
  const PokeCharacter({
    super.key,
    required this.child,
    this.semanticLabel,
    this.zodiac,
    this.onPoke,
    this.talk = true,
  });

  /// 캐릭터 그림 (보통 CharacterView)
  final Widget child;
  final String? semanticLabel;

  /// 소리와 "나는 ○○야!"에 쓸 동물 (없으면 지금 고른 동물)
  final Zodiac? zodiac;

  /// 누를 때 더 할 일 (없어도 된다)
  final VoidCallback? onPoke;

  /// false면 동물 소리·이름 말은 하지 않고 poke.wav만 낸다
  final bool talk;

  /// 한 번 움직이는 시간
  static const duration = Duration(milliseconds: 800);

  /// 가장 작은 터치 칸 (사양: 60px 이상)
  static const minTouch = 60.0;

  /// [n]번째(0부터) 누름의 몸짓
  static PokeMotion motionFor(int n) =>
      PokeMotion.values[n % PokeMotion.values.length];

  /// [n]번째(0부터) 누름에 내는 동물 소리. 두 번에 한 번만 내고(null이면 poke.wav만),
  /// 낼 때는 그 동물의 소리 두 가지를 번갈아 낸다: 어흥! → 어흥 어흥! → 어흥! …
  static String? lineFor(int n, Zodiac zodiac) {
    if (n.isOdd) return null;
    final sounds = zodiac.sounds;
    return sounds[(n ~/ 2) % sounds.length];
  }

  /// 꾹 눌렀을 때 하는 말: 이름 소개 "나는 호랑이야!"
  static String longPressLine(Zodiac zodiac) => zodiac.hello;

  @override
  State<PokeCharacter> createState() => PokeCharacterState();
}

class PokeCharacterState extends State<PokeCharacter> {
  static final int _totalTicks =
      PokeCharacter.duration.inMilliseconds ~/
      SlowClock.interval.inMilliseconds;

  int _count = 0;
  PokeMotion _motion = PokeMotion.hop;

  /// 움직임이 시작된 뒤 지난 시계 박자 수 (-1이면 멈춰 있다)
  int _tick = -1;
  bool _listening = false;

  /// 지금 움직이는 중인지 (테스트 확인용)
  bool get moving => _tick >= 0;

  /// 지금(또는 마지막) 몸짓 (테스트 확인용)
  PokeMotion get motion => _motion;

  /// 지금까지 누른 횟수 (테스트 확인용)
  int get pokes => _count;

  void _listen(bool on) {
    if (on == _listening) return;
    _listening = on;
    on
        ? SlowClock.instance.addListener(_onClock)
        : SlowClock.instance.removeListener(_onClock);
  }

  /// 시계 박자마다 알린다. 위젯을 다시 만들지 않고 [LiveTransform]만 다시 그린다
  /// (홈처럼 LayoutBuilder 안에서 setState를 하면 화면 전체를 다시 배치하고 그린다).
  final _moved = ValueNotifier<int>(0);

  void _onClock() {
    if (!mounted) return;
    _tick++;
    if (_tick >= _totalTicks) {
      _tick = -1;
      _listen(false);
    }
    _moved.value++;
  }

  void _poke() {
    final state = AppScope.read(context);
    final n = _count++;
    state.audio.playPoke();
    if (widget.talk) {
      final line = PokeCharacter.lineFor(n, widget.zodiac ?? state.zodiac);
      if (line != null) state.audio.say(line);
    }
    widget.onPoke?.call();
    _move(PokeCharacter.motionFor(n));
  }

  /// 꾹 누르면 폴짝 뛰며 이름을 알려 준다 (누른 횟수·소리 차례는 그대로)
  void _introduce() {
    final state = AppScope.read(context);
    state.audio.playPoke();
    if (widget.talk) {
      state.audio.say(
        PokeCharacter.longPressLine(widget.zodiac ?? state.zodiac),
      );
    }
    widget.onPoke?.call();
    _move(PokeMotion.hop);
  }

  void _move(PokeMotion m) {
    final calm = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _motion = m;
    if (calm) return;
    _tick = 0;
    _listen(true);
    _moved.value++;
  }

  @override
  void dispose() {
    _listen(false);
    _moved.dispose();
    super.dispose();
  }

  /// 지금 박자의 몸짓 변환 (멈춰 있으면 null)
  Matrix4? _transform(Size size) {
    if (!moving) return null;
    final t = _tick / _totalTicks;
    return Matrix4.translationValues(0, -liftFor(_motion, t) * size.height, 0)
      ..multiply(
        transformAround(size, Alignment.bottomCenter, transformFor(_motion, t)),
      );
  }

  /// 0..1 진행에서 위로 뛰는 높이 (그림 높이에 대한 비율, 폴짝 뛰기만)
  static double liftFor(PokeMotion m, double t) =>
      m == PokeMotion.hop ? .16 * sin(pi * t) : 0;

  /// 0..1 진행에 맞는 몸짓 변환 (그림 아래 가운데를 기준으로)
  static Matrix4 transformFor(PokeMotion m, double t) {
    switch (m) {
      case PokeMotion.hop:
        // 뛰기 전·내려앉을 때 살짝 눌린다
        final squash = t < .15
            ? 1 - .08 * sin(pi * t / .15)
            : (t > .85 ? 1 - .08 * sin(pi * (t - .85) / .15) : 1.0);
        return Matrix4.diagonal3Values(1 / squash, squash, 1);
      case PokeMotion.wiggle:
        // 좌우로 두 번 흔들고 점점 잦아든다
        return Matrix4.rotationZ(sin(t * 4 * pi) * .16 * (1 - t));
      case PokeMotion.stretch:
        // 위로 쭉 늘었다가 납작하게 줄어든 뒤 제자리
        final sy = 1 + .2 * sin(2 * pi * t) * (1 - .4 * t);
        return Matrix4.diagonal3Values(1 / sqrt(sy), sy, 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.semanticLabel ?? context.l10n.poke_friend,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _poke,
        onLongPress: _introduce,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: PokeCharacter.minTouch,
            minHeight: PokeCharacter.minTouch,
          ),
          child: Align(
            widthFactor: 1,
            heightFactor: 1,
            // 몸짓은 그리기만 옮긴다 (위젯 트리는 그대로라 캐릭터 상태가 새로 만들어지지 않는다)
            // 이 칸만 다시 그린다 (RepaintBoundary)
            child: RepaintBoundary(
              child: LiveTransform(
                listenable: _moved,
                transform: _transform,
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
