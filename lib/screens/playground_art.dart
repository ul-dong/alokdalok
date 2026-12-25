import 'dart:math';

import 'package:flutter/material.dart';

import '../core/palette.dart';
import '../core/paper.dart';
import '../data/clock_time.dart';
import '../data/game_kinds.dart';
import '../data/pic_kinds.dart';
import '../games/clock_game/clock_art.dart';
import '../games/common/pic_art.dart';
import '../games/money_game/money_art.dart';
import '../l10n/ko/hangul_letters.dart';
import '../services/game_state.dart';
import '../theme/app_tokens.dart';
import '../theme/sticker_paint.dart';

/// 놀이터 그림 (모두 직접 그린 오리지널 그림). 2026-12-25부터 친구 그림과 같은 스티커 그림체:
/// 갈색 외곽선 + 오른쪽 아래 음영 한 단계 + 하이라이트 한 점 ([cutPaper] → [stickerShape]).
/// 누르는 그림은 놀이 내용물: 1·2·3 계단 미끄럼틀=숫자, 풍선 다발=색깔, 도형 블록=모양,
/// 큰 공·작은 공=크기, 양말 한 켤레=짝 맞추기.

Paint _line(double w, Color c) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

/// 놀이터 배경: 하늘, 해, 큰 무지개, 구름, 언덕 세 겹. 모두 멈춰 있는 그림이다.
class PlaygroundBackgroundPainter extends CustomPainter {
  const PlaygroundBackgroundPainter({
    this.groundLevel = .56,
    this.twoRows = false,
  });

  /// 놀이를 두 줄로 놓는 화면: 무지개를 놀이 그림 뒤가 아니라 왼쪽 캐릭터 위에 작게
  final bool twoRows;

  /// 잔디가 시작하는 높이 (0~1)
  final double groundLevel;

  /// 화면 비율에 맞는 잔디 높이: 키가 큰 화면(태블릿)은 땅을 내려서 하늘이 너무 넓지 않게.
  static double groundFor(Size s) {
    final aspect = s.height / max(1.0, s.width);
    return (.5 + (aspect - .46) * 1.1).clamp(.5, .64).toDouble();
  }

  /// 놀이를 두 줄로 놓는 화면: 윗줄 놀이도 언덕 위에 서도록 땅을 올린다
  static const twoRowGround = .34;

  static const _bands = [
    Color(0xFFFF8E84),
    Color(0xFFFFBE6B),
    Color(0xFFFFE36E),
    Color(0xFF9FE08A),
    Color(0xFF7CC4FF),
    Color(0xFFC3B2FF),
  ];

  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final g = h * groundLevel;
    // 맑은 파란 하늘 (시안3)
    c.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = Palette.skyGradient.createShader(
          Rect.fromLTWH(0, 0, w, g + h * .1),
        ),
    );

    // 해: 오른쪽 위 모서리에 걸린 큰 동그라미 + 옅은 햇무리
    final sun = Offset(w * .97, h * .02);
    c.drawCircle(
      sun,
      h * .34,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFFBE0).withValues(alpha: .9),
            const Color(0xFFFFF6C4).withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: sun, radius: h * .34)),
    );
    c.drawCircle(sun, h * .2, paper(const Color(0xFFF5B800)));
    c.drawCircle(sun, h * .2 - 2.5, paper(const Color(0xFFFFE25C)));

    // 무지개: 언덕 뒤에서 떠오르는 색종이 띠
    final o = Offset(w * (twoRows ? .155 : .47), g + h * .08);
    final skyAt = Palette.skyMid;
    final r = twoRows ? min(w * .125, g * .75) : min(w * .3, g * .92);
    for (var i = 0; i < _bands.length; i++) {
      c.drawCircle(
        o,
        r * (1 - i * .085),
        paper(Color.lerp(_bands[i], skyAt, .2)!),
      );
    }
    c.drawCircle(o, r * (1 - _bands.length * .085), paper(skyAt));

    if (!twoRows) {
      paperCloud(c, Offset(w * .13, g * .5), h * .055);
      paperCloud(c, Offset(w * .8, g * .56), h * .045);
    }

    for (final (top, amp, phase, color) in [
      (g - h * .04, h * .05, 2.4, const Color(0xFFBDEBA3)),
      (g + h * .06, h * .045, .4, const Color(0xFF98DE79)),
      (g + h * .2, h * .03, 2.0, const Color(0xFF7FD763)),
    ]) {
      paperHill(c, s, top: top, amp: amp, phase: phase, color: color);
    }
  }

  @override
  bool shouldRepaint(PlaygroundBackgroundPainter old) =>
      old.groundLevel != groundLevel || old.twoRows != twoRows;
}

