import 'dart:math';

import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/audio_service.dart';
import '../widgets/common.dart' show Pressable;
import 'app_tokens.dart';
import 'sticker_paint.dart';

export 'app_tokens.dart';

/// 공통 위젯 (2026-12-25 디자인 일관성 정리). 모든 화면은 버튼·카드·말풍선·문제 칸·진행 표시를
/// 이것들로만 그린다. 모양은 [AppColors]·[AppRadius]·[AppBorder]·[AppShadow]·[AppText]만 쓴다.

/// 흰 판 장식: 테두리 1종 + 아래 단색 그림자 1종. [color]는 카드 흰색·강조색·그림 칸 바탕만.
BoxDecoration appBox({
  Color color = AppColors.card,
  double radius = AppRadius.card,
  BoxShape shape = BoxShape.rectangle,
  bool shadow = true,
  List<BoxShadow> extra = const [],
  Color? line,
  double lineWidth = AppBorder.width,
}) {
  final l =
      line ??
      (color == AppColors.accent ? AppColors.accentLine : AppColors.cardLine);
  return BoxDecoration(
    color: color,
    shape: shape,
    borderRadius: shape == BoxShape.circle
        ? null
        : BorderRadius.circular(radius),
    border: Border.all(color: l, width: lineWidth),
    boxShadow: [...extra, if (shadow) ...AppShadow.of(l)],
  );
}

/// 동그란 아이콘 버튼 (일시정지, 뒤로, 집으로 …): 흰 동그라미 + 남색 그림. 어느 화면에서나 같은 모양.
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = defaultSize,
    this.label,
    this.speakLabel = false,
    this.accent = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final String? label;

  /// 누르면 [label]을 말한다
  final bool speakLabel;

  /// 강조색 바탕 (화면에서 가장 중요한 하나만)
  final bool accent;

  /// 기본 지름 (터치 칸 60px 이상)
  static const defaultSize = 64.0;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    semanticLabel: label,
    speak: speakLabel ? label : null,
    child: Container(
      width: size,
      height: size,
      decoration: appBox(
        color: accent ? AppColors.accent : AppColors.card,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: size * .5, color: AppColors.ink),
    ),
  );
}

/// 흰 카드. [onTap]이 있으면 누르는 카드(살짝 가라앉는다).
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color = AppColors.card,
    this.radius = AppRadius.card,
    this.onTap,
    this.onLongPress,
    this.semanticLabel,
    this.speak,
    this.glow = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  /// [AppColors.card](기본)·[AppColors.accent]·[AppColors.artTint]만
  final Color color;
  final double radius;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? semanticLabel;
  final String? speak;

  /// 가장 먼저 누를 카드 둘레에 옅은 햇빛
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final deco = appBox(
      color: color,
      radius: radius,
      extra: [
        if (glow)
          const BoxShadow(
            color: Color(0x99FFF3A0),
            blurRadius: 16,
            spreadRadius: 5,
          ),
      ],
    );
    // 테두리는 위에 덧그린다 (안쪽 자리를 줄이지 않게)
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: deco.color,
        borderRadius: deco.borderRadius,
        boxShadow: deco.boxShadow,
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: deco.borderRadius,
        border: deco.border,
      ),
      child: child,
    );
    if (onTap == null) return box;
    return Pressable(
      onTap: onTap,
      onLongPress: onLongPress,
      semanticLabel: semanticLabel,
      speak: speak,
      child: box,
    );
  }
}

/// 버튼 바탕의 종류: 흰색(대부분), 강조색(화면에서 가장 중요한 하나·고른 것), 부모님 화면의 지우기
enum PillTone { plain, accent, danger }

/// 둥근 알약 버튼. 흰 바탕 + 남색 글자 (+ 왼쪽에 작은 그림)
class AppPillButton extends StatelessWidget {
  const AppPillButton({
    super.key,
    required this.child,
    required this.onTap,
    this.tone = PillTone.plain,
    this.height = 72,
    this.width,
    this.sound = Sfx.tap,
    this.semanticLabel,
    this.enabled = true,
    this.glow = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 22),
    this.radius,
  });

  final Widget child;
  final VoidCallback? onTap;
  final PillTone tone;
  final double height;
  final double? width;
  final Sfx? sound;
  final String? semanticLabel;
  final bool enabled;
  final bool glow;
  final EdgeInsetsGeometry padding;

  /// 모서리 반경 (없으면 알약 모양: 높이의 절반)
  final double? radius;

  /// 부모님 화면의 지우기 버튼 색 (아이 화면에는 쓰지 않는다)
  static const danger = Color(0xFFFF8A80);

  Color get _face => switch (tone) {
    PillTone.plain => AppColors.card,
    PillTone.accent => AppColors.accent,
    PillTone.danger => danger,
  };

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    sound: sound,
    enabled: enabled,
    semanticLabel: semanticLabel,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      width: width,
      height: height,
      alignment: width != null ? Alignment.center : null,
      padding: padding,
      decoration: appBox(
        color: _face,
        radius: radius ?? height / 2,
        line: glow
            ? AppColors.accentLine
            : tone == PillTone.danger
            ? const Color(0xFFD9584D)
            : null,
        lineWidth: glow ? 5 : AppBorder.width,
        extra: [
          if (glow) const BoxShadow(color: Color(0x99FFD45C), spreadRadius: 7),
        ],
      ),
      child: width != null ? child : Align(widthFactor: 1, child: child),
    ),
  );
}

