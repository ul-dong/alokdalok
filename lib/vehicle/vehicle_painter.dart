import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../character/friend_art.dart';
import '../character/friend_decor_data.dart';
import '../character/zodiac.dart';
import '../data/vehicles.dart';
import 'sticker_art.dart';
import 'vehicle_art.dart';

/// 탈것 그림 (이미지 에셋 [VehicleArt]). 친구와 탈것 모두 앞(보는 사람)을 본다.
///
/// 그리는 순서: 탈것 바탕(칠한 색·스티커 포함) → 친구 → 친구 앞에 오는 탈것 조각 → 유리(반투명).
/// 친구 크기는 머리 폭으로, 자리는 두 눈 가운데를 탈것 자리 가운데([VehicleArtSpec.seatX])에 맞춘다.
/// 칸마다 모든 탈것이 같은 배율([sharedScale])을 써서 친구 머리 크기가 탈것과 상관없이 같고,
/// 자리 가운데를 칸 가로 가운데에, 틀([VehicleArtSpec.frame]) 아래를 칸 아래에 놓는다 ([layout]).
class VehiclePainter extends CustomPainter {
  VehiclePainter({
    required this.vehicle,
    required this.stickers,
    VehiclePaint? paint,
    this.zodiac,
    this.outfit = false,
    this.tint,
    this.fit = false,
  }) : color = paint ?? Vehicles.defaultPaintOf(vehicle),
       super(
         repaint: Listenable.merge([VehicleArt.revision, FriendArt.revision]),
       );

  final Vehicle vehicle;
  final List<PlacedSticker> stickers;
  final VehiclePaint color;

  /// 타고 있는 친구 (null이면 빈 탈것)
  final Zodiac? zodiac;

  /// 상점·내 캐릭터 칸의 작은 그림: 탈것끼리의 크기 비율 대신 이 탈것 그림을 칸에 꽉 차게
  /// (2026-12-25 디자인 정리: 썸네일이 칸 폭의 80% 정도). 친구가 타지 않을 때만.
  final bool fit;

  /// 친구가 꾸민 모습을 입었는지. 서 있는 그림으로 타는 친구만 꾸민 모습으로 탄다
  /// (앉은 그림으로 타는 말·공룡은 앉은 맨몸 그림 그대로). 곁 소품은 타는 동안 보이지 않는다.
  final bool outfit;

  /// 타고 있는 친구의 색 (친구 색 바꾸기, null이면 원래 색)
  final Color? tint;

  /// 이 친구가 탈것에서 꾸민 모습으로 보이는지
  static bool ridesInOutfit(Zodiac z, bool outfit) =>
      outfit && !RiderSpec.of(z).sit;

  VehicleArtSpec get spec => VehicleArt.spec(vehicle.kind);

  /// 모든 탈것이 함께 쓰는 틀 크기 (탈것 그림 px): 자리 가운데에서 가장 먼 가로 거리 × 2,
  /// 틀 위에서 아래까지 가장 큰 높이. 탈것 그림은 모두 같은 크기 비율(친구 머리 폭이 같음)이라
  /// 칸마다 배율 하나를 쓰면 탈것끼리의 크기 차이와 친구 크기가 그대로 지켜진다.
  static final Size sharedFrame = () {
    var half = 0.0, h = 0.0;
    for (final k in VehicleKind.values) {
      final s = VehicleArt.spec(k);
      final f = s.frameRect;
      half = max(half, max(s.seatX - f.left, f.right - s.seatX));
      h = max(h, f.height);
    }
    return Size(half * 2, h);
  }();

  /// 칸 [size]에서 쓰는 배율 (탈것 종류와 상관없이 같다)
  static double sharedScale(Size size) =>
      min(size.width / sharedFrame.width, size.height / sharedFrame.height);

  /// 탈것 그림 px → 칸 좌표: (크기 배율, 그림 (0,0)이 놓이는 곳).
  /// 배율은 [sharedScale] (모든 탈것 같음), 자리 가운데는 칸 가로 가운데, 틀 아래는 칸 아래.
  static (double, Offset) layout(VehicleKind kind, Size size) {
    final sp = VehicleArt.spec(kind);
    final s = sharedScale(size);
    return (
      s,
      Offset(
        size.width / 2 - sp.seatX * s,
        size.height - sp.frameRect.bottom * s,
      ),
    );
  }

  /// [fit]: 탈것 그림 상자를 칸 안에 가장 크게 (가로 가운데, 아래 붙임)
  static (double, Offset) _fitLayout(VehicleArtSpec sp, Size size) {
    final s = min(size.width / sp.width, size.height / sp.height);
    return (
      s,
      Offset((size.width - sp.width * s) / 2, size.height - sp.height * s),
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
    final (s, o) = fit && zodiac == null
        ? _fitLayout(sp, size)
        : layout(vehicle.kind, size);
    canvas
      ..save()
      ..translate(o.dx, o.dy)
      ..scale(s);
    final box = Rect.fromLTWH(0, 0, sp.width, sp.height);
    _vehicle(canvas, box);
    final z = zodiac;
    final dressed = z != null && ridesInOutfit(z, outfit)
        ? FriendArt.imageAt(FriendArt.outfitAsset(z))
        : null;
    final friend = z == null
        ? null
        : dressed ?? FriendArt.image(z, sit: RiderSpec.of(z).sit);
    if (z != null && friend != null) {
      // 꾸민 모습: 맨몸 그림 자리를 구한 뒤 자료의 자리로 옮긴다 (몸·눈 자리가 맨몸과 같다)
      final rect = dressed != null
          ? FriendArt.mapDecor(
              RiderSpec.of(z).rectOn(
                sp,
                Size(friendDecorSpecs[z]!.bareWidth, FriendArt.artHeight),
              ),
              friendDecorSpecs[z]!.outfit,
            )
          : RiderSpec.of(z).rectOn(
              sp,
              Size(friend.width.toDouble(), friend.height.toDouble()),
            );
      canvas.save();
      if (sp.riderClip.isNotEmpty) {
        canvas.clipPath(ArtShape.union(sp.riderClip));
      }
      FriendArt.drawArt(
        canvas,
        dressed != null
            ? FriendArt.outfitAsset(z)
            : FriendArt.pathOf(z, sit: RiderSpec.of(z).sit),
        friend,
        rect,
        tint: tint,
      );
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
      old.outfit != outfit ||
      old.tint != tint ||
      old.fit != fit ||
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
