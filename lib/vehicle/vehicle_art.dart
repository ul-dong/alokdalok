import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../character/zodiac.dart';
import '../data/vehicles.dart';
import 'vehicle_art_data.dart';

/// 탈것 그림 (이미지 에셋, 2026-12-24 사양 변경: 제미나이 v3 그림).
///
/// 파일은 `tool/make_vehicle_assets.py`가 만든다 (assets/vehicles/):
/// - `<kind>.webp` 바탕 그림
/// - `<kind>_body.webp`, `<kind>_trim.webp` 칠하기 층 (R = 밝기 몫, G = 채도 몫, 알파 = 칠할 곳)
/// - `<kind>_stk.webp` 스티커 자리 (알파)
/// - `<kind>_glass.webp` 친구 위에 반투명으로 덮는 유리
///
/// 자리·앞 조각·스티커 칸 같은 숫자는 [vehicleArtSpecs], 친구 자리는 [riderSpecs]
/// (`vehicle_art_data.dart`, 같은 스크립트가 만든다).
abstract final class VehicleArt {
  static const folder = 'assets/vehicles';

  /// 탈것마다 있는 그림 층
  static List<String> layers(VehicleKind k) {
    final s = spec(k);
    return ['', '_body', if (s.trim) '_trim', '_stk', if (s.glass) '_glass'];
  }

  static String asset(VehicleKind k, [String layer = '']) =>
      '$folder/${k.name}$layer.webp';

  static VehicleArtSpec spec(VehicleKind k) => vehicleArtSpecs[k]!;

  /// 그림이 하나 풀릴 때마다 1씩 오른다 (painter의 repaint로 쓴다)
  static final ValueNotifier<int> revision = ValueNotifier(0);

  static final Map<String, ui.Image> _images = {};
  static final Map<String, Future<void>> _loading = {};

  /// 풀어 둔 그림 (없으면 풀기 시작하고 null)
  static ui.Image? image(VehicleKind k, [String layer = '']) {
    final key = asset(k, layer);
    final img = _images[key];
    if (img != null) return img;
    unawaited(_load(key));
    return null;
  }

  /// 탈것 그림을 미리 풀어 둔다
  static Future<void> preload([Iterable<VehicleKind>? kinds]) => Future.wait([
    for (final k in kinds ?? VehicleKind.values)
      for (final l in layers(k)) _load(asset(k, l)),
  ]);

  static Future<void> _load(String key) => _loading[key] ??= _decode(key);

  static Future<void> _decode(String path) async {
    try {
      final data = await rootBundle.load(path);
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      final frame = await codec.getNextFrame();
      codec.dispose();
      _images[path] = frame.image;
      revision.value++;
    } catch (e) {
      _loading.remove(path);
      debugPrint('VehicleArt: cannot decode $path ($e)');
    }
  }

  /// 칠하기 층을 [color]로 칠하는 색 행렬. 층의 R = A/2, G = (B+1)/2 일 때
  /// 결과 = A * color + B * max(color) (밝기·채도 비율을 지켜 그늘·반짝임이 남는다).
  static List<double> paintMatrix(Color color) {
    final r = color.r, g = color.g, b = color.b;
    final tv = max(r, max(g, b));
    return [
      2 * r, 2 * tv, 0, 0, -255 * tv, //
      2 * g, 2 * tv, 0, 0, -255 * tv, //
      2 * b, 2 * tv, 0, 0, -255 * tv, //
      0, 0, 0, 1, 0, //
    ];
  }

  /// [paintMatrix]를 층 픽셀 하나(R, G: 0~255)에 적용한 색 (테스트·확인용)
  static Color applyPaint(int layerR, int layerG, Color color) {
    final m = paintMatrix(color);
    int ch(int row) =>
        (m[row * 5] * layerR + m[row * 5 + 1] * layerG + m[row * 5 + 4])
            .round()
            .clamp(0, 255);
    return Color.fromARGB(255, ch(0), ch(1), ch(2));
  }
}

