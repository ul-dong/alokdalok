// ignore_for_file: invalid_use_of_visible_for_testing_member
// 통합 확인용 주요 화면 미리보기 (shots/main_<화면>_<폭>.png)
// 다른 미리보기에 없는 화면: 결과, 내 캐릭터(옷), 상점(옷), 눈 보호 덮개
// 실행: flutter test test_preview/main_screens_preview_test.dart --update-goldens
import 'package:alokdalok/app.dart';
import 'package:alokdalok/data/item_catalog.dart';
import 'package:alokdalok/games/common/game_frame.dart';
import 'package:alokdalok/screens/character_screen.dart';
import 'package:alokdalok/services/audio_service.dart';
import 'package:alokdalok/services/eye_guard.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/services/save_data.dart';
import 'package:alokdalok/services/storage_service.dart';
import 'package:alokdalok/shop/shop_screen.dart';
import 'package:alokdalok/widgets/common.dart';
import 'package:alokdalok/core/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 정한 얼굴을 바로 돌려주는 미리보기용 카메라 (실제 창 주기로 돈다)
class _SceneSensor implements EyeSensor {
  _SceneSensor(this.face);
  FaceReading? face;
  @override
  bool keepCamera = true;
  @override
  String get mode => '미리보기';
  @override
  bool get supported => true;

  @override
  EyeDetectStats? get detectStats => null;
  @override
  Future<FaceReading?> sampleOnce({
    Duration budget = EyeRules.windowBudget,
  }) async => face;
  @override
  Future<void> stop() async {}
  @override
  double defaultDistanceCm(double size) => 1 / size;
}

Future<GameState> rich({EyeGuard? eye}) async {
  final storage = MemoryStorage();
  final d = SaveData.decode(null)
    ..cameraNoticeSeen = true
    ..coins = 120
    ..owned = {
      for (final i in ItemCatalog.all)
        if (i.price <= 20) i.id,
    };
  storage.raw = d.encode();
  final s = GameState(storage: storage, audio: RecordingAudio(), eyeGuard: eye);
  await s.load();
  await s.setNickname('별이');
  return s;
}

Future<void> _pump(WidgetTester t, [int n = 15]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Widget _app(GameState s, Widget home) => AppScope(
  state: s,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildAppTheme(),
    home: home,
  ),
);