/// 말풍선: 흰 둥근 판 + 짧은 꼬리 (캐릭터 쪽, 왼쪽 아래를 향한다).
/// 놀이 화면 맨 위의 문제 글, 칭찬·"다시 찾아볼까요?" 같은 친구의 말이 여기에 뜬다.
class SpeechBubble extends StatelessWidget {
  const SpeechBubble({
    super.key,
    required this.child,
    this.tailX = 36,
    this.tail = defaultTail,
    this.line = AppColors.cardLine,
  });

  final Widget child;

  /// 꼬리 뿌리의 x (말풍선 왼쪽 끝에서)
  final double tailX;

  /// 꼬리 길이 (짧게. 0이면 꼬리 없음)
  final double tail;

  /// 테두리 색 (놀이마다 아주 살짝 다른 색을 쓸 수 있다)
  final Color line;

  static const defaultTail = 16.0;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: SpeechBubblePainter(tail: tail, tailX: tailX, line: line),
    child: child,
  );
}

/// [SpeechBubble]의 그림: 둥근 판과 짧은 꼬리를 한 덩어리로 (테두리 1종, 그림자 1종)
class SpeechBubblePainter extends CustomPainter {
  const SpeechBubblePainter({
    required this.tail,
    required this.tailX,
    this.line = AppColors.cardLine,
  });
  final double tail;
  final double tailX;
  final Color line;

  @override
  void paint(Canvas c, Size s) {
    final r = Radius.circular(min(s.height * .42, AppRadius.card));
    var path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & s, r));
    if (tail > 0) {
      final x = tailX
          .clamp(r.x + 6, max(r.x + 6, s.width - r.x - 30))
          .toDouble();
      final w = (tail * 1.6).clamp(18.0, 34.0);
      // 짧은 꼬리: 뿌리에서 왼쪽 아래로 (캐릭터 쪽)
      path = Path.combine(
        PathOperation.union,
        path,
        Path()
          ..moveTo(x, s.height - 4)
          ..quadraticBezierTo(
            x - 2,
            s.height + tail * .6,
            x - tail * .8,
            s.height + tail,
          )
          ..quadraticBezierTo(
            x + w * .45,
            s.height + tail * .5,
            x + w,
            s.height - 4,
          )
          ..close(),
      );
    }
    c.drawPath(
      path.shift(const Offset(0, AppShadow.depth)),
      Paint()..color = line,
    );
    c.drawPath(path, Paint()..color = AppColors.card);
    c.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = AppBorder.width
        ..strokeJoin = StrokeJoin.round
        ..color = line,
    );
  }

  @override
  bool shouldRepaint(SpeechBubblePainter old) =>
      old.tail != tail || old.tailX != tailX || old.line != line;
}

/// 놀이 화면 가운데의 문제 칸: 흰 카드 안에 문제 그림과 보기가 함께 놓인다 (모든 놀이 같은 자리).
/// 카드는 내용 둘레로 [bleed]만큼 바깥에 그려서, 문제 그림·보기 크기를 줄이지 않는다.
class QuestionCard extends StatelessWidget {
  const QuestionCard({super.key, required this.child, this.bleed = 8});
  final Widget child;

  /// 카드가 내용 밖으로 나오는 폭
  final double bleed;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      Positioned(
        left: -bleed,
        top: -bleed,
        right: -bleed,
        bottom: -bleed,
        child: DecoratedBox(
          decoration: appBox(color: AppColors.card.withValues(alpha: .92)),
        ),
      ),
      Positioned.fill(child: child),
    ],
  );
}

/// 놀이 화면 아래의 진행 트랙 (모든 놀이 하나): 발자국 자리 [total]개 + 오른쪽 끝 골인 깃발.
/// 맞힐 때마다 자리 하나에 놀이 색 발자국이 찍히고, 다 맞히면 깃발이 한 번 통 튀어 오른다.
class ProgressTrack extends StatelessWidget {
  const ProgressTrack({
    super.key,
    required this.total,
    required this.done,
    this.color = const Color(0xFFFF8FA0),
  });

