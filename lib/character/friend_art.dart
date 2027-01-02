import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/paint_tint.dart';
import 'friend_decor_data.dart';
import 'zodiac.dart';

/// 친구 전용 꾸미기를 입은 모습 (2026-12-24 사용자 결정): 꾸민 모습 그림과 발 옆 곁 소품.
@immutable
class FriendLook {
  const FriendLook({this.outfit = false, this.side = false, this.tint});

  /// 꾸미기 없음
  static const bare = FriendLook();

  /// 꾸민 모습 그림(`<id>_outfit.webp`)으로 그린다
  final bool outfit;

  /// 발 옆에 곁 소품을 놓는다
  final bool side;

  /// 친구 색 바꾸기 (2027-01-02): 몸 털·피부에 칠할 색. null이면 원래 색.
  final Color? tint;

  FriendLook copyWith({bool? outfit, bool? side}) => FriendLook(
    outfit: outfit ?? this.outfit,
    side: side ?? this.side,
    tint: tint,
  );

  /// 색만 바꾼 것 ([tint] null이면 원래 색)
  FriendLook withTint(Color? tint) =>
      FriendLook(outfit: outfit, side: side, tint: tint);

  @override
  bool operator ==(Object other) =>
      other is FriendLook &&
      other.outfit == outfit &&
      other.side == side &&
      other.tint == tint;

  @override
  int get hashCode => Object.hash(outfit, side, tint);

  @override
  String toString() => 'FriendLook(outfit: $outfit, side: $side, tint: $tint)';
}

/// 친구 그림 (이미지 에셋, 2026-12-24 사양 변경). 친구와 탈것만 그림 파일이고 나머지는 코드로 그린다.
///
/// - 서 있는 정면 그림: `assets/chars/<id>.webp` (24마리 모두)
/// - 앉은 그림: `assets/chars/<id>_sit.webp` ([sitters] 13마리, 탈것 타기용)
/// - 파일은 `tool/make_char_assets.py`가 만든다: 둘레에 [pad] 비율만큼 투명 여백, 높이 768px.
/// - 친구 색 바꾸기(2027-01-02): 그림마다 칠하기 층 `<그림>_body.webp` (절반 크기, R = 밝기 몫, G = 채도 몫,
///   알파 = 몸 털·피부). 색을 고르면 바탕 그림 위에 층을 [paintMatrix]로 칠해 덮는다 (`tool/make_char_paint.py`).
/// - 친구 전용 꾸미기: 꾸민 모습 `assets/chars/<id>_outfit.webp`, 곁 소품 `assets/items/<id>_side.webp`.
///   자리는 맨몸 그림 px 좌표 자료([friendDecorSpecs])로 맞춘다 — 입고 벗어도 몸 크기·자리가 그대로다.
///
/// 그림은 한 번 풀어서(decode) 기억해 둔다. 아직 안 풀린 그림은 아무것도 그리지 않고,
/// 다 풀리면 [revision]이 바뀌어 그림을 쓰는 painter가 다시 그린다.
/// 앱은 시작할 때 지금 친구를 미리 풀어 둔다 ([preload]) — 화면이 깜빡이지 않게.
abstract final class FriendArt {
  static const folder = 'assets/chars';

  /// 그림 둘레 투명 여백 (그림 높이에 대한 비율, tool/make_char_assets.py 의 PAD / HEIGHT)
  static const double pad = 12 / 768;

  /// 작은 칸(친구 고르기 칸, 아이 카드, 탭 얼굴)에 쓰는 작은 그림 높이 (px)
  static const int smallHeight = 288;

  /// 앉은 그림이 있는 친구 (말 + 공룡 12마리)
  static const Set<Zodiac> sitters = {
    Zodiac.horse,
    Zodiac.trex,
    Zodiac.triceratops,
    Zodiac.stegosaurus,
    Zodiac.brachiosaurus,
    Zodiac.ankylosaurus,
    Zodiac.pteranodon,
    Zodiac.parasaurolophus,
    Zodiac.pachycephalosaurus,
    Zodiac.velociraptor,
    Zodiac.spinosaurus,
    Zodiac.iguanodon,
    Zodiac.dilophosaurus,
  };

  /// 캐릭터 좌표(200 x 240)에서 발바닥 가운데가 닿는 곳 (예전 그림과 같은 땅)
  static const Offset feet = Offset(100, 232);

