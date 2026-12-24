import 'dart:math';

import 'package:flutter/material.dart';

import '../../character/character_view.dart';
import '../../character/walk_view.dart';
import '../../core/slow_clock.dart';
import '../../core/palette.dart';
import '../../data/item_catalog.dart';
import '../../l10n/l10n.dart';
import '../../vehicle/ride_view.dart';
import '../../widgets/common.dart';

/// 골인 지점까지 가는 길. 문제를 맞힐 때마다 내 친구가 다음 깃발까지 앞으로 가고,
/// 마지막 문제를 맞히면 골인 지점에 도착한다. 탈것을 타고 있으면 탈것을 타고 간다.
class JourneyTrail extends StatelessWidget {
  const JourneyTrail({
    super.key,
    required this.total,
    required this.done,
    this.cheer = 0,
    this.bubble,
    this.color = Palette.pink,
  });

  final int total;
  final int done;
  final int cheer;
  final String? bubble;

  /// 지나온 깃발 색 (놀이마다 자기 색)
  final Color color;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final riding = state.ride != null;
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth, h = c.maxHeight;
        // 낮은 화면에서는 길 칸 위(문제 카드 아래 여백)까지 조금 올라와 크게 선다
        // 탈것은 친구가 작게 타므로(모든 탈것 공통 배율) 길 칸보다 조금 크게 세운다
        final riderH = h * (riding ? 1.08 : .92) + max(0.0, 100 - h) * .3;
        final riderW = riding ? riderH * 1.5 : riderH / 1.2;
        final goalW = h * .9;
        final startX = riderW / 2 + 4;
        final goalX = w - goalW / 2 - 6;
        double xFor(int i) => startX + (goalX - startX) * (i / max(1, total));
        final arrived = done >= total;
        final bubbleH = (h * .56).clamp(28.0, 52.0).toDouble();

        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _RoadPainter(
                  color: color,
                  total: total,
                  done: done,
                  xFor: xFor,
                  goalX: goalX,
                  goalW: goalW,
                ),
              ),
            ),
            // 지나온 깃발의 별
            for (var i = 1; i < total; i++)
              Positioned(
                left: xFor(i) - 14,
                top: h * .08,
                child: AnimatedScale(
                  scale: i <= done ? 1 : 0,
                  duration: const Duration(milliseconds: 400),
                  curve: Curves.easeOutBack,
                  child: const StarIcon(size: 28),
                ),
              ),
            // 내 친구: 탈것을 타면 타고 가고, 아니면 옆을 보고 걸어간다
            if (riding)
              TweenAnimationBuilder<double>(
                tween: Tween(end: done.toDouble()),
                duration: const Duration(milliseconds: 1100),
                curve: Curves.easeInOut,
                builder: (context, t, _) {
                  final moving = (t - done).abs() > .01;
                  final x = startX + (goalX - startX) * (t / max(1, total));
                  return Positioned(
                    left: min(x, goalX) - riderW / 2,
                    bottom: h * .02,
                    child: RideView(
                      width: riderW,
                      cheer: cheer,
                      moving: moving,
                    ),
                  );
                },
              )
            else
              JourneyWalker(
                done: done,
                total: total,
                startX: startX,
                goalX: goalX,
                size: riderH / 1.2,
                bottom: h * .02,
                cheer: cheer,
                equipped: state.equipped,
              ),
            // 말풍선: 깃발 천을 가리지 않게 길 위에. 골인 쪽에서는 친구 왼쪽에.
            if (bubble != null)
              if (xFor(min(done, total)) < w * .7)
                Positioned(
                  left: xFor(min(done, total)) + riderW / 2 + 2,
                  bottom: h * .02,
                  child: _Bubble(text: bubble!, height: bubbleH),
                )
              else
                Positioned(
                  right: w - min(xFor(done), goalX) + riderW / 2 + 2,
                  bottom: h * .02,
                  child: _Bubble(text: bubble!, height: bubbleH, left: true),
                ),
            if (arrived)
              Positioned(
                left: goalX - goalW / 2,
                top: 0,
                width: goalW,
                child: const _GoalBurst(),
              ),
          ],
        );
      },
    );
  }
}