/// 앞 조각·친구 자르기 모양 하나 (탈것 그림 px)
class ArtShape {
  const ArtShape.all() : type = 0, v = const [], _r = (0, 0, 0, 0);
  const ArtShape.below(double y) : type = 1, v = const [], _r = (0, y, 0, 0);
  const ArtShape.rect(double l, double t, double r, double b)
    : type = 2,
      v = const [],
      _r = (l, t, r, b);
  const ArtShape.circle(double cx, double cy, double r)
    : type = 3,
      v = const [],
      _r = (cx, cy, r, 0);
  const ArtShape.ellipse(double l, double t, double r, double b)
    : type = 4,
      v = const [],
      _r = (l, t, r, b);

  /// 꼭짓점 x, y, x, y …
  const ArtShape.poly(this.v) : type = 5, _r = (0, 0, 0, 0);

  final int type;
  final List<double> v;
  final (double, double, double, double) _r;

  static const double _far = 4000;

  Path path() {
    final (a, b, c, d) = _r;
    return switch (type) {
      0 => Path()..addRect(const Rect.fromLTRB(-_far, -_far, _far, _far)),
      1 => Path()..addRect(Rect.fromLTRB(-_far, b, _far, _far)),
      2 => Path()..addRect(Rect.fromLTRB(a, b, c, d)),
      3 => Path()..addOval(Rect.fromCircle(center: Offset(a, b), radius: c)),
      4 => Path()..addOval(Rect.fromLTRB(a, b, c, d)),
      _ =>
        Path()..addPolygon([
          for (var i = 0; i + 1 < v.length; i += 2) Offset(v[i], v[i + 1]),
        ], true),
    };
  }

  static Path union(List<ArtShape> shapes) {
    var p = Path();
    for (final s in shapes) {
      p = Path.combine(PathOperation.union, p, s.path());
    }
    return p;
  }
}

/// 탈것 하나의 그림 자료 (탈것 그림 px)
class VehicleArtSpec {
  const VehicleArtSpec({
    required this.width,
    required this.height,
    required this.seatX,
    required this.neckY,
    this.riderScale = 1.0,
    required this.frame,
    required this.front,
    this.frontMinus = const [],
    this.riderClip = const [],
    required this.glass,
    required this.trim,
    required this.stickerRadius,
    required this.stickerArea,
    required this.stickerCell,
    required this.stickerCells,
  });

  final double width, height;

  /// 친구 두 눈 가운데가 오는 x (창·해치·조종석·바구니 가운데)
  final double seatX;

  /// 친구 목이 오는 y
  final double neckY;

  /// 친구 크기 배율 (창이 작은 탈것은 친구를 조금 작게: 소방차). 목 자리·눈 가운데는 그대로
  final double riderScale;

  /// 탈것 + 어느 친구가 타도 다 담기는 상자 (왼, 위, 오른, 아래). 가로 가운데 = [seatX]
  final (double, double, double, double) frame;

  /// 친구 앞에 다시 그리는 곳 = [front] 합 − [frontMinus] 합
  final List<ArtShape> front;
  final List<ArtShape> frontMinus;

  /// 친구가 보이는 곳 (비어 있으면 다 보임)
  final List<ArtShape> riderClip;
  final bool glass;
  final bool trim;

  /// 스티커 반지름
  final double stickerRadius;

  /// 스티커 가운데를 놓을 수 있는 곳의 상자
  final (double, double, double, double) stickerArea;

  /// 스티커 가운데를 놓을 수 있는 칸 ('#'), 칸 한 변 [stickerCell]
  final double stickerCell;
  final List<String> stickerCells;

  Rect get frameRect {
    final (l, t, r, b) = frame;
    return Rect.fromLTRB(l, t, r, b);
  }

  Rect get stickerAreaRect {
    final (l, t, r, b) = stickerArea;
    return Rect.fromLTRB(l, t, r, b);
  }

  Path frontPath() => frontMinus.isEmpty
      ? ArtShape.union(front)
      : Path.combine(
          PathOperation.difference,
          ArtShape.union(front),
          ArtShape.union(frontMinus),
        );

  /// 그림 px [p]에 스티커 가운데를 놓을 수 있는지
  bool canPlace(Offset p) {
    final gx = (p.dx / stickerCell).floor(), gy = (p.dy / stickerCell).floor();
    if (gy < 0 || gy >= stickerCells.length) return false;
    final row = stickerCells[gy];
    return gx >= 0 && gx < row.length && row.codeUnitAt(gx) == 0x23; // '#'
  }

