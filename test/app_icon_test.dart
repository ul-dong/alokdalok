import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:alokdalok/branding/app_icon_painter.dart';
import 'package:alokdalok/core/palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// [AppIconPainter] 를 [px] 크기로 그려 RGBA 바이트를 돌려준다.
Future<(int, List<int>)> _rgba(
  WidgetTester t,
  int px, {
  double scale = 1,
  bool background = true,
}) async {
  final bytes = await t.runAsync(() async {
    final rec = ui.PictureRecorder();
    AppIconPainter(
      scale: scale,
      drawBackground: background,
    ).paint(Canvas(rec), Size.square(px.toDouble()));
    final image = await rec.endRecording().toImage(px, px);
    final data = await image.toByteData();
    image.dispose();
    return data!.buffer.asUint8List();
  });
  return (px, bytes!);
}

int _alpha((int, List<int>) img, int x, int y) =>
    img.$2[(y * img.$1 + x) * 4 + 3];

void main() {
  testWidgets('배경 있으면 모서리까지 불투명, 없으면 모서리는 투명', (t) async {
    final withBg = await _rgba(t, 128);
    expect(_alpha(withBg, 0, 0), 255);
    expect(_alpha(withBg, 127, 127), 255);

    final noBg = await _rgba(
      t,
      128,
      scale: AppIconPainter.adaptiveScale,
      background: false,
    );
    expect(_alpha(noBg, 0, 0), 0);
    expect(_alpha(noBg, 127, 0), 0);
    // 가운데 풍선 몸통은 그려져 있다
    expect(_alpha(noBg, 64, 50), 255);
  });

  testWidgets('어댑티브 전경은 108dp 중 66dp 안전 원 안에 들어온다', (t) async {
    const px = 432; // 108dp × 4
    final img = await _rgba(
      t,
      px,
      scale: AppIconPainter.adaptiveScale,
      background: false,
    );
    const c = px / 2;
    const safe = 33 * px / 108; // 66dp 지름의 반지름
    var maxR = 0.0;
    for (var y = 0; y < px; y++) {
      for (var x = 0; x < px; x++) {
        if (_alpha(img, x, y) == 0) continue;
        maxR = math.max(
          maxR,
          math.sqrt(math.pow(x + .5 - c, 2) + math.pow(y + .5 - c, 2)),
        );
      }
    }
    expect(maxR, greaterThan(safe * .9)); // 너무 작지도 않게
    expect(maxR, lessThanOrEqualTo(safe));
  });

  testWidgets('maskable 그림은 지름 80% 안전 원 안에 들어온다', (t) async {
    const px = 512;
    final img = await _rgba(
      t,
      px,
      scale: AppIconPainter.maskableScale,
      background: false,
    );
    for (var y = 0; y < px; y++) {
      for (var x = 0; x < px; x++) {
        if (_alpha(img, x, y) == 0) continue;
        final r = math.sqrt(
          math.pow(x + .5 - px / 2, 2) + math.pow(y + .5 - px / 2, 2),
        );
        expect(r, lessThanOrEqualTo(px * .4), reason: '($x, $y)');
      }
    }
  });

  testWidgets('32px 에서도 풍선 3개와 배경의 색이 그대로 보인다', (t) async {
    final img = await _rgba(t, 32);
    Color at(int x, int y) {
      final i = (y * 32 + x) * 4;
      return Color.fromARGB(255, img.$2[i], img.$2[i + 1], img.$2[i + 2]);
    }

    expect(at(5, 12), Palette.playNumber);
    expect(at(16, 10), Palette.playColor);
    expect(at(26, 12), Palette.panel);
    for (final (x, y) in const [(0, 0), (31, 0), (0, 31), (31, 31)]) {
      expect(at(x, y), AppIconPainter.background);
    }
  });

  test('안드로이드 배경색이 아이콘 배경과 같다', () {
    final hex = AppIconPainter.background
        .toARGB32()
        .toRadixString(16)
        .substring(2)
        .toUpperCase();
    expect(
      File('android/app/src/main/res/values/ic_launcher_background.xml')
          .readAsStringSync(),
      contains('<color name="ic_launcher_background">#$hex</color>'),
    );
  });

  testWidgets('저장된 PNG 가 지금 그림과 같다 (tool/gen_icons_test.dart 로 다시 만들기)', (
    t,
  ) async {
    const res = 'android/app/src/main/res';
    const ios = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
    for (final (path, scale, background) in const [
      ('web/favicon.png', 1.0, true),
      ('web/icons/Icon-192.png', 1.0, true),
      ('web/icons/Icon-512.png', 1.0, true),
      ('web/icons/Icon-maskable-192.png', AppIconPainter.maskableScale, true),
      ('web/icons/Icon-maskable-512.png', AppIconPainter.maskableScale, true),
      ('$res/mipmap-mdpi/ic_launcher.png', 1.0, true),
      ('$res/mipmap-xxxhdpi/ic_launcher.png', 1.0, true),
      (
        '$res/mipmap-xxxhdpi/ic_launcher_foreground.png',
        AppIconPainter.adaptiveScale,
        false,
      ),
      ('$ios/Icon-App-60x60@3x.png', 1.0, true),
      ('$ios/Icon-App-1024x1024@1x.png', 1.0, true),
    ]) {
      final (px, saved) = (await t.runAsync(() async {
        final codec = await ui.instantiateImageCodec(
          File(path).readAsBytesSync(),
        );
        final image = (await codec.getNextFrame()).image;
        final data = await image.toByteData();
        final w = image.width;
        image.dispose();
        return (w, data!.buffer.asUint8List());
      }))!;
      final now = await _rgba(t, px, scale: scale, background: background);
      // 가장자리 다듬기(안티앨리어싱) 차이는 봐주고, 눈에 띄게 다른 점만 센다
      var off = 0;
      for (var i = 0; i < saved.length; i++) {
        if ((saved[i] - now.$2[i]).abs() > 24) off++;
      }
      expect(off / saved.length, lessThan(.002), reason: path);
    }
  });

  test('iOS 아이콘은 크기가 맞고 투명이 없다', () {
    const dir = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
    final images =
        (jsonDecode(File('$dir/Contents.json').readAsStringSync())
                as Map)['images']
            as List;
    for (final i in images.cast<Map>()) {
      final png = File('$dir/${i['filename']}').readAsBytesSync();
      int u32(int o) =>
          png[o] << 24 | png[o + 1] << 16 | png[o + 2] << 8 | png[o + 3];
      final pt = double.parse((i['size'] as String).split('x').first);
      final k = int.parse((i['scale'] as String).replaceAll('x', ''));
      expect(u32(16), (pt * k).round(), reason: '${i['filename']}');
      expect(u32(20), (pt * k).round(), reason: '${i['filename']}');
      expect(png[25], 2, reason: '${i['filename']}: 알파 없는 RGB');
    }
  });

  test('앱 이름·패키지명이 한 가지로 맞춰져 있다', () {
    const pkg = 'io.github.uldong.alokdalok';
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('namespace = "$pkg"'));
    expect(gradle, contains('applicationId = "$pkg"'));
    expect(
      File(
        'android/app/src/main/kotlin/io/github/uldong/alokdalok/MainActivity.kt',
      ).readAsStringSync(),
      startsWith('package $pkg\n'),
    );
    expect(
      File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync(),
      isNot(contains('com.alokdalok')),
    );

    const res = 'android/app/src/main/res';
    expect(
      File('android/app/src/main/AndroidManifest.xml').readAsStringSync(),
      contains('android:label="@string/app_name"'),
    );
    expect(
      File('$res/values/strings.xml').readAsStringSync(),
      contains('<string name="app_name">알록달록 꼬마 놀이터</string>'),
    );
    expect(
      File('$res/values-en/strings.xml').readAsStringSync(),
      contains('<string name="app_name">Balloon Playground</string>'),
    );
    for (final n in ['ic_launcher', 'ic_launcher_round']) {
      expect(
        File('$res/mipmap-anydpi-v26/$n.xml').readAsStringSync(),
        allOf(
          contains('@color/ic_launcher_background'),
          contains('@mipmap/ic_launcher_foreground'),
        ),
      );
    }
    for (final d in ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi']) {
      expect(
        File('$res/mipmap-$d/ic_launcher_foreground.png').existsSync(),
        isTrue,
      );
    }
  });
}