/// 걸어가는 내 친구. 정답을 맞혀 [done]이 늘면 다음 깃발까지 옆을 보고 걸어가고,
/// 도착하면 다시 정면을 본다. 움직임은 공용 20fps 시계([SlowClock])로, 걷는 동안에만 시계를 듣는다.
class JourneyWalker extends StatefulWidget {
  const JourneyWalker({
    super.key,
    required this.done,
    required this.total,
    required this.startX,
    required this.goalX,
    required this.size,
    required this.bottom,
    required this.equipped,
    this.cheer = 0,
  });

  final int done;
  final int total;
  final double startX;
  final double goalX;
  final double size;
  final double bottom;
  final Map<ItemSlot, String> equipped;
  final int cheer;

  /// 깃발 하나를 걸어가는 시간 (초)
  static const double duration = 1.1;

  /// 깃발 하나를 걸어가는 걸음 수 (한 걸음 약 0.37초)
  static const int steps = 3;

  @override
  State<JourneyWalker> createState() => JourneyWalkerState();
}

class JourneyWalkerState extends State<JourneyWalker> {
  late double _pos = widget.done.toDouble();
  double _from = 0;
  int _ticks = 0;
  bool _listening = false;

  /// 지금 걸어가는 중인지
  bool get walking => _listening;

  /// 걸음 주기 (0~1, 0.5마다 앞뒤 발이 바뀐다). 걸어간 거리에 맞춰서 발이 미끄러지지 않게.
  double get step {
    final span = (widget.done - _from).abs();
    if (span == 0) return 0;
    final f = ((_pos - _from).abs() / span).clamp(0.0, 1.0);
    return (f * JourneyWalker.steps / 2) % 1.0;
  }

  @override
  void didUpdateWidget(JourneyWalker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.done == oldWidget.done) return;
    if (widget.done < oldWidget.done) {
      // 처음부터 다시: 걷지 않고 바로 그 자리로
      _stop();
      _pos = widget.done.toDouble();
      return;
    }
    _from = _pos;
    _ticks = 0;
    if (!_listening) {
      SlowClock.instance.addListener(_tick);
      _listening = true;
    }
  }

  void _stop() {
    if (!_listening) return;
    SlowClock.instance.removeListener(_tick);
    _listening = false;
  }

  void _tick() {
    if (!mounted) return;
    _ticks++;
    final t =
        (_ticks *
                SlowClock.interval.inMilliseconds /
                1000 /
                JourneyWalker.duration)
            .clamp(0.0, 1.0);
    setState(() {
      _pos = _from + (widget.done - _from) * Curves.easeInOut.transform(t);
      if (t >= 1) {
        _pos = widget.done.toDouble();
        _stop();
      }
    });
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final x = w.startX + (w.goalX - w.startX) * (_pos / max(1, w.total));
    final calm = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Positioned(
      left: min(x, w.goalX) - w.size / 2,
      bottom: w.bottom,
      child: walking
          ? WalkView(
              equipped: w.equipped,
              step: step,
              size: w.size,
              still: calm,
            )
          : CharacterView(equipped: w.equipped, cheer: w.cheer, size: w.size),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.text, required this.height, this.left = false});
  final String text;
  final double height;

  /// 친구 왼쪽에 놓인 말풍선 (꼬리가 오른쪽 아래)
  final bool left;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    key: ValueKey(text),
    tween: Tween(begin: .6, end: 1),
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeOutBack,
    builder: (_, s, child) => Transform.scale(
      scale: s,
      alignment: left ? Alignment.bottomRight : Alignment.bottomLeft,
      child: child,
    ),
    child: Container(
      height: height,
      padding: EdgeInsets.symmetric(horizontal: height * .36),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Palette.panelLine, width: 2),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(height * .4),
          topRight: Radius.circular(height * .4),
          bottomRight: Radius.circular(left ? 4 : height * .4),
          bottomLeft: Radius.circular(left ? height * .4 : 4),
        ),
      ),
      child: Text(
        text,
        maxLines: 1,
        style: TextStyle(
          fontSize: height * .54,
          color: Palette.text,
          height: 1,
        ),
      ),
    ),
  );
}

