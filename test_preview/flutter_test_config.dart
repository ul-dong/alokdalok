import 'dart:async';
import 'dart:io';

import 'package:alokdalok/character/friend_art.dart';
import 'package:alokdalok/character/zodiac.dart';
import 'package:alokdalok/vehicle/vehicle_art.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Color, Locale;
import 'package:flutter_test/flutter_test.dart';

/// 미리보기 그림을 실제 화면과 같게 만든다.
/// - Jua: 앱 글꼴 (실제 글자 폭으로 넘침 검사)
/// - MaterialIcons: 아이콘이 네모로 나오지 않게
/// - Roboto: 글꼴을 따로 정하지 않은 글자의 기본 글꼴
/// - 친구 그림: 24마리 서 있는 그림·앉은 그림·작은 그림
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // 한국어 기기로 돌린다 (언어 '자동'이 한국어가 되게). 영어는 테스트에서 직접 고른다.
  TestWidgetsFlutterBinding.ensureInitialized()
      .platformDispatcher
      .localesTestValue = const [
    Locale('ko', 'KR'),
  ];
  await _load('Jua', ['assets/fonts/Jua-Regular.ttf']);

  final root = _flutterRoot();
  if (root != null) {
    final fonts = '$root/bin/cache/artifacts/material_fonts';
    await _load('MaterialIcons', ['$fonts/MaterialIcons-Regular.otf']);
    await _load('Roboto', [
      '$fonts/Roboto-Regular.ttf',
      '$fonts/Roboto-Medium.ttf',
      '$fonts/Roboto-Bold.ttf',
    ]);
  }
  // 친구 그림(이미지 에셋)을 미리 풀어 둔다: 테스트 안(가짜 시간)에서는 그림이 풀리지 않는다
  await FriendArt.preload(Zodiac.values, sit: true);
  await FriendArt.preload(Zodiac.values, small: true);
  // 친구 전용 꾸미기: 꾸민 모습(큰·작은 그림)과 곁 소품
  await FriendArt.preload(
    Zodiac.values,
    look: const FriendLook(outfit: true, side: true),
  );
  await FriendArt.preload(
    Zodiac.values,
    small: true,
    look: const FriendLook(outfit: true),
  );
  // 친구 색 바꾸기: 칠하기 층 (서 있는·앉은·꾸민 그림, 큰·작은 그림)
  const tinted = FriendLook(outfit: true, tint: Color(0xFFFFFFFF));
  await FriendArt.preload(Zodiac.values, sit: true, look: tinted);
  await FriendArt.preload(Zodiac.values, sit: true, small: true, look: tinted);
  await VehicleArt.preload();
  await testMain();
}

Future<void> _load(String family, List<String> paths) async {
  final loader = FontLoader(family);
  var any = false;
  for (final p in paths) {
    final f = File(p);
    if (!f.existsSync()) continue;
    final bytes = f.readAsBytesSync();
    loader.addFont(
      Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)),
    );
    any = true;
  }
  if (any) await loader.load();
}

/// FLUTTER_ROOT 환경 변수, 없으면 dart 실행 파일 위치에서 Flutter SDK를 찾는다.
String? _flutterRoot() {
  final env = Platform.environment['FLUTTER_ROOT'];
  if (env != null && Directory(env).existsSync()) return env;
  // .../flutter/bin/cache/dart-sdk/bin/dart
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 6; i++) {
    if (File('${dir.path}/bin/flutter').existsSync()) return dir.path;
    dir = dir.parent;
  }
  return null;
}