  final int total;
  final int done;

  /// 찍힌 발자국 색 (놀이 그림 안의 색)
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.common_progress(total, done),
    child: LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth, h = c.maxHeight;
        final flagW = h * .8;
        final span = max(0.0, w - flagW - 8);
        final slot = span / max(1, total);
        final stopW = min(slot * .78, h * 1.5);
        final stopH = min(stopW * .5, h * .62);
        final arrived = done >= total;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            for (var i = 0; i < total; i++)
              Positioned(
                left: slot * i + (slot - stopW) / 2,
                top: (h - stopH) / 2 + h * .06,
                width: stopW,
                height: stopH,
                child: TrackStop(lit: i < done, color: color),
              ),
            Positioned(
              right: 0,
              bottom: h * .14,
              width: flagW,
              height: h * .98,
              child: TweenAnimationBuilder<double>(
                key: ValueKey(arrived),
                tween: Tween(begin: arrived ? 0 : 1, end: 1),
                duration: const Duration(milliseconds: 700),
                builder: (_, t, child) => Transform.scale(
                  scale: 1 + sin(t * pi) * .35,
                  alignment: Alignment.bottomCenter,
                  child: child,
                ),
                child: const CustomPaint(painter: GoalFlagPainter()),
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// 진행 트랙의 자리 하나. [lit]이면 놀이 색 발자국이 찍혀 있고, 찍히는 순간 한 번 통 커졌다 돌아온다.
class TrackStop extends StatelessWidget {
  const TrackStop({super.key, required this.lit, required this.color});
  final bool lit;
  final Color color;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    key: ValueKey(lit),
    tween: Tween(begin: lit ? 0 : 1, end: 1),
    duration: const Duration(milliseconds: 450),
    builder: (_, t, child) =>
        Transform.scale(scale: 1 + sin(t * pi) * .22, child: child),
    child: CustomPaint(
      painter: _TrackStopPainter(lit: lit, color: color),
    ),
  );
}

class _TrackStopPainter extends CustomPainter {
  const _TrackStopPainter({required this.lit, required this.color});
  final bool lit;
  final Color color;

  @override
  void paint(Canvas c, Size s) {
    final r = (Offset.zero & s).deflate(1.5);
    final line = max(1.6, s.height * .06);
    // 자리: 흰 둥근 판 (아래 단색 그림자 + 테두리)
    c.drawOval(
      r.shift(Offset(0, s.height * .08)),
      Paint()..color = AppColors.cardLine,
    );
    c.drawOval(
      r,
      Paint()..color = lit ? AppColors.card : const Color(0xFFF7F1E2),
    );
    c.drawOval(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = line * .8
        ..color = lit ? AppColors.outline : AppColors.cardLine,
    );
    // 발자국 (찍힌 것은 스티커 그림: 외곽선·음영·하이라이트)
    final u = s.height / 34;
    final o = r.center + Offset(0, u * 1.5);
    final paw = Path()
      ..addOval(
        Rect.fromCenter(
          center: o + Offset(0, u * 3),
          width: 13 * u,
          height: 10 * u,
        ),
      );
    for (final d in const [
      Offset(-7.5, -4),
      Offset(-3, -8.5),
      Offset(3, -8.5),
      Offset(7.5, -4),
    ]) {
      paw.addOval(Rect.fromCircle(center: o + d * u, radius: 2.9 * u));
    }
    if (lit) {
      stickerShape(c, paw, color, outline: line * .7, highlight: false);
    } else {
      c.drawPath(paw, Paint()..color = const Color(0xFFDCD3BC));
    }
  }

  @override
  bool shouldRepaint(_TrackStopPainter old) =>
      old.lit != lit || old.color != color;
}

/// 골인 깃발: 막대 + 빨간 세모 깃발 (스티커 그림)
class GoalFlagPainter extends CustomPainter {
  const GoalFlagPainter();

  @override
  void paint(Canvas c, Size s) {
    final x = s.width * .3;
    final w = max(3.0, s.width * .08);
    final line = max(1.6, s.width * .05);
    final pole = Path()
      ..addRRect(
        RRect.fromLTRBR(
          x - w / 2,
          s.height * .03,
          x + w / 2,
          s.height,
          Radius.circular(w / 2),
        ),
      );
    stickerShape(
      c,
      pole,
      const Color(0xFF8D6E63),
      outline: line,
      highlight: false,
    );
    final flag = Path()
      ..moveTo(x + w / 2, s.height * .05)
      ..lineTo(s.width * .97, s.height * .21)
      ..lineTo(x + w / 2, s.height * .38)
      ..close();
    stickerShape(c, flag, const Color(0xFFF2584A), outline: line);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
