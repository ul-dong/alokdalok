import 'dart:math';

import 'package:flutter/material.dart';

import '../core/slow_clock.dart';

import '../character/character_view.dart';
import '../data/vehicles.dart';
import '../widgets/common.dart';
import 'vehicle_painter.dart';

/// 지금 고른 탈것에 내 친구가 탄 모습. 탈것이 없으면 걸어 다니는 친구를 보여 준다.
/// 친구와 탈것 모두 앞(보는 사람)을 본다 ([VehiclePainter]).
/// [cheer]가 바뀌면 한 번 폴짝, [moving]이면 통통 튀며 달린다 (옆으로 가도 그림은 정면).
class RideView extends StatefulWidget {
  const RideView({
    super.key,
    required this.width,
    this.cheer = 0,
    this.moving = false,
    this.vehicleId,
    this.showRider = true,
  });

  final double width;
  final int cheer;
  final bool moving;

  /// 보여 줄 탈것 (없으면 지금 타는 탈것)
  final String? vehicleId;
  final bool showRider;

  @override
  State<RideView> createState() => _RideViewState();
}

class _RideViewState extends State<RideView> with TickerProviderStateMixin {
  // 통통 튀기: 달릴 때만, 초당 20번 (발열 줄이기). 서 있으면 멈춘다.
  static const _loopMs = 1600;
  bool _ticking = false;
  double _loopT = 0;

  void _onClock() {
    if (!mounted) return;
    final ms = (SlowClock.instance.seconds * 1000).round();
    setState(() => _loopT = (ms % _loopMs) / _loopMs);
  }

  void _syncTicker() {
    if (widget.moving && !_ticking) {
      SlowClock.instance.addListener(_onClock);
      _ticking = true;
    } else if (!widget.moving && _ticking) {
      SlowClock.instance.removeListener(_onClock);
      _ticking = false;
    }
  }

  @override
  void initState() {
    super.initState();
    _syncTicker();
  }

  late final AnimationController _hop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  @override
  void didUpdateWidget(RideView old) {
    super.didUpdateWidget(old);
    if (widget.cheer != old.cheer) _hop.forward(from: 0);
    _syncTicker();
  }

  @override
  void dispose() {
    if (_ticking) SlowClock.instance.removeListener(_onClock);
    _hop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final id = widget.vehicleId ?? state.ride;
    final vehicle = id == null ? null : Vehicles.byId(id);
    if (vehicle == null) {
      // 걸어 다니기: 캐릭터 비율(1 : 1.2)에 맞춰 같은 높이를 쓴다
      final h = widget.width * 2 / 3;
      return SizedBox(
        width: widget.width,
        height: h,
        child: Center(
          child: CharacterView(
            equipped: state.equipped,
            cheer: widget.cheer,
            size: h / 1.2,
          ),
        ),
      );
    }
    final stickers = state.stickersOf(vehicle.id);
    final painter = VehiclePainter(
      vehicle: vehicle,
      paint: state.paintOf(vehicle.id),
      stickers: stickers,
      zodiac: widget.showRider ? state.zodiac : null,
      outfit: state.lookOf(state.zodiac).outfit,
      tint: state.lookOf(state.zodiac).tint,
    );
    return SizedBox(
      width: widget.width,
      height: widget.width * 2 / 3,
      child: AnimatedBuilder(
        animation: _hop,
        builder: (context, child) {
          // 달릴 때: 한 바퀴(1.6초)에 네 번 통통, 살짝 기우뚱
          final bob = widget.moving
              ? sin(_loopT * 2 * pi * 4).abs() * widget.width * .025
              : 0.0;
          final tilt = widget.moving ? sin(_loopT * 2 * pi * 2) * .025 : 0.0;
          final hop = _hop.isAnimating
              ? -sin(_hop.value * pi) * widget.width * .08
              : 0.0;
          return Transform.translate(
            offset: Offset(0, hop - bob),
            child: Transform.rotate(
              angle: tilt,
              alignment: Alignment.bottomCenter,
              child: child,
            ),
          );
        },
        // 그림은 따로 떼어 두고(RepaintBoundary) 움직임은 위치·기울기로만 낸다 (발열 줄이기)
        child: RepaintBoundary(child: CustomPaint(painter: painter)),
      ),
    );
  }
}
