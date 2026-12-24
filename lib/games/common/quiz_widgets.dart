import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/palette.dart';
import '../../widgets/common.dart';
import '../../widgets/listen_again_button.dart';
import '../../widgets/paged_grid.dart';
import 'game_frame.dart';

export '../../widgets/paged_grid.dart' show GridRows, TileGrid;

/// 문제 글 크기: 놀이 화면 높이에 비례해 키운다 (휴대폰 28 → 태블릿 약 40).
double quizPromptSize(double cardHeight) =>
    (cardHeight * .072).clamp(TextSizes.heading, 46.0).toDouble();

/// 모든 놀이가 함께 쓰는 문제 자리 (시안3).
/// 위: 친구가 하는 말인 흰 말풍선. 큰 노란 "다시 듣기", 그림 힌트(나올 때만), 문제 글(부모님용).
/// 칭찬·"다시 찾아볼까요?" 같은 친구의 말([GameStage.bubble])이 있으면 그 말이 문제 글 자리에 뜬다.
/// 말풍선 꼬리는 왼쪽 아래의 친구를 가리킨다.
/// 아래: 흰 카드 없이 장면(하늘·풀밭) 위, 친구 오른쪽·모래 길 위의 남은 자리 전체가 보기 ([body]).
class QuizCard extends StatelessWidget {
  const QuizCard({
    super.key,
    required this.prompt,
    required this.onReplay,
    required this.body,
    this.tint = Palette.inset,
    this.hint,
    this.hintId,
    this.hintAspect = 1,
    this.sample,
    this.coinPopAmount = 0,
    this.coinPopTrigger = 0,
    this.coinPopSparkle = false,
  });

  final String prompt;
  final VoidCallback onReplay;

  /// 보기 영역 (남은 공간을 다 쓴다)
  final Widget body;

  /// 그 놀이의 연한 색 (말풍선 테두리에 살짝). 색을 찾는 문제에서는 기본(중립색)을 쓴다.
  final Color tint;

  /// 그림 힌트 (null이면 없음). 말풍선 안에 나와서 보기가 흔들리지 않는다.
  final Widget? hint;

  /// 힌트가 바뀌었는지 알아보는 값 (바뀔 때만 다시 튀어나온다)
  final Object? hintId;

  /// 힌트 판의 가로÷세로 (두 물건을 나란히 보여 주는 힌트는 넓게)
  final double hintAspect;

  /// 처음부터 보여 주는 견본 ("똑같은 모양 찾기"). 보기 왼쪽에 크게 놓는다.
  final Widget? sample;
  final int coinPopAmount;
  final int coinPopTrigger;

  /// 한 번에 맞혀서 코인에 금빛 반짝이를 더한다
  final bool coinPopSparkle;

  /// 다시 듣기 버튼 크기 (사양: 62px)
  static const replaySize = 62.0;

  /// 위 말풍선 (테스트용)
  static const bubbleKey = ValueKey('quizBubble');

  /// 보기 자리 (테스트용)
  static const bodyKey = ValueKey('quizBody');

