import 'dart:math';

import 'package:alokdalok/app.dart';
import 'package:alokdalok/games/color_game/color_game_screen.dart';
import 'package:alokdalok/games/number_game/number_game_screen.dart';
import 'package:alokdalok/screens/bag_screen.dart';
import 'package:alokdalok/screens/nickname_screen.dart';
import 'package:alokdalok/screens/playground_art.dart';
import 'package:alokdalok/screens/playground_screen.dart';
import 'package:alokdalok/screens/settings_screen.dart';
import 'package:alokdalok/screens/zodiac_picker_screen.dart';
import 'package:alokdalok/screens/stage_picker.dart';
import 'package:alokdalok/services/audio_service.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/services/storage_service.dart';
import 'package:alokdalok/shop/shop_screen.dart';
import 'package:alokdalok/vehicle/garage_screen.dart';
import 'package:alokdalok/data/vehicles.dart';
import 'package:alokdalok/widgets/common.dart';
import 'package:alokdalok/core/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<GameState> st() async {
  final s = GameState(storage: MemoryStorage(), audio: RecordingAudio());
  await s.load();
  await s.setNickname('별이');
  for (var i = 0; i < 60; i++) {
    await s.rewardCorrect(firstTry: true);
  }
  await s.buyVehicle('car');
  await s.buyVehicle('airplane');
  for (final (k, x, y) in [
    (StickerKind.star, .3, .62),
    (StickerKind.heart, .55, .66),
    (StickerKind.flower, .78, .64),
  ]) {
    await s.addSticker(
      'airplane',
      PlacedSticker(kind: k, color: 0xFFFFCF4D, x: x, y: y),
    );
  }
  for (var id = 1; id <= 4; id++) {
    await s.completeSession(GameKind.number, id);
  }
  for (var id = 1; id <= 2; id++) {
    await s.completeSession(GameKind.color, id);
    await s.completeSession(GameKind.shape, id);
  }
  return s;
}

void main() {
  // 놀이터 놀이 그림를 크게 모아 본다
  testWidgets('playground items', (t) async {
    t.view.physicalSize = Size(260.0 * GameKind.values.length, 300);
    t.view.devicePixelRatio = 1;
    await t.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: ColoredBox(
          color: const Color(0xFFE6F4FC),
          child: Row(
            children: [
              for (final k in GameKind.values)
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: SizedBox.square(
                    dimension: 240,
                    child: CustomPaint(painter: PlayItemPainter(k)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    await t.pump();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('shots/playground_items.png'),
    );
  });

  final pages = <String, Widget Function()>{
    'home': () => const SizedBox(),
    'home_replay': () => const SizedBox(), // 또 하기 자리 (마지막 놀이: 숫자 4단계)
    'stages': () => const StagePicker(game: GameKind.number),
    'stages_shape': () => const StagePicker(game: GameKind.shape),
    'stages_match': () => const StagePicker(game: GameKind.match),
    'playground': () => const PlaygroundScreen(),
    'number': () => NumberGameScreen(stageId: 8, random: Random(5)),
    'number5': () => NumberGameScreen(stageId: 5, random: Random(2)),
    'color5': () => const ColorGameScreen(stageId: 5),
    'garage': () => const GarageScreen(),
    'shop': () => const ShopScreen(startWithVehicles: true),
    'settings': () => const SettingsScreen(),
    'picker': () => const ZodiacPickerScreen(onboarding: true),
    'picker_dino': () => const ZodiacPickerScreen(onboarding: true),
    'nickname': () => const NicknameScreen(onboarding: true),
    'bag': () => const BagScreen(),
  };
  for (final size in const [Size(568, 320), Size(844, 390), Size(1280, 800)]) {
    for (final e in pages.entries) {
      testWidgets('${e.key} ${size.width}', (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        final s = await st();
        if (e.key == 'home_replay') await s.rememberPlay(GameKind.number, 4);
        await t.pumpWidget(
          e.key.startsWith('home')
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
        for (var i = 0; i < 15; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        if (e.key == 'picker_dino') {
          // 공룡 탭을 눌러 공룡 친구 12마리를 본다
          await t.tap(find.text('공룡'));
          for (var i = 0; i < 10; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
        }
        await expectLater(
          find.byType(MaterialApp).first,
          matchesGoldenFile('shots/${e.key}_${size.width.toInt()}.png'),
        );
        await t.pumpWidget(const SizedBox());
      });
    }
  }
}