void main() {
  for (final size in const [Size(568, 320), Size(844, 390), Size(1280, 800)]) {
    final w = size.width.toInt();

    testWidgets('character outfits $w', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      final s = await rich();
      await t.pumpWidget(_app(s, const CharacterScreen()));
      await _pump(t);
      await expectLater(
        find.byType(MaterialApp).first,
        matchesGoldenFile('shots/main_character_$w.png'),
      );
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('shop outfits $w', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      final s = await rich();
      await t.pumpWidget(_app(s, const ShopScreen()));
      await _pump(t);
      await expectLater(
        find.byType(MaterialApp).first,
        matchesGoldenFile('shots/main_shop_$w.png'),
      );
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('eye guard overlay $w', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      var now = DateTime(2026, 10, 22, 9);
      final eye = EyeGuard(now: () => now);
      final s = await rich(eye: eye);
      await t.pumpWidget(AlokdalokApp(state: s));
      await _pump(t);
      // 아주 가까운 얼굴이 3초 이어진다
      for (var i = 0; i < 4; i++) {
        eye.feed(const FaceReading(size: .9, yaw: 0, pitch: 0, roll: 0));
        now = now.add(const Duration(seconds: 1));
      }
      eye.feed(const FaceReading(size: .9, yaw: 0, pitch: 0, roll: 0));
      await _pump(t, 6);
      expect(eye.alert, EyeAlert.tooClose);
      await expectLater(
        find.byType(MaterialApp).first,
        matchesGoldenFile('shots/main_eye_guard_$w.png'),
      );
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 9));
    });

    testWidgets('home eye guard $w', (t) async {
      // 놀이 중이 아닐 때 홈에서 가까이 본다 → 창 주기대로 보고 경고 덮개
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      var now = DateTime(2026, 10, 22, 9);
      final sensor = _SceneSensor(
        const FaceReading(size: 1 / 60, yaw: 0, pitch: 0, roll: 0),
      );
      final eye = EyeGuard(sensor: sensor, now: () => now);
      final s = await rich(eye: eye);
      await t.pumpWidget(AlokdalokApp(state: s));
      await _pump(t);
      expect(eye.running, isTrue, reason: '홈에서도 켜진다');
      sensor.face = const FaceReading(size: 1 / 20, yaw: 0, pitch: 0, roll: 0);
      for (var i = 0; i < 200 && eye.alert == EyeAlert.none; i++) {
        now = now.add(const Duration(milliseconds: 100));
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(eye.alert, EyeAlert.tooClose);
      await _pump(t, 6);
      await expectLater(
        find.byType(MaterialApp).first,
        matchesGoldenFile('shots/main_home_eye_guard_$w.png'),
      );
      await eye.stop();
      eye.enabled = false;
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 9));
    });

    testWidgets('eye rest $w', (t) async {
      // 경고 중 아이가 떠나서(얼굴 10초 안 보임) 카메라를 끄고 "쉬어 가기"
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      var now = DateTime(2026, 10, 22, 9);
      final eye = EyeGuard(now: () => now);
      final s = await rich(eye: eye);
      await t.pumpWidget(AlokdalokApp(state: s));
      await _pump(t);
      for (var i = 0; i < 5; i++) {
        eye.feed(const FaceReading(size: .9, yaw: 0, pitch: 0, roll: 0));
        now = now.add(const Duration(seconds: 1));
      }
      expect(eye.alert, EyeAlert.tooClose);
      for (var i = 0; i < 11 && !eye.resting; i++) {
        now = now.add(const Duration(seconds: 1));
        eye.feed(null);
      }
      expect(eye.resting, isTrue);
      await _pump(t, 6);
      await expectLater(
        find.byType(MaterialApp).first,
        matchesGoldenFile('shots/main_eye_rest_$w.png'),
      );
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 9));
    });
  }

  // 결과 화면: 아이폰 가로(932×430, 노치·홈 막대 안전 영역 포함)까지 네 크기
  for (final (size, pad) in const [
    (Size(568, 320), FakeViewPadding()),
    (Size(844, 390), FakeViewPadding()),
    (Size(932, 430), FakeViewPadding(left: 59, right: 59, bottom: 21)),
    (Size(1280, 800), FakeViewPadding()),
  ]) {
    final w = size.width.toInt();
    // 보통 놀이(5문제)와 짝 맞추기(한 판 3장)
    for (final (name, total, stars, coins) in const [
      ('main_result', 5, 4, 9),
      ('main_result_match', 3, 2, 5),
    ]) {
      testWidgets('$name $w', (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        t.view.padding = pad;
        t.view.viewPadding = pad;
        addTearDown(t.view.reset);
        final s = await rich();
        await t.pumpWidget(
          _app(
            s,
            GameFrame(
              kind: total == 3 ? GameKind.match : GameKind.shape,
              done: total,
              total: total,
              card: const SizedBox(),
              cheer: 1,
              bubble: null,
              onReady: (_) {},
              result: SessionSummary(
                coins: coins,
                stars: stars,
                total: total,
                reward: const SessionReward(
                  complete: 3,
                  firstPlay: 5,
                  newStage: 5,
                  unlockedStage: 2,
                ),
              ),
              onReplay: () {},
              onNext: () {},
            ),
          ),
        );
        await _pump(t, 25);
        expect(t.takeException(), isNull);
        await expectLater(
          find.byType(MaterialApp).first,
          matchesGoldenFile('shots/${name}_$w.png'),
        );
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 3));
      });
    }
  }
}