  @override
  Widget build(BuildContext context) {
    final stage = GameStage.maybeOf(context);
    final m = stage?.metrics ?? const StageMetrics();
    final said = stage?.bubble;
    return LayoutBuilder(
      builder: (context, c) {
        final lead = m.pause > 0 && m.coin > 0 ? m.pause + 10 : 0.0;
        final trail = m.coin > 0 ? m.coin + 10 : 0.0;
        final bubbleH = m.top;
        final hintH = bubbleH - 12;
        // 꼬리 끝: 친구 머리 쪽 (말풍선 왼쪽 끝 기준)
        final tailTip = m.friendWidth > 0 ? m.friendWidth * .55 - lead : 24.0;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.only(left: lead, right: trail),
              child: SizedBox(
                key: bubbleKey,
                height: bubbleH,
                child: CustomPaint(
                  painter: _BubblePainter(
                    tail: m.friendWidth > 0 ? m.tail : 0,
                    tailTip: tailTip,
                    line: tint == Palette.inset
                        ? Palette.panelLine
                        : Color.lerp(tint, Palette.panelLine, .45)!,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(6, 0, 14, 0),
                    child: Row(
                      children: [
                        ReplayButton(size: replaySize, onTap: onReplay),
                        const SizedBox(width: Gaps.md),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          transitionBuilder: (c, a) =>
                              ScaleTransition(scale: a, child: c),
                          child: hint == null
                              ? const SizedBox.shrink(key: ValueKey('none'))
                              : Padding(
                                  key: ValueKey(hintId ?? 'hint'),
                                  padding: const EdgeInsets.only(
                                    right: Gaps.md,
                                  ),
                                  child: SizedBox(
                                    width: hintH * hintAspect,
                                    height: hintH,
                                    child: hint,
                                  ),
                                ),
                        ),
                        Expanded(
                          // 말이 바뀌면 살짝 떠오르며 나타난다
                          child: TweenAnimationBuilder<double>(
                            key: ValueKey(said ?? prompt),
                            tween: Tween(begin: 0, end: 1),
                            duration: const Duration(milliseconds: 220),
                            builder: (_, t, child) =>
                                Opacity(opacity: t, child: child),
                            child: FitBox(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                said ?? prompt,
                                style: TextStyle(
                                  fontSize: quizPromptSize(c.maxHeight),
                                  color: said == null
                                      ? Palette.text
                                      : const Color(0xFFE5537A),
                                ),
                              ),
                            ),
                          ),
                        ),
                        CoinPop(
                          amount: coinPopAmount,
                          trigger: coinPopTrigger,
                          sparkle: coinPopSparkle,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(height: m.tailGap),
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  m.friendWidth > 0 ? m.friendWidth + 8 : 8,
                  2,
                  0,
                  m.ground + 2,
                ),
                child: KeyedSubtree(
                  key: bodyKey,
                  child: sample == null ? body : _withSample(sample!),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _withSample(Widget sample) => LayoutBuilder(
    builder: (context, c) => Row(
      children: [
        SizedBox.square(
          dimension: min(c.maxHeight, min(220.0, c.maxWidth * .22)),
          child: sample,
        ),
        SizedBox(width: c.maxWidth < 500 ? Gaps.md : Gaps.xl),
        Expanded(child: body),
      ],
    ),
  );
}

/// 흰 말풍선: 둥근 띠 + 아래 두께 + 왼쪽 아래 친구를 가리키는 꼬리 (시안3)
class _BubblePainter extends CustomPainter {
  const _BubblePainter({
    required this.tail,
    required this.tailTip,
    required this.line,
  });

  /// 꼬리 길이 (0이면 꼬리 없음)
  final double tail;

  /// 꼬리 끝의 x (말풍선 왼쪽 끝 기준, 음수면 말풍선보다 왼쪽)
  final double tailTip;
  final Color line;

  @override
  void paint(Canvas c, Size s) {
    final r = Radius.circular(min(s.height * .42, 40));
    final body = RRect.fromRectAndRadius(Offset.zero & s, r);
    var path = Path()..addRRect(body);
    if (tail > 0) {
      final base = (s.height * .55 + 24).clamp(30.0, s.width * .3);
      final tip = Offset(min(tailTip, base - 16), s.height + tail);
      path = Path.combine(
        PathOperation.union,
        path,
        Path()
          ..moveTo(base - 20, s.height - 6)
          ..quadraticBezierTo(base - 16, s.height + tail * .35, tip.dx, tip.dy)
          ..quadraticBezierTo(
            base + 4,
            s.height + tail * .25,
            base + 14,
            s.height - 6,
          )
          ..close(),
      );
    }
    c.drawPath(
      path.shift(const Offset(0, 4)),
      Paint()..color = const Color(0x332F6FB8),
    );
    c.drawPath(path, Paint()..color = Colors.white);
    c.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..color = line,
    );
  }

  @override
  bool shouldRepaint(_BubblePainter old) =>
      old.tail != tail || old.tailTip != tailTip || old.line != line;
}

/// 힌트·견본을 담는 모래빛 둥근 판
/// [say]가 있으면 누를 때 그 이름을 말해 준다 (예: "동그라미!").
class QuizHintBox extends StatelessWidget {
  const QuizHintBox({super.key, required this.child, this.label, this.say});
  final Widget child;
  final String? label;

  /// 누르면 말할 이름 (null이면 눌러도 아무 일 없음)
  final String? say;

  @override
  Widget build(BuildContext context) {
    final box = _box();
    return say == null
        ? Semantics(label: label, child: box)
        : SayName(name: say!, semanticLabel: label, child: box);
  }

  Widget _box() => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF4D6),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: Palette.yellow, width: 3),
    ),
    child: child,
  );
}

/// 큰 노란 "다시 듣기" 버튼 (62px). 6초마다 한 번 통통 튀어 눈에 띈다.
/// 앱 공용 [ListenAgainButton](공용 20fps 시계, 튈 때만 다시 그림)을 그대로 쓴다.
class ReplayButton extends StatelessWidget {
  const ReplayButton({super.key, required this.onTap, this.size = 62});
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) =>
      ListenAgainButton(onTap: onTap, size: size);
}

/// 보기 칸 하나: 누르면 살짝 작아지고, 틀리면 흔들리며 흐려지고, 두 번 틀리면 정답이 빛난다.
class QuizTile extends StatelessWidget {
  const QuizTile({
    super.key,
    required this.width,
    required this.height,
    required this.child,
    required this.onTap,
    this.semanticLabel,
    this.faded = false,
    this.glow = false,
    this.selected = false,
    this.done = false,
    this.wobble = 0,
    this.enabled = true,
    this.color = Palette.inset,
  });

  final double width;
  final double height;
  final Widget child;
  final VoidCallback onTap;
  final String? semanticLabel;
  final bool faded;
  final bool glow;

  /// 골라 둔 카드 (짝 맞추기)
  final bool selected;