/// 놀이터에서 누르는 놀이 그림: 기구 모양이 아니라 그 놀이의 내용물을 그린다
/// (글을 못 읽는 아이가 그림만 보고 무슨 놀이인지 알 수 있게).
/// 숫자 = 계단에 1·2·3이 적힌 미끄럼틀, 색깔 = 색색 풍선 다발, 모양 = 도형 블록,
/// 크기 = 큰 공과 작은 공, 짝 맞추기 = 짝이 맞는 양말 두 짝.
/// 100×100 칸 좌표로 그린 뒤 크기에 맞추고, 칸 아래쪽(땅)에 붙인다.
class PlayItemPainter extends CustomPainter {
  const PlayItemPainter(this.kind);
  final GameKind kind;

  static const _red = Color(0xFFFF5E57);
  static const _yellow = Color(0xFFFFC629);
  static const _blue = Color(0xFF3D8BFF);
  static const _green = Color(0xFF36B37E);
  static const _purple = Color(0xFF8A63F0);

  @override
  void paint(Canvas c, Size s) {
    final u = min(s.width, s.height) / 100;
    c.save();
    c.translate((s.width - 100 * u) / 2, s.height - 100 * u);
    c.scale(u);
    switch (kind) {
      case GameKind.number:
        _numberSlide(c);
      case GameKind.color:
        _balloons(c);
      case GameKind.shape:
        _blocks(c);
      case GameKind.size:
        _balls(c);
      case GameKind.match:
        _socks(c);
      case GameKind.hangul:
        _letters(c);
      case GameKind.sum:
        _sum(c);
      case GameKind.clock:
        _clock(c);
      case GameKind.money:
        _money(c);
    }
    c.restore();
  }

  static Path _rr(double l, double t, double r, double b, double radius) =>
      Path()..addRRect(RRect.fromLTRBR(l, t, r, b, Radius.circular(radius)));

  static Path _oval(Offset o, double w, double h) =>
      Path()..addOval(Rect.fromCenter(center: o, width: w, height: h));

