// 눈 지킴이 멈춤 막기 (2027-01-02, 아이패드 웹에서 카메라를 허용하면 화면이 멈춤):
// 권한 묻기·창 열기가 끝나지 않아도 화면과 눈 지킴이가 계속 움직인다.
import 'dart:async';

import 'package:alokdalok/app.dart';
import 'package:alokdalok/screens/camera_notice_screen.dart';
import 'package:alokdalok/services/audio_service.dart';
import 'package:alokdalok/services/eye_guard.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/services/storage_service.dart';
import 'package:alokdalok/theme/app_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'eye_guard_test.dart' show FakeSensor, at;

/// 창을 열면 [hangs]번째까지는 끝나지 않는 카메라 (웹 인식 준비가 멈춘 것처럼)
class _HangingSensor extends FakeSensor {
  final int hangs = 1;
  int opened = 0;

  @override
  Future<FaceReading?> sampleOnce({Duration budget = EyeRules.windowBudget}) {
    opened++;
    if (opened <= hangs) return Completer<FaceReading?>().future; // 영영 안 끝남
    return Future.value(at(60));
  }
}

/// 권한만 따로 묻는 카메라 (웹·앱처럼). [ask]가 답을 정한다.
class _AskingSensor extends FakeSensor implements EyePermissionAsker {
  _AskingSensor(this.ask);
  Future<void> Function() ask;
  int asks = 0;

  @override
  Future<void> askPermission() {
    asks++;
    return ask();
  }
}

Finder _button(String label) => find.byWidgetPredicate(
  (w) => w is AppPillButton && w.semanticLabel == label,
);

void main() {
  group('창 열기가 멈추면', () {
    testWidgets('시간 제한 뒤 카메라를 놓고, 다음 창을 다시 연다', (t) async {
      var now = DateTime(2026);
      final sensor = _HangingSensor();
      final g = EyeGuard(sensor: sensor, now: () => now)..enabled = true;
      final owner = Object();
      g.showPlay(owner);
      await t.pump();
      expect(g.running, isTrue);
      expect(sensor.opened, 1);
      expect(g.windowOpen, isTrue);

      Future<void> wait(Duration d) async {
        now = now.add(d);
        await t.pump(d);
      }

      await wait(EyeRules.windowTimeout - const Duration(milliseconds: 100));
      expect(g.windowOpen, isTrue, reason: '시간 제한 전에는 기다린다');
      final stopsBefore = sensor.stops;
      await wait(const Duration(milliseconds: 200));
      expect(g.windowOpen, isFalse);
      expect(sensor.stops, stopsBefore + 1, reason: '멈춘 카메라를 놓는다');
      expect(g.running, isTrue, reason: '눈 지킴이는 멈추지 않는다');
      expect(g.error, isNull);
      expect(g.lastWindow?.outcome, EyeWindowOutcome.failed);
      expect(g.lastWindow?.message, contains('시간 초과'));
      expect(g.nextWindowAt, isNotNull, reason: '다음 창을 잡아 둔다');

      // 잠시 뒤(3초 주기) 다시 열고, 이번에는 얼굴을 본다
      await wait(EyeRules.cautionInterval);
      expect(sensor.opened, 2);
      expect(g.lastWindow?.outcome, EyeWindowOutcome.face);
      expect(g.failures, 0);

      g.hidePlay(owner);
      await g.stop();
    });
  });

  group('권한 묻기', () {
    test('권한만 묻는 센서는 창(얼굴 인식)을 열지 않고 묻기만 한다', () async {
      final s = _AskingSensor(() async {});
      final g = EyeGuard(sensor: s);
      expect(await g.requestAccess(), EyeAccess.granted);
      expect(s.asks, 1);
      expect(s.samples, 0, reason: '얼굴 인식 준비를 기다리지 않는다');
      expect(s.stops, 1, reason: '연 카메라는 바로 놓는다');
    });

    test('거부하면 denied, 잠깐 오류는 granted', () async {
      final deny = _AskingSensor(
        () async => throw const EyeSensorDenied('카메라 사용을 허용해 주세요'),
      );
      final g1 = EyeGuard(sensor: deny);
      expect(await g1.requestAccess(), EyeAccess.denied);
      expect(g1.error, isNotNull);

      final busy = _AskingSensor(() async => throw '바쁨');
      expect(await EyeGuard(sensor: busy).requestAccess(), EyeAccess.granted);
    });

    test('답이 없으면 시간 제한 뒤 unanswered, 카메라를 놓는다', () async {
      final s = _AskingSensor(() => Completer<void>().future);
      final g = EyeGuard(sensor: s);
      final r = await g.requestAccess(
        timeout: const Duration(milliseconds: 50),
      );
      expect(r, EyeAccess.unanswered);
      expect(s.stops, 1);
      expect(g.error, isNull);
    });

    test('권한만 묻지 못하는 센서도 창이 멈추면 시간 제한 뒤 끝난다', () async {
      final s = _HangingSensor();
      final g = EyeGuard(sensor: s);
      final r = await g.requestAccess(
        timeout: const Duration(milliseconds: 50),
      );
      expect(r, EyeAccess.unanswered);
    });

    testWidgets('카메라 안내: 답이 없으면 멈추지 않고 "나중에"로 넘어간다', (t) async {
      t.view.physicalSize = const Size(844, 390);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final cam = _AskingSensor(() => Completer<void>().future);
      final s = GameState(
        storage: MemoryStorage(),
        audio: RecordingAudio(),
        eyeGuard: EyeGuard(sensor: cam),
      );
      await s.load();
      await t.pumpWidget(AlokdalokApp(state: s));
      await t.pump(const Duration(milliseconds: 600));
      await t.tap(_button('허용하고 시작'));
      await t.pump();
      expect(_button('카메라 허락을 묻는 중'), findsOneWidget);
      await t.pump(EyeRules.askTimeout + const Duration(seconds: 1));
      await t.pump(const Duration(milliseconds: 300));
      expect(cam.asks, 1);
      expect(_button('카메라 허락을 묻는 중'), findsNothing, reason: '묻는 중에 멈춰 있지 않는다');
      expect(find.byType(CameraNoticeScreen), findsOneWidget);
      await t.tap(_button('확인'));
      await t.pump(const Duration(milliseconds: 600));
      expect(s.cameraPermission, 'later');
      expect(s.eye.enabled, isFalse);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 2));
    });
  });
}