  /// 캐릭터 좌표에서 서 있는 친구의 키(여백 뺀 그림 높이)와 가장 넓은 폭
  static const double standHeight = 200, maxWidth = 232;

  static String asset(Zodiac z, {bool sit = false}) =>
      '$folder/${z.name}${sit ? '_sit' : ''}.webp';

  /// 꾸민 모습 그림
  static String outfitAsset(Zodiac z) => '$folder/${z.name}_outfit.webp';

  /// [path] 그림의 칠하기 층 (친구 색 바꾸기)
  static String bodyAsset(String path) =>
      '${path.substring(0, path.length - 5)}_body.webp';

  /// 실제로 그리는 그림 (앉은 그림이 없는 친구는 서 있는 그림)
  static String pathOf(Zodiac z, {bool sit = false}) =>
      asset(z, sit: sit && sitters.contains(z));

  /// 곁 소품 그림
  static String sideAsset(Zodiac z) => 'assets/items/${z.name}_side.webp';

  /// 맨몸 그림 높이 (px, 꾸미기 자리 자료의 기준)
  static const double artHeight = 768;

  /// 그림이 하나 풀릴 때마다 1씩 오른다 (painter의 repaint로 쓴다)
  static final ValueNotifier<int> revision = ValueNotifier(0);

  static final Map<String, ui.Image> _images = {};
  static final Map<String, Future<void>> _loading = {};

  static String _key(Zodiac z, bool sit, bool small) =>
      '${asset(z, sit: sit && sitters.contains(z))}${small ? '@s' : ''}';

  /// 풀어 둔 그림 (없으면 풀기 시작하고 null). [sit]인데 앉은 그림이 없으면 서 있는 그림.
  /// 큰 그림이 아직이면 이미 풀어 둔 작은 그림을(작은 그림이 아직이면 큰 그림을) 대신 준다
  /// (친구 고르기에서 새 친구를 누른 순간 큰 그림이 비어 보이지 않게).
  static ui.Image? image(Zodiac z, {bool sit = false, bool small = false}) =>
      imageAt(asset(z, sit: sit && sitters.contains(z)), small: small);

  /// [path] 그림 (없으면 풀기 시작하고 null). 큰 그림이 아직이면 작은 그림을(반대도) 대신 준다.
  static ui.Image? imageAt(String path, {bool small = false}) {
    final key = '$path${small ? '@s' : ''}';
    final img = _images[key];
    if (img != null) return img;
    unawaited(_load(key));
    return _images['$path${small ? '' : '@s'}'];
  }

  /// 그림을 미리 풀어 둔다 (화면에 처음 나올 때 비어 보이지 않게)
  static Future<void> preload(
    Iterable<Zodiac> friends, {
    bool sit = false,
    bool small = false,
    FriendLook look = FriendLook.bare,
  }) => Future.wait([
    for (final z in friends) ...[
      _load(_key(z, false, small)),
      if (sit && sitters.contains(z)) _load(_key(z, true, small)),
      if (look.outfit) _load('${outfitAsset(z)}${small ? '@s' : ''}'),
      if (look.side) _load(sideAsset(z)),
      if (look.tint != null) ...[
        _load('${bodyAsset(pathOf(z))}${small ? '@s' : ''}'),
        if (sit && sitters.contains(z))
          _load('${bodyAsset(pathOf(z, sit: true))}${small ? '@s' : ''}'),
        if (look.outfit)
          _load('${bodyAsset(outfitAsset(z))}${small ? '@s' : ''}'),
      ],
    ],
  ]);

  static Future<void> _load(String key) => _loading[key] ??= _decode(key);