  /// [p]에서 가장 가까운 놓을 수 있는 칸 가운데
  Offset snap(Offset p) {
    if (canPlace(p)) return p;
    var best = stickerAreaRect.center;
    var bd = double.infinity;
    for (var gy = 0; gy < stickerCells.length; gy++) {
      final row = stickerCells[gy];
      for (var gx = 0; gx < row.length; gx++) {
        if (row.codeUnitAt(gx) != 0x23) continue;
        final c = Offset((gx + .5) * stickerCell, (gy + .5) * stickerCell);
        final d = (c - p).distanceSquared;
        if (d < bd) {
          bd = d;
          best = c;
        }
      }
    }
    return best;
  }

  /// 스티커 비율 좌표 ↔ 그림 px
  Offset toPx(PlacedSticker s) => Offset(s.x * width, s.y * height);
  Offset toRatio(Offset px) => Offset(px.dx / width, px.dy / height);
}

/// 친구 하나가 탈 때 쓰는 그림 자료. 비율은 친구 그림(`assets/chars/<id>[_sit].webp`)의 폭·높이 기준
class RiderSpec {
  const RiderSpec({
    required this.sit,
    required this.eyeX,
    required this.neckY,
    required this.height,
  });

  /// 앉은 그림을 쓰는지
  final bool sit;

  /// 두 눈 가운데 x (그림 폭 비율)
  final double eyeX;

  /// 목 y (그림 높이 비율)
  final double neckY;

  /// 그림 전체 높이 (탈것 그림 px). 머리 폭이 모든 친구에서 같아지는 크기
  final double height;

  static RiderSpec of(Zodiac z) => riderSpecs[z]!;

  /// 친구 그림([imageSize])을 [vehicle]에 태울 때의 자리 (탈것 그림 px)
  Rect rectOn(VehicleArtSpec vehicle, Size imageSize) {
    final h = height * vehicle.riderScale;
    final w = h * imageSize.width / imageSize.height;
    return Rect.fromLTWH(
      vehicle.seatX - eyeX * w,
      vehicle.neckY - neckY * h,
      w,
      h,
    );
  }
}

/// 스티커 붙이기 규칙 (탈것 꾸미기)
enum StickerTap {
  /// 새로 붙임
  added,

  /// 겹친 스티커를 새 스티커로 바꿈
  replaced,

  /// 같은 스티커를 눌러서 뗌
  removed,

  /// 붙일 수 없는 곳
  outside,

  /// 더 붙일 자리가 없음 ([Vehicles.maxStickers])
  full,
}

abstract final class StickerRules {
  /// [list]에 [s]를 붙인다 (스티커 비율 좌표). 결과 목록과 무엇을 했는지.
  /// - 붙은 스티커를 같은 모양으로 누르면 뗀다.
  /// - 다른 스티커와 겹치게 붙이면 겹친 스티커를 덮어쓴다 (겹친 것은 없어진다).
  static (List<PlacedSticker>, StickerTap) tap(
    List<PlacedSticker> list,
    PlacedSticker s,
    VehicleArtSpec spec,
  ) {
    final p = spec.toPx(s);
    final r = spec.stickerRadius;
    // 1) 붙은 스티커 위를 눌렀나 (손가락이 조금 빗나가도)
    var hit = -1;
    var hd = r * 1.1;
    for (var i = 0; i < list.length; i++) {
      final d = (spec.toPx(list[i]) - p).distance;
      if (d < hd) {
        hd = d;
        hit = i;
      }
    }
    if (hit >= 0 && list[hit].kind == s.kind) {
      return ([...list]..removeAt(hit), StickerTap.removed);
    }
    if (hit < 0 && !spec.canPlace(p)) return (list, StickerTap.outside);
    // 2) 겹치는 스티커는 모두 덮어쓴다 (붙은 스티커 위면 그 자리에 그대로)
    final at = hit >= 0 ? list[hit] : null;
    final put = at == null
        ? s
        : PlacedSticker(kind: s.kind, color: s.color, x: at.x, y: at.y);
    final pp = spec.toPx(put);
    final keep = [
      for (final o in list)
        if ((spec.toPx(o) - pp).distance >= r * 1.7) o,
    ];
    if (keep.length < list.length) return ([...keep, put], StickerTap.replaced);
    if (list.length >= Vehicles.maxStickers) return (list, StickerTap.full);
    return ([...list, put], StickerTap.added);
  }
}