/// 골인했을 때 깃발 위로 반짝이는 "골인!"
class _GoalBurst extends StatelessWidget {
  const _GoalBurst();

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 600),
    curve: Curves.elasticOut,
    builder: (_, t, child) => Transform.scale(scale: t, child: child),
    child: Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: Palette.pink,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white, width: 3),
        ),
        child: FitBox(
          child: Text(
            context.l10n.game_goal,
            style: const TextStyle(
              fontSize: TextSizes.label,
              color: Colors.white,
            ),
          ),
        ),
      ),
    ),
  );
}

class _RoadPainter extends CustomPainter {
  _RoadPainter({
    required this.color,
    required this.total,
    required this.done,
    required this.xFor,
    required this.goalX,
    required this.goalW,
  });

  final int total;
  final int done;
  final Color color;
  final double Function(int) xFor;
  final double goalX;
  final double goalW;

  static const ink = Palette.text;

  @override
  void paint(Canvas c, Size size) {
    final h = size.height;
    final roadTop = h * .62;
    // 모래길
    final road = RRect.fromLTRBR(
      0,
      roadTop,
      size.width,
      h,
      Radius.circular(h * .19),
    );
    c.drawRRect(road, Paint()..color = const Color(0xFFFFF0BE));
    // 지나온 길은 진하게
    final passedTo = xFor(min(done, total));
    c.drawRRect(
      RRect.fromLTRBR(
        4,
        roadTop + 4,
        max(8, passedTo),
        h - 4,
        Radius.circular(h * .17),
      ),
      Paint()..color = const Color(0xFFFFD95C),
    );
    // 가운데 점선
    final dash = Paint()
      ..color = const Color(0xFFF2CE6A)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final midY = (roadTop + h) / 2;
    for (var x = 16.0; x < goalX - goalW / 2; x += 28) {
      c.drawLine(Offset(x, midY), Offset(x + 12, midY), dash);
    }
    // 중간 깃발 (번호)
    for (var i = 1; i < total; i++) {
      _flag(
        c,
        Offset(xFor(i), roadTop + 4),
        h * .56,
        i <= done ? color : const Color(0xFFCFDDED),
        '$i',
      );
    }
    // 골인 아치 + 체크무늬 깃발
    _goal(c, Offset(goalX, roadTop + 6), goalW, h);
  }

  void _flag(Canvas c, Offset base, double height, Color color, String label) {
    final pole = Paint()
      ..color = Palette.textSoft
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final top = base - Offset(0, height);
    c.drawLine(base, top, pole);
    final flag = Path()
      ..moveTo(top.dx + 2, top.dy)
      ..lineTo(top.dx + height * .72, top.dy + height * .25)
      ..lineTo(top.dx + 2, top.dy + height * .5)
      ..close();
    c.drawPath(flag, Paint()..color = color);
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          fontFamily: 'Jua',
          fontSize: height * .34,
          color: Palette.text,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, top + Offset(height * .1, height * .25 - tp.height / 2));
  }

  void _goal(Canvas c, Offset base, double w, double h) {
    final left = base.dx - w * .42, right = base.dx + w * .42;
    // 풍선까지 길 칸 안에 들어간다 (위의 문제 카드를 가리지 않게)
    final top = h * .18;
    final post = Paint()
      ..color = ink
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    c.drawLine(Offset(left, base.dy), Offset(left, top), post);
    c.drawLine(Offset(right, base.dy), Offset(right, top), post);
    // 체크무늬 현수막
    final banner = Rect.fromLTRB(
      left - 4,
      top - h * .02,
      right + 4,
      top + h * .16,
    );
    c.save();
    c.clipRRect(RRect.fromRectAndRadius(banner, const Radius.circular(6)));
    final cell = banner.height / 2;
    for (var row = 0; row < 2; row++) {
      for (var col = 0; col * cell < banner.width; col++) {
        c.drawRect(
          Rect.fromLTWH(
            banner.left + col * cell,
            banner.top + row * cell,
            cell,
            cell,
          ),
          Paint()..color = (row + col).isEven ? Colors.white : Palette.text,
        );
      }
    }
    c.restore();
    // 풍선 장식
    for (final (x, color) in [
      (left, const Color(0xFFF26B5E)),
      (right, const Color(0xFF5B9BE6)),
    ]) {
      final o = Offset(x, top - h * .08);
      c.drawOval(
        Rect.fromCenter(center: o, width: h * .14, height: h * .17),
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_RoadPainter old) =>
      old.done != done || old.total != total || old.color != color;
}