  static Future<void> _decode(String key) async {
    final small = key.endsWith('@s');
    final path = small ? key.substring(0, key.length - 2) : key;
    try {
      final data = await rootBundle.load(path);
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        targetHeight: small ? smallHeight : null,
      );
      final frame = await codec.getNextFrame();
      codec.dispose();
      _images[key] = frame.image;
      revision.value++;
    } catch (e) {
      // 다음에 다시 해 본다
      _loading.remove(key);
      debugPrint('FriendArt: cannot decode $path ($e)');
    }
  }

  /// [img]를 발바닥 [feet]에 세웠을 때의 자리. 여백 뺀 키 [height], 폭이 [maxWidth]보다 넓으면 줄인다.
  static Rect standRect(
    ui.Image img,
    Offset feet,
    double height, {
    double maxWidth = double.infinity,
  }) => standRectOf(
    Size(img.width.toDouble(), img.height.toDouble()),
    feet,
    height,
    maxWidth: maxWidth,
  );

  /// [standRect]의 계산 (그림 크기 [image]만으로)
  static Rect standRectOf(
    Size image,
    Offset feet,
    double height, {
    double maxWidth = double.infinity,
  }) {
    final ih = image.height, iw = image.width;
    final padPx = pad * ih;
    var k = height / (ih - 2 * padPx);
    final inner = (iw - 2 * padPx) * k;
    if (inner > maxWidth) k *= maxWidth / inner;
    final w = iw * k, h = ih * k;
    return Rect.fromLTWH(feet.dx - w / 2, feet.dy + padPx * k - h, w, h);
  }

  /// [box] 안에 다 들어가게 (여백 빼고) 가운데 아래에 맞춘 자리
  static Rect fitRect(ui.Image img, Rect box) {
    final ih = img.height.toDouble(), iw = img.width.toDouble();
    final padPx = pad * ih;
    final k = min(box.width / (iw - 2 * padPx), box.height / (ih - 2 * padPx));
    return standRect(img, box.bottomCenter, (ih - 2 * padPx) * k);
  }

  static final Paint _paint = Paint()
    ..filterQuality = FilterQuality.medium
    ..isAntiAlias = true;

  static void draw(Canvas c, ui.Image img, Rect dst) => c.drawImageRect(
    img,
    Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
    dst,
    _paint,
  );

  /// [path] 그림 [img]를 [dst]에 그리고, [tint]가 있으면 칠하기 층을 그 색으로 칠해 덮는다.
  /// 층이 아직 안 풀렸으면 원래 색으로 그린다 (풀리면 [revision]으로 다시 그린다).
  static void drawArt(
    Canvas c,
    String path,
    ui.Image img,
    Rect dst, {
    Color? tint,
    bool small = false,
  }) {
    draw(c, img, dst);
    if (tint == null) return;
    final body = imageAt(bodyAsset(path), small: small);
    if (body == null) return;
    c.drawImageRect(
      body,
      Rect.fromLTWH(0, 0, body.width.toDouble(), body.height.toDouble()),
      dst,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..isAntiAlias = true
        ..colorFilter = ColorFilter.matrix(paintMatrix(tint)),
    );
  }

  /// 캐릭터 좌표(200 x 240)에 서 있는 친구를 그린다 (발바닥 [feet]). 그림이 아직 없으면 그리지 않는다.
  /// [outfit]이면 꾸민 모습 그림 (아직 안 풀렸으면 맨몸 그림). 곁 소품은 [paintSide]로 따로 그린다.
  /// [tint]: 친구 색 바꾸기 색 (null이면 원래 색).
  static void paintStanding(
    Canvas c,
    Zodiac z, {
    bool small = false,
    bool outfit = false,
    Color? tint,
  }) {
    if (outfit) {
      final o = imageAt(outfitAsset(z), small: small);
      if (o != null) {
        drawArt(
          c,
          outfitAsset(z),
          o,
          decorRect(z, friendDecorSpecs[z]!.outfit),
          tint: tint,
          small: small,
        );
        return;
      }
    }
    final img = image(z, small: small);
    if (img == null) return;
    drawArt(
      c,
      pathOf(z),
      img,
      standRect(img, feet, standHeight, maxWidth: maxWidth),
      tint: tint,
      small: small,
    );
  }

  /// 캐릭터 좌표에 서 있는 친구의 곁 소품을 그린다 (발 옆 땅 위). 그림이 아직 없으면 그리지 않는다.
  static void paintSide(Canvas c, Zodiac z) {
    final img = imageAt(sideAsset(z));
    if (img == null) return;
    draw(c, img, decorRect(z, friendDecorSpecs[z]!.side));
  }

  /// 맨몸 그림 px 좌표의 [r]을, 맨몸 그림이 [bare] 자리에 그려질 때의 자리로 옮긴다
  static Rect mapDecor(Rect bare, Rect r) {
    final k = bare.height / artHeight;
    return Rect.fromLTWH(
      bare.left + r.left * k,
      bare.top + r.top * k,
      r.width * k,
      r.height * k,
    );
  }

  /// 캐릭터 좌표에 서 있는 친구 기준, 맨몸 그림 px 좌표 [r]의 자리
  static Rect decorRect(Zodiac z, Rect r) => mapDecor(bareStandRect(z), r);

  /// 캐릭터 좌표에 서 있는 맨몸 그림의 자리 (그림을 풀지 않아도 자료의 크기로 구한다)
  static Rect bareStandRect(Zodiac z) => standRectOf(
    Size(friendDecorSpecs[z]!.bareWidth, artHeight),
    feet,
    standHeight,
    maxWidth: maxWidth,
  );
}