  static void _digit(Canvas c, String d, Offset center, double size) {
    final tp = TextPainter(
      text: TextSpan(
        text: d,
        style: TextStyle(
          fontFamily: 'Jua',
          fontSize: size,
          height: 1,
          color: Colors.white,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, center - Offset(tp.width / 2, tp.height / 2));
    tp.dispose();
  }

  /// 숫자: 1·2·3이 적힌 계단을 올라가서 내려오는 미끄럼틀
  void _numberSlide(Canvas c) {
    final chute = Path()
      ..moveTo(56, 20)
      ..cubicTo(78, 24, 76, 78, 100, 84)
      ..lineTo(100, 97)
      ..cubicTo(66, 96, 72, 46, 56, 40)
      ..close();
    cutPaper(c, chute, _yellow, shade: const Offset(-2, 4));
    for (final (i, top, color) in [
      (0, 66.0, _red),
      (1, 42.0, _purple),
      (2, 16.0, _blue),
    ]) {
      final x = i * 21.0;
      cutPaper(c, _rr(x, top, x + 22, 98, 5), color, highlight: false);
      _digit(c, '${i + 1}', Offset(x + 10.5, top + 14), 25);
    }
  }

  /// 색깔: 색색 풍선 다발 (줄이 한 매듭으로 모인다)
  void _balloons(Canvas c) {
    const knot = Offset(50, 88);
    const balloons = [
      (Offset(19, 34), _red),
      (Offset(81, 34), _blue),
      (Offset(50, 20), _yellow),
      (Offset(34, 56), _green),
      (Offset(66, 56), _purple),
    ];
    for (final (o, _) in balloons) {
      c.drawLine(o, knot, _line(artLine(c, 1.8), AppArt.outline));
    }
    for (final (o, color) in balloons) {
      cutPaper(
        c,
        Path()
          ..moveTo(o.dx, o.dy + 15)
          ..lineTo(o.dx + 4, o.dy + 23)
          ..lineTo(o.dx - 4, o.dy + 23)
          ..close(),
        Depth.edgeOf(color),
        highlight: false,
      );
      cutPaper(c, _oval(o, 34, 39), color, shade: const Offset(3, 3.5));
    }
    for (final dx in [-1.0, 1.0]) {
      cutPaper(
        c,
        Path()
          ..moveTo(knot.dx, knot.dy)
          ..lineTo(knot.dx + 11 * dx, knot.dy - 6)
          ..lineTo(knot.dx + 11 * dx, knot.dy + 6)
          ..close(),
        _red,
        highlight: false,
      );
    }
  }

  /// 모양: 네모 위에 세모, 옆에 동그라미와 별 블록
  void _blocks(Canvas c) {
    cutPaper(c, _rr(2, 54, 46, 98, 4), _blue);
    cutPaper(
      c,
      Path()
        ..moveTo(0, 55)
        ..lineTo(48, 55)
        ..lineTo(24, 12)
        ..close(),
      _red,
    );
    cutPaper(c, _oval(const Offset(74, 75), 46, 46), _yellow);
    final star = Path();
    for (var i = 0; i < 10; i++) {
      final a = -pi / 2 + i * pi / 5;
      final r = i.isEven ? 22.0 : 11.0;
      final p = Offset(74 + cos(a) * r, 31 + sin(a) * r);
      i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
    }
    cutPaper(c, star..close(), _green, shade: const Offset(2, 2.5));
  }

  /// 크기: 같은 무늬의 큰 공과 작은 공
  void _balls(Canvas c) {
    _ball(c, const Offset(38, 60), 38);
    _ball(c, const Offset(88, 86), 12);
  }

  static void _ball(Canvas c, Offset o, double r) {
    final ball = _oval(o, r * 2, r * 2);
    cutPaper(c, ball, _red, shade: Offset(r * .08, r * .1));
    c.save();
    c.clipPath(ball);
    c.translate(o.dx, o.dy);
    c.rotate(-.35);
    c.drawRect(
      Rect.fromCenter(center: Offset.zero, width: r * 2.2, height: r * .74),
      paper(Colors.white),
    );
    c.drawRect(
      Rect.fromCenter(center: Offset.zero, width: r * 2.2, height: r * .34),
      paper(_blue),
    );
    c.restore();
    // 무늬가 외곽선을 덮지 않게 마지막에 한 번 더
    c.drawPath(ball, stickerLine(artLine(c, AppArt.outlineWidth)));
  }

  /// 짝 맞추기: 무늬가 똑같은 양말 두 짝
  void _socks(Canvas c) {
    for (final (dx, dy, turn) in [(2.0, 24.0, -.06), (53.0, 23.0, .05)]) {
      c.save();
      c.translate(dx, dy);
      c.rotate(turn);
      c.scale(1.27);
      _sock(c);
      c.restore();
    }
  }

  /// 한글: 가·나·다가 적힌 쌓기 나무
  void _letters(Canvas c) {
    const colors = [_red, _blue, _green];
    const at = [Offset(28, 7), Offset(2, 53), Offset(53, 53)];
    for (final (i, l) in HangulLetter.sampler.indexed) {
      cutPaper(
        c,
        _rr(at[i].dx, at[i].dy, at[i].dx + 45, at[i].dy + 45, 8),
        colors[i],
        highlight: false,
      );
      _digit(c, l.text, at[i] + const Offset(21.5, 25.5), 33);
    }
  }

  /// 셈: 오리 한 마리에 한 마리 더
  void _sum(Canvas c) {
    for (final x in [-2.0, 52.0]) {
      c.save();
      c.translate(x, 46);
      const PicPainter(PicKind.duck).paint(c, const Size(50, 50));
      c.restore();
    }
    cutPaper(c, _plus(const Offset(50, 25), 40, 13), _green);
  }

  /// 시계: 종이 두 개 달린 자명종
  void _clock(Canvas c) {
    for (final x in [22.0, 78.0]) {
      cutPaper(c, _oval(Offset(x, 22), 32, 28), _yellow);
    }
    for (final x in [27.0, 73.0]) {
      cutPaper(c, _oval(Offset(x, 94), 14, 10), _purple);
    }
    cutPaper(c, _oval(const Offset(50, 56), 86, 86), _red);
    c.translate(14, 20);
    const ClockPainter(ClockTime(3)).paint(c, const Size(72, 72));
  }

  /// 동전: 숫자가 크게 적힌 색종이 동전 세 닢
  void _money(Canvas c) {
    for (final (won, x, y, size) in [
      (500, 26.0, 2.0, 50.0),
      (100, 0.0, 49.0, 49.0),
      (10, 53.0, 52.0, 46.0),
    ]) {
      c.save();
      c.translate(x, y);
      MoneyPainter(won).paint(c, Size.square(size));
      c.restore();
    }
  }

  static Path _plus(Offset o, double size, double w) => Path.combine(
    PathOperation.union,
    Path()..addRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: o, width: size, height: w),
        Radius.circular(w * .3),
      ),
    ),
    Path()..addRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: o, width: w, height: size),
        Radius.circular(w * .3),
      ),
    ),
  );

  static void _sock(Canvas c) {
    final sock = Path()
      ..moveTo(0, 2)
      ..quadraticBezierTo(0, 0, 2, 0)
      ..lineTo(17, 0)
      ..quadraticBezierTo(19, 0, 19, 2)
      ..lineTo(19, 33)
      ..lineTo(25, 35)
      ..arcToPoint(const Offset(25, 56), radius: const Radius.circular(10.5))
      ..lineTo(10, 56)
      ..arcToPoint(const Offset(0, 45), radius: const Radius.circular(11))
      ..close();
    c.drawPath(sock, paper(_purple));
    c.save();
    c.clipPath(sock);
    // 입구 고무단, 줄무늬, 발끝·뒤꿈치
    c.drawRect(const Rect.fromLTWH(-2, -2, 24, 11), paper(_yellow));
    for (final y in [14.0, 23.0]) {
      c.drawRect(Rect.fromLTWH(-2, y, 24, 5), paper(Colors.white));
    }
    c.drawCircle(const Offset(33, 45), 10, paper(_yellow));
    c.drawCircle(const Offset(0, 56), 10, paper(_yellow));
    // 오른쪽 아래 음영 한 단계 + 하이라이트 점 + 외곽선 (스티커 그림체)
    c.drawPath(
      Path.combine(
        PathOperation.difference,
        sock,
        sock.shift(const Offset(-2.4, -3)),
      ),
      paper(AppArt.shadeOf(_purple)),
    );
    c.restore();
    c.drawOval(const Rect.fromLTWH(4, 12, 5, 3.6), paper(AppArt.highlight));
    c.drawPath(sock, stickerLine(artLine(c, AppArt.outlineWidth / 1.27)));
  }

  @override
  bool shouldRepaint(PlayItemPainter old) => old.kind != kind;
}