  /// 이미 맞춘 카드 (짝 맞추기)
  final bool done;
  final int wobble;
  final bool enabled;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final r = min(width, height) * .2;
    final face = done ? const Color(0xFFE6F9EF) : color;
    // 보기 칸 바탕이 연한 중립색이면 흰 단추처럼 맑은 하늘색 테두리
    final plain = face == Palette.inset || face == Palette.panel;
    final line = glow
        ? Palette.yellowDeep
        : selected
        ? const Color(0xFFE5537A)
        : done
        ? const Color(0xFF2DBA93)
        : plain
        ? Raised.whiteLine
        : Raised.lineOf(face);
    final card = AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: width,
      height: height,
      padding: EdgeInsets.all(min(width, height) * .03),
      decoration: Raised.box(
        face,
        radius: r,
        line: line,
        edge: plain ? Raised.whiteEdge : null,
        lineWidth: glow || selected ? 6 : 4,
        extra: [
          if (glow) const BoxShadow(color: Color(0x99FFD45C), spreadRadius: 7),
          if (selected)
            const BoxShadow(color: Color(0x66FF8FA0), spreadRadius: 6),
        ],
      ),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 300),
        opacity: faded ? .35 : 1,
        child: child,
      ),
    );
    return Pressable(
      onTap: onTap,
      enabled: enabled,
      sound: null,
      semanticLabel: semanticLabel,
      child: TweenAnimationBuilder<double>(
        key: ValueKey(wobble),
        tween: Tween(begin: wobble == 0 ? 1 : 0, end: 1),
        duration: const Duration(milliseconds: 500),
        builder: (_, t, child) => Transform.rotate(
          angle: sin(t * pi * 4) * (1 - t) * .12,
          child: child,
        ),
        child: card,
      ),
    );
  }
}

/// 보기를 남은 자리에 가장 크게 놓는다 (줄 수는 [TileGrid], 배치는 공용 [GridRows]).
/// 그림이 가장 커지는 줄 수를 고른 뒤, 자리가 남으면 칸을 조금 더 넓혀 허전하지 않게 한다.
class QuizGrid extends StatelessWidget {
  const QuizGrid({
    super.key,
    required this.count,
    required this.builder,
    this.gap = 12,
    this.maxRows = TileGrid.quizMaxRows,
  });

  final int count;
  final double gap;
  final int maxRows;

  /// (위치, 칸 너비, 칸 높이) → 보기
  final Widget Function(int index, double w, double h) builder;

  /// 그림이 우스꽝스럽게 커지지 않게 하는 한계 (태블릿에서 보기가 2개일 때)
  static const maxTile = 320.0;

  /// 칸을 그림보다 넓히거나 높일 수 있는 한계
  static const stretchW = 1.45;
  static const stretchH = 1.35;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      // 카드가 많으면(짝 8장) 좁은 휴대폰에서 사이를 좁혀 칸을 60px 이상으로
      final gap = count > 6 ? min(this.gap, c.maxWidth * .0115) : this.gap;
      final g = TileGrid.fit(
        count,
        c.biggest,
        gap: gap,
        maxTile: maxTile,
        maxRows: maxRows,
      );
      double cell(double space, int n, double stretch) =>
          max(g.tile, min((space - gap * (n - 1)) / n, g.tile * stretch));
      final w = cell(c.maxWidth, g.cols, stretchW);
      final h = cell(c.maxHeight, g.rows, stretchH);
      return Center(
        child: GridRows(
          last: count,
          cols: g.cols,
          cellWidth: w,
          cellHeight: h,
          gap: gap,
          itemBuilder: (i) => builder(i, w, h),
        ),
      );
    },
  );
}

/// 지금은 누를 수 없는 자리(같이 세는 동안 보기를 덮은 숫자판 등). 누르면 아무 일도 안 일어나는 대신
/// 살짝 좌우로 흔들려서 "지금은 기다려요"를 보여 준다. 아래 보기에는 누르기가 닿지 않는다.
class BlockedNudge extends StatefulWidget {
  const BlockedNudge({super.key, required this.child, this.onNudge});
  final Widget child;

  /// 눌렸을 때 (작은 소리 등)
  final VoidCallback? onNudge;

  @override
  State<BlockedNudge> createState() => BlockedNudgeState();
}

class BlockedNudgeState extends State<BlockedNudge> {
  /// 지금까지 눌린 횟수 (흔들림을 다시 시작하는 열쇠)
  int nudges = 0;

  void _nudge() {
    setState(() => nudges++);
    widget.onNudge?.call();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: _nudge,
    child: TweenAnimationBuilder<double>(
      key: ValueKey(nudges),
      tween: Tween(begin: nudges == 0 ? 1 : 0, end: 1),
      duration: const Duration(milliseconds: 420),
      builder: (_, t, child) => Transform.translate(
        offset: Offset(sin(t * pi * 6) * (1 - t) * 9, 0),
        child: child,
      ),
      child: widget.child,
    ),
  );
}
