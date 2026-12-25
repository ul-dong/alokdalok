// 디자인 정리 확인용 미리보기 (shots/design_<화면>_<폭>.png)
// 홈, 놀이터 1·2쪽, 숫자 놀이·한글 놀이 문제, 꾸미기 상점, 내 캐릭터(빈·있음)를
// 태블릿(1024×768)과 폰 가로(740×360)에서 본다.
// 실행: flutter test test_preview/design_preview_test.dart --update-goldens
import 'dart:math';

import 'package:alokdalok/app.dart';
import 'package:alokdalok/core/app_theme.dart';
import 'package:alokdalok/games/hangul_game/hangul_game_screen.dart';
import 'package:alokdalok/games/number_game/number_game_screen.dart';
import 'package:alokdalok/screens/character_screen.dart';
import 'package:alokdalok/screens/playground_screen.dart';
import 'package:alokdalok/services/audio_service.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/services/round_memo.dart';
import 'package:alokdalok/services/storage_service.dart';
import 'package:alokdalok/shop/shop_screen.dart';
import 'package:alokdalok/widgets/common.dart';
import 'package:alokdalok/widgets/paged_grid.dart' show PageArrow;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screens_preview_test.dart' show st;

Future<void> _pump(WidgetTester t, [int n = 15]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// 탈것 없는 새 아이 (내 캐릭터 빈 화면)
Future<GameState> _fresh() async {
  final s = GameState(storage: MemoryStorage(), audio: RecordingAudio());
  await s.load();
  await s.setNickname('별이');
  return s;
}

void main() {
  final pages = <String, Widget Function()>{
    'home': () => const SizedBox(),
    'playground': () => const PlaygroundScreen(),
    'playground2': () => const PlaygroundScreen(),
    'number': () => NumberGameScreen(stageId: 2, random: Random(5)),
    'hangul': () => HangulGameScreen(stageId: 1, random: Random(3)),
    'shop': () => const ShopScreen(startWithVehicles: true),
    'shop_decor': () => const ShopScreen(),
    'character': () => const CharacterScreen(),
    'character_empty': () => const CharacterScreen(),
  };
  for (final size in const [Size(1024, 768), Size(740, 360)]) {
    for (final e in pages.entries) {
      testWidgets('design ${e.key} ${size.width}', (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final s = e.key == 'character_empty' ? await _fresh() : await st();
        if (e.key == 'home') {
          await s.rememberPlay(GameKind.number, 4);
          // 하다 만 판: 발자국 2개
          s.rounds.save(
            GameKind.number,
            s.replayStage(GameKind.number),
            RoundSnapshot(done: 2, coins: 3, stars: 2, round: Object()),
          );
        }
        await t.pumpWidget(
          e.key == 'home'
              ? AlokdalokApp(state: s)
              : AppScope(
                  state: s,
                  child: MaterialApp(
                    debugShowCheckedModeBanner: false,
                    theme: buildAppTheme(),
                    home: e.value(),
                  ),
                ),
        );
        await _pump(t);
        if (e.key == 'shop_decor') {
          // 꾸미기 탭을 눌러 친구 꾸미기 칸을 본다
          await t.tap(find.text('꾸미기').first);
          await _pump(t, 8);
        }
        if (e.key == 'playground2') {
          await t.tap(find.byType(PageArrow));
          await _pump(t, 8);
        }
        expect(t.takeException(), isNull);
        await expectLater(
          find.byType(MaterialApp).first,
          matchesGoldenFile('shots/design_${e.key}_${size.width.toInt()}.png'),
        );
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 3));
      });
    }
  }
}
