import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../character/friend_art.dart';
import '../character/zodiac.dart';
import '../data/vehicles.dart';
import 'sticker_art.dart';
import 'vehicle_art.dart';

/// 탈것 그림 (이미지 에셋 [VehicleArt]). 친구와 탈것 모두 앞(보는 사람)을 본다.
///
/// 그리는 순서: 탈것 바탕(칠한 색·스티커 포함) → 친구 → 친구 앞에 오는 탈것 조각 → 유리(반투명).
/// 친구 크기는 머리 폭으로, 자리는 두 눈 가운데를 탈것 자리 가운데([VehicleArtSpec.seatX])에 맞춘다.
/// 그림 전체는 [VehicleArtSpec.frame](어느 친구가 타도 다 담기는 상자, 가로 가운데 = 자리 가운데)을
/// 칸에 맞춰 가운데·아래로 놓는다 ([layout]).
class VehiclePainter extends CustomPainter {
  VehiclePainter({
    required this.vehicle,
    required this.stickers,
    VehiclePaint? paint,
    this.zodiac,
  }) : color = paint ?? Vehicles.defaultPaintOf(vehicle),
       super(
         repaint: Listenable.merge([VehicleArt.revision, FriendArt.revision]),
       );

  final Vehicle vehicle;
  final List<PlacedSticker> stickers;
  final VehiclePaint color;

  /// 타고 있는 친구 (null이면 빈 탈것)
  final Zodiac? zodiac;

  VehicleArtSpec get spec => VehicleArt.spec(vehicle.kind);

  /// 탈것 그림 px → 칸 좌표: (크기 배율, 그림 (0,0)이 놓이는 곳)
  static (double, Offset) layout(VehicleKind kind, Size size) {
    final f = VehicleArt.spec(kind).frameRect;
    final s = min(size.width / f.width, size.height / f.height);
    return (
      s,
      Offset(
        (size.width - f.width * s) / 2 - f.left * s,
        size.height - f.height * s - f.top * s,
      ),
    );
  }

  /// 칸 좌표 → 탈것 그림 px
  static Offset toImage(VehicleKind kind, Size size, Offset local) {
    final (s, o) = layout(kind, size);
    return (local - o) / s;
  }

  static final Paint _img = Paint()
    ..filterQuality = FilterQuality.medium
    ..isAntiAlias = true;

  static void _draw(Canvas c, ui.Image img, Rect dst, [Paint? p]) =>
      c.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        dst,
        p ?? _img,
      );

  bool get _defaultPaint => color.id == vehicle.defaultPaint;

  /// 칠한 탈것 + 스티커 (탈것 그림 px)
  void _vehicle(Canvas c, Rect box) {
    final k = vehicle.kind;
    final base = VehicleArt.image(k);
    if (base == null) return;
    _draw(c, base, box);
    if (!_defaultPaint) {
      for (final (layer, col) in [
        ('_body', color.body),
        if (spec.trim) ('_trim', color.trim),
      ]) {
        final img = VehicleArt.image(k, layer);
        if (img == null) continue;
        _draw(
          c,
          img,
          box,
          Paint()
            ..filterQuality = FilterQuality.medium
            ..colorFilter = ColorFilter.matrix(VehicleArt.paintMatrix(col)),
        );
      }
    }
    if (stickers.isEmpty) return;
    final mask = VehicleArt.image(k, '_stk');
    if (mask == null) return;
    // 스티커는 차체 안에서만 보인다 (스티커 자리 그림으로 오려 냄)
    c.saveLayer(box, Paint());
    final r = spec.stickerRadius;
    for (final st in stickers) {
      StickerArt.draw(c, st.kind, Color(st.color), spec.toPx(st), r);
    }
    _draw(
      c,
      mask,
      box,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..blendMode = BlendMode.dstIn,
    );
    c.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final sp = spec;
    final (s, o) = layout(vehicle.kind, size);
    canvas
      ..save()
      ..translate(o.dx, o.dy)
      ..scale(s);
    final box = Rect.fromLTWH(0, 0, sp.width, sp.height);
    _vehicle(canvas, box);
    final z = zodiac;
    final friend = z == null
        ? null
        : FriendArt.image(z, sit: RiderSpec.of(z).sit);
    if (z != null && friend != null) {
      final rect = RiderSpec.of(z)
          .rectOn(sp, Size(friend.width.toDouble(), friend.height.toDouble()));
      canvas.save();
      if (sp.riderClip.isNotEmpty) {
        canvas.clipPath(ArtShape.union(sp.riderClip));
      }
      FriendArt.draw(canvas, friend, rect);
      canvas.restore();
      // 친구 앞에 오는 탈것 조각 (계기판·바구니·창틀 등)
      canvas.save();
      canvas.clipPath(sp.frontPath());
      _vehicle(canvas, box);
      canvas.restore();
      if (sp.glass) {
        final g = VehicleArt.image(vehicle.kind, '_glass');
        if (g != null) _draw(canvas, g, box);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(VehiclePainter old) =>
      old.vehicle != vehicle ||
      old.color != color ||
      old.zodiac != zodiac ||
      !_sameStickers(old.stickers, stickers);

  static bool _sameStickers(List<PlacedSticker> a, List<PlacedSticker> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final x = a[i], y = b[i];
      if (x.kind != y.kind || x.color != y.color || x.x != y.x || x.y != y.y) {
        return false;
      }
    }
    return true;
  }
}
