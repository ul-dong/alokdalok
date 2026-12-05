// Android 15+ edge-to-edge(targetSdk 36 에서는 끌 수 없음) 점검용 미리보기.
// 노치(가로로 들면 왼쪽)·제스처 바(아래) 여백이 있을 때 버튼이 그 밑으로 들어가지 않는지 본다.
// 큰 화면 세로 창(Android 16 은 sw600dp 이상에서 가로 고정을 무시할 수 있다)은 "돌려 주세요" 안내가 뜬다.
// 실행: flutter test test_preview/insets_preview_test.dart --update-goldens → shots/insets_*.png
import 'dart:math';

import 'package:alokdalok/app.dart';
import 'package:alokdalok/core/app_theme.dart';
import 'package:alokdalok/games/number_game/number_game_screen.dart';
import 'package:alokdalok/screens/playground_screen.dart';
import 'package:alokdalok/shop/shop_screen.dart';
import 'package:alokdalok/widgets/common.dart';
import 'package:alokdalok/widgets/screen_fit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screens_preview_test.dart' show st;

Future<void> _pump(WidgetTester t, [int n = 15]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  // 노치 44(왼쪽, 가로로 든 휴대폰), 제스처 바 24(아래) — 몰입 모드가 풀린 순간도 함께 본다
  const notch = FakeViewPadding(left: 44, bottom: 24);
  final pages = <String, Widget? Function()>{
    'home': () => null,
    'number': () => NumberGameScreen(stageId: 5, random: Random(2)),
    'shop': () => const ShopScreen(),
  };
  for (final size in const [Size(844, 390), Size(568, 320)]) {
    for (final e in pages.entries) {
      final w = size.width.toInt();
      testWidgets('insets ${e.key} $w', (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        t.view.padding = notch;
        t.view.viewPadding = notch;
        addTearDown(t.view.reset);
        final s = await st();
        final page = e.value();
        await t.pumpWidget(
          page == null
              ? AlokdalokApp(state: s)
              : AppScope(
                  state: s,
                  child: MaterialApp(
                    debugShowCheckedModeBanner: false,
                    theme: buildAppTheme(),
                    home: page,
                  ),
                ),
        );
        await _pump(t);
        expect(t.takeException(), isNull);
        await expectLater(
          find.byType(MaterialApp).first,
          matchesGoldenFile('shots/insets_${e.key}_$w.png'),
        );
        await t.pumpWidget(const SizedBox());
      });
    }
  }

  testWidgets('insets tablet portrait', (t) async {
    // Android 16 큰 화면에서 세로로 열린 경우 → 돌려 달라는 안내
    t.view.physicalSize = const Size(800, 1280);
    t.view.devicePixelRatio = 1;
    t.view.padding = const FakeViewPadding(top: 24, bottom: 24);
    addTearDown(t.view.reset);
    final s = await st();
    await t.pumpWidget(AlokdalokApp(state: s));
    await _pump(t);
    expect(find.byType(RotateHint), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp).first,
      matchesGoldenFile('shots/insets_tablet_portrait.png'),
    );
    await t.pumpWidget(const SizedBox());
  });

  // 아이폰 사파리 가로(웹): 앱이 화면 끝까지 그리고, 노치·홈 막대 여백(왼쪽·오른쪽 62, 아래 20)은
  // WebSafeArea 가 MediaQuery.padding 으로 넣는다. 주소창이 있을 때(874×339)·탭 막대까지 있을 때(874×292)·
  // 홈 화면 웹앱(874×402). 배경 장면은 여백까지 이어지고, 버튼은 여백 안쪽에 있어야 한다.
  const iphone = FakeViewPadding(left: 62, right: 62, bottom: 20);
  final webPages = <String, Widget? Function()>{
    'home': () => null,
    'playground': () => const PlaygroundScreen(),
  };
  for (final size in const [Size(874, 339), Size(874, 292), Size(874, 402)]) {
    for (final e in webPages.entries) {
      final h = size.height.toInt();
      testWidgets('insets iphone safari ${e.key} $h', (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        t.view.padding = iphone;
        t.view.viewPadding = iphone;
        addTearDown(t.view.reset);
        final s = await st();
        final page = e.value();
        await t.pumpWidget(
          page == null
              ? AlokdalokApp(state: s)
              : AppScope(
                  state: s,
                  child: MaterialApp(
                    debugShowCheckedModeBanner: false,
                    theme: buildAppTheme(),
                    // 앱과 같이 높이 340 미만이면 통째로 줄인다
                    builder: (context, child) => MinHeightScaler(child: child!),
                    home: page,
                  ),
                ),
        );
        await _pump(t);
        expect(t.takeException(), isNull);
        await expectLater(
          find.byType(MaterialApp).first,
          matchesGoldenFile('shots/insets_iphone_${e.key}_$h.png'),
        );
        await t.pumpWidget(const SizedBox());
      });
    }
  }
}