/// 서 있는 친구 그림: 캐릭터 좌표 200 x 240을 칸에 맞춰(가운데) 그린다. 예전 AnimalPainter와 같은 자리.
class FriendPainter extends CustomPainter {
  FriendPainter(
    this.zodiac, {
    this.small = false,
    this.outfit = false,
    this.side = false,
    this.tint,
  }) : super(repaint: FriendArt.revision);

  final Zodiac zodiac;

  /// 친구 색 바꾸기 색 (null이면 원래 색)
  final Color? tint;

  /// 꾸민 모습 그림으로 그린다
  final bool outfit;

  /// 친구는 그리지 않고 곁 소품만 그린다 (움직이는 친구와 따로, 땅에 가만히 둔다)
  final bool side;

  /// 작은 칸용 작은 그림을 쓴다
  final bool small;

  static const Size design = Size(200, 240);

  @override
  void paint(Canvas canvas, Size size) {
    final s = min(size.width / design.width, size.height / design.height);
    canvas
      ..save()
      ..translate(
        (size.width - design.width * s) / 2,
        (size.height - design.height * s) / 2,
      )
      ..scale(s);
    if (side) {
      FriendArt.paintSide(canvas, zodiac);
    } else {
      FriendArt.paintStanding(
        canvas,
        zodiac,
        small: small,
        outfit: outfit,
        tint: tint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(FriendPainter old) =>
      old.zodiac != zodiac ||
      old.small != small ||
      old.outfit != outfit ||
      old.side != side ||
      old.tint != tint;
}

/// [box] 안에 온몸이 다 들어가게 그린다 (아이 카드·탭 얼굴처럼 작은 칸)
class FriendFitPainter extends CustomPainter {
  FriendFitPainter(this.zodiac, {this.inset = EdgeInsets.zero, this.tint})
    : super(repaint: FriendArt.revision);

  final Zodiac zodiac;
  final EdgeInsets inset;

  /// 친구 색 바꾸기 색 (null이면 원래 색)
  final Color? tint;

  @override
  void paint(Canvas canvas, Size size) {
    final img = FriendArt.image(zodiac, small: true);
    if (img == null) return;
    FriendArt.drawArt(
      canvas,
      FriendArt.pathOf(zodiac),
      img,
      FriendArt.fitRect(img, inset.deflateRect(Offset.zero & size)),
      tint: tint,
      small: true,
    );
  }

  @override
  bool shouldRepaint(FriendFitPainter old) =>
      old.zodiac != zodiac || old.inset != inset || old.tint != tint;
}

/// 친구 전용 꾸미기 칸 그림: 꾸민 모습([outfit])이면 꾸민 친구 온몸, 아니면 곁 소품을 칸 안에 다 들어가게.
class DecorThumbPainter extends CustomPainter {
  DecorThumbPainter(this.zodiac, {required this.outfit, this.tint})
    : super(repaint: FriendArt.revision);

  final Zodiac zodiac;
  final bool outfit;

  /// 꾸민 모습의 친구 색 (친구 색 바꾸기, null이면 원래 색)
  final Color? tint;

  @override
  void paint(Canvas canvas, Size size) {
    final img = outfit
        ? FriendArt.imageAt(FriendArt.outfitAsset(zodiac), small: true)
        : FriendArt.imageAt(FriendArt.sideAsset(zodiac));
    if (img == null) return;
    final iw = img.width.toDouble(), ih = img.height.toDouble();
    final k = min(size.width / iw, size.height / ih);
    final w = iw * k, h = ih * k;
    final dst = Rect.fromLTWH((size.width - w) / 2, size.height - h, w, h);
    if (outfit) {
      FriendArt.drawArt(
        canvas,
        FriendArt.outfitAsset(zodiac),
        img,
        dst,
        tint: tint,
        small: true,
      );
    } else {
      FriendArt.draw(canvas, img, dst);
    }
  }

  @override
  bool shouldRepaint(DecorThumbPainter old) =>
      old.zodiac != zodiac || old.outfit != outfit || old.tint != tint;
}
