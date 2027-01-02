import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/slow_clock.dart';

import '../data/item_catalog.dart';
import '../widgets/common.dart';
import '../widgets/live_transform.dart';
import 'animal_painter.dart';
import 'friend_art.dart';
import 'zodiac.dart';

/// 움직이는 캐릭터 (정면 그림 한 장, [FriendArt]). [cheer] 값이 바뀔 때마다 한 번 폴짝 뛰며 기뻐한다.
/// 친구는 옷을 입지 않는다 (2026-12-24 옷 상점 닫음): [equipped]는 받기만 하고 그리지 않는다.
/// 친구 전용 꾸미기([look]: 꾸민 모습·곁 소품)는 그린다.
class CharacterView extends StatefulWidget {
  const CharacterView({
    super.key,
    required this.equipped,
    this.cheer = 0,
    this.mood = CharMood.normal,
    this.size = 200,
    this.zodiac,
    this.look,
  });

  /// 그릴 동물 (없으면 지금 고른 동물)
  final Zodiac? zodiac;

  /// 친구 전용 꾸미기 (없으면 그 친구가 지금 입은 것, [GameState.lookOf]).
  /// 꾸민 모습은 친구와 함께 움직이고, 곁 소품은 발 옆 땅에 가만히 있다.
  final FriendLook? look;

  /// 부위별 장착 아이템 id (옷 상점을 닫아서 그리지 않는다. 부르는 쪽을 바꾸지 않으려고 남겨 둔다)
  final Map<ItemSlot, String> equipped;
  final int cheer;
  final CharMood mood;
  final double size;

  static Map<ItemSlot, Item> resolve(Map<ItemSlot, String> ids) => {
    for (final e in ids.entries)
      if (ItemCatalog.byId(e.value) != null) e.key: ItemCatalog.byId(e.value)!,
  };

  @override
  State<CharacterView> createState() => _CharacterViewState();
}

class _CharacterViewState extends State<CharacterView>
    with TickerProviderStateMixin {
  // 숨쉬기(살랑살랑)는 느린 움직임이라 공용 20fps 시계에 맞춘다.
  // 60fps 애니메이션을 계속 돌리면 화면 전체를 쉬지 않고 다시 그려서 기기가 뜨거워진다.
  //
  // 렉 줄이기: 숨쉬기는 setState로 위젯을 다시 만들지 않는다. 위젯을 다시 만들면 홈처럼
  // LayoutBuilder 안에 있는 캐릭터 때문에 화면 전체를 초당 20번 다시 배치하고 그렸다.
  // 움직임은 [LiveTransform]이 위치·기울기로만 내고, 그림은 친구가 바뀔 때만 다시 그린다.
  static const _idlePeriodMs = 3200;

  /// 숨쉬기 진행 (0~1, 시계마다)
  final _idle = ValueNotifier<double>(0);

  void _onClock() {
    if (!mounted || _hop.isAnimating) return;
    final ms = (SlowClock.instance.seconds * 1000).round();
    _idle.value = (ms % _idlePeriodMs) / _idlePeriodMs;
  }

  // 멈춤 화면·덮개가 가리면(TickerMode 꺼짐) 숨쉬기를 멈추고 시계에서 빠진다
  ValueListenable<TickerModeData>? _tickerOn;
  bool _listening = false;

  void _syncClock() {
    final on = _tickerOn?.value.enabled ?? true;
    if (on == _listening) return;
    _listening = on;
    on
        ? SlowClock.instance.addListener(_onClock)
        : SlowClock.instance.removeListener(_onClock);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final n = TickerMode.getValuesNotifier(context);
    if (!identical(n, _tickerOn)) {
      _tickerOn?.removeListener(_syncClock);
      _tickerOn = n..addListener(_syncClock);
    }
    _syncClock();
  }

  late final AnimationController _hop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didUpdateWidget(CharacterView old) {
    super.didUpdateWidget(old);
    if (widget.cheer != old.cheer) _hop.forward(from: 0);
  }

  @override
  void dispose() {
    _tickerOn?.removeListener(_syncClock);
    if (_listening) SlowClock.instance.removeListener(_onClock);
    _hop.dispose();
    _idle.dispose();
    super.dispose();
  }

  late final Listenable _move = Listenable.merge([_idle, _hop]);

  @override
  Widget build(BuildContext context) {
    final state = AppScope.maybeOf(context);
    final zodiac = widget.zodiac ?? state!.zodiac;
    final look = widget.look ?? state?.lookOf(zodiac) ?? FriendLook.bare;
    final calm = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final size = widget.size;
    final mood = widget.mood;
    // 숨쉬기·폴짝은 이 칸 안에서만 다시 그린다 (RepaintBoundary)
    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size * 1.2,
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            LiveTransform(
              listenable: _move,
              transform: (box) => calm ? null : _motion(box, mood),
              // 그림은 한 장(정면)이라 움직임은 모두 위치·기울기로 낸다 (GPU). 그림은 친구가 바뀔 때만 다시 그린다.
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: FriendPainter(
                    zodiac,
                    outfit: look.outfit,
                    tint: look.tint,
                  ),
                ),
              ),
            ),
            // 곁 소품: 친구 앞, 발 옆 땅에 가만히 (친구가 뛰어도 그대로)
            if (look.side)
              CustomPaint(painter: FriendPainter(zodiac, side: true)),
          ],
        ),
      ),
    );
  }

  /// 기분에 따른 움직임 (공용 20fps 시계, 발은 바닥에 둔 채):
  /// - 보통: 부드러운 숨쉬기 (살짝 오르내리며 말랑하게 늘었다 줄었다)
  /// - 기쁨([CharMood.happy]): 제자리에서 통통 뛰기
  /// - 생각([CharMood.think]): 발을 축으로 옆으로 천천히 갸웃갸웃
  /// [CharacterView.cheer]가 바뀌면 그 위에 크게 두 번 폴짝.
  Matrix4? _motion(Size box, CharMood mood) {
    final size = widget.size;
    final t = _idle.value;
    if (_hop.isAnimating) {
      final h = _hop.value;
      final jump = -sin(h * 2 * pi).abs() * size * .09;
      final squash = 1 + sin(h * 4 * pi) * .03;
      return Matrix4.translationValues(0, jump, 0)..multiply(
        transformAround(
          box,
          Alignment.bottomCenter,
          Matrix4.diagonal3Values(1 / squash, squash, 1),
        ),
      );
    }
    switch (mood) {
      case CharMood.happy:
        // 한 숨에 두 번 통통: 뛰는 동안은 살짝 늘고, 땅에 닿을 때 살짝 눌린다
        final a = sin(t * 4 * pi).abs();
        final jump = -a * size * .05;
        final squash = 1 + (a - .35) * .05;
        return Matrix4.translationValues(0, jump, 0)..multiply(
          transformAround(
            box,
            Alignment.bottomCenter,
            Matrix4.diagonal3Values(1 / squash, squash, 1),
          ),
        );
      case CharMood.think:
        // 고개를 갸웃하듯 발을 축으로 좌우로 천천히 기울인다
        return transformAround(
          box,
          Alignment.bottomCenter,
          Matrix4.rotationZ(sin(t * 2 * pi) * .07),
        );
      case CharMood.normal:
        final bob = sin(t * 2 * pi) * 2.5;
        final breathe = 1 + cos(t * 2 * pi) * .012;
        return Matrix4.translationValues(0, bob, 0)..multiply(
          transformAround(
            box,
            Alignment.bottomCenter,
            Matrix4.diagonal3Values(1 / breathe, breathe, 1),
          ),
        );
    }
  }
}