/// 이름표에 들어가는 작은 그림 (글자를 모르는 아이도 알아보게).
/// 놀이 색 위에 놓이므로 흰 종이 동그라미 위에 그린다.
class GameBadgePainter extends CustomPainter {
  const GameBadgePainter(this.kind, {this.ring = false});
  final GameKind kind;

  /// 흰 이름표 위: 놀이 색 동그라미 테두리 안에 그린다 (놀이 색은 이 그림 안에만)
  final bool ring;

  @override
  void paint(Canvas c, Size s) {
    final u = min(s.width, s.height) / 40;
    c.save();
    c.translate((s.width - 40 * u) / 2, (s.height - 40 * u) / 2);
    c.scale(u);
    if (ring) {
      _dot(c, const Offset(20, 20), 19, kind.color);
      c.translate(20, 20);
      c.scale(.74);
      c.translate(-20, -20);
    }
    _shape(
      c,
      Path()
        ..addOval(Rect.fromCircle(center: const Offset(20, 20), radius: 18.6)),
      Colors.white,
    );
    const red = PlayItemPainter._red, blue = PlayItemPainter._blue;
    const yellow = PlayItemPainter._yellow;
    switch (kind) {
      case GameKind.number:
        // 주사위 세 점
        for (final p in const [
          Offset(11.5, 11.5),
          Offset(20, 20),
          Offset(28.5, 28.5),
        ]) {
          _dot(c, p, 4.4, red);
        }
      case GameKind.color:
        for (final (x, y, col) in const [
          (13.5, 15.0, red),
          (26.5, 15.0, blue),
          (20.0, 26.5, yellow),
        ]) {
          _dot(c, Offset(x, y), 7, col);
        }
      case GameKind.shape:
        _shape(
          c,
          Path()
            ..moveTo(20, 5)
            ..lineTo(28, 18)
            ..lineTo(12, 18)
            ..close(),
          red,
        );
        _dot(c, const Offset(12.5, 26), 6, yellow);
        _shape(
          c,
          Path()..addRect(const Rect.fromLTWH(21.5, 20.5, 11, 11)),
          blue,
        );
      case GameKind.size:
        _dot(c, const Offset(16, 19), 10.5, PlayItemPainter._green);
        _dot(c, const Offset(31, 26), 4.5, PlayItemPainter._green);
      case GameKind.match:
        for (final x in const [13.0, 27.0]) {
          _shape(
            c,
            Path()
              ..moveTo(x, 28)
              ..cubicTo(x - 11, 19, x - 5, 10, x, 16)
              ..cubicTo(x + 5, 10, x + 11, 19, x, 28)
              ..close(),
            PlayItemPainter._purple,
          );
        }
      case GameKind.hangul:
        _shape(c, PlayItemPainter._rr(8, 8, 32, 32, 5), PlayItemPainter._blue);
        PlayItemPainter._digit(
          c,
          HangulLetter.ga.text,
          const Offset(20, 22),
          19,
        );
      case GameKind.sum:
        _shape(
          c,
          PlayItemPainter._plus(const Offset(20, 20), 25, 8),
          PlayItemPainter._green,
        );
      case GameKind.clock:
        _dot(c, const Offset(20, 20), 13, blue);
        c.drawPath(
          PlayItemPainter._rr(18.4, 10, 21.6, 21.6, 1.6),
          paper(Colors.white),
        );
        c.drawPath(
          PlayItemPainter._rr(18.4, 18.4, 28, 21.6, 1.6),
          paper(Colors.white),
        );
      case GameKind.money:
        c.translate(6, 6);
        const MoneyPainter(10).paint(c, const Size.square(28));
    }
    c.restore();
  }

  /// 이름표 그림의 모양 하나: 갈색 외곽선만 (작은 그림이라 음영·하이라이트 없이)
  static void _shape(Canvas c, Path p, Color col) =>
      stickerShape(c, p, col, outline: 1.6, shade: false, highlight: false);

  static void _dot(Canvas c, Offset o, double r, Color col) =>
      _shape(c, Path()..addOval(Rect.fromCircle(center: o, radius: r)), col);

  @override
  bool shouldRepaint(GameBadgePainter old) =>
      old.kind != kind || old.ring != ring;
}
