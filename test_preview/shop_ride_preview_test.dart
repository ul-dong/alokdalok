// 상점 탈것 미리보기 (2027-01-02): 안 산 탈것은 친구 없이 흐리게, 사면 바로 탄다.
// shots/shop_ride_<장면>_<너비>.png
import 'package:alokdalok/core/app_theme.dart';
import 'package:alokdalok/services/audio_service.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/services/storage_service.dart';
import 'package:alokdalok/shop/shop_screen.dart';
import 'package:alokdalok/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Finder pressable(String label) =>
    find.byWidgetPredicate((w) => w is Pressable && w.semanticLabel == label);

Future<void> wait(WidgetTester t, [int ms = 600]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  for (final size in const [Size(568, 320), Size(844, 390), Size(1280, 800)]) {
    testWidgets('안 산 소방차 고르기 → 사기 ${size.width}', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = GameState(storage: MemoryStorage(), audio: RecordingAudio());
      await s.load();
      await s.setNickname('별이');
      for (var i = 0; i < 40; i++) {
        await s.rewardCorrect(firstTry: true);
      }
      await s.buyVehicle('balloon');
      await s.setRide('balloon');
      await t.pumpWidget(
        AppScope(
          state: s,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            home: const ShopScreen(startWithVehicles: true),
          ),
        ),
      );
      await wait(t, 1000);
      await t.tap(pressable('소방차, 코인 50개'));
      await wait(t);
      await expectLater(
        find.byType(MaterialApp).first,
        matchesGoldenFile('shots/shop_ride_pick_${size.width.toInt()}.png'),
      );
      await t.tap(pressable('코인 50개로 사기'));
      await wait(t);
      await t.tap(pressable('네'));
      await wait(t, 1000);
      await expectLater(
        find.byType(MaterialApp).first,
        matchesGoldenFile('shots/shop_ride_bought_${size.width.toInt()}.png'),
      );
      await t.pumpWidget(const SizedBox());
      await wait(t);
    });
  }
}
