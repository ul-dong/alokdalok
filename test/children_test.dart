// 아이 프로필: 옛 기록 옮기기, 아이별 분리, 바꾸기 경합, 지우기, 손상 복구, 백업, 화면.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:alokdalok/app.dart';
import 'package:alokdalok/character/zodiac.dart';
import 'package:alokdalok/games/number_game/number_game_screen.dart';
import 'package:alokdalok/l10n/l10n.dart';
import 'package:alokdalok/l10n/phrases.dart';
import 'package:alokdalok/screens/children_screen.dart';
import 'package:alokdalok/screens/home_screen.dart';
import 'package:alokdalok/screens/settings_screen.dart';
import 'package:alokdalok/screens/zodiac_picker_screen.dart';
import 'package:alokdalok/services/audio_service.dart';
import 'package:alokdalok/services/child_profile.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/services/save_data.dart';
import 'package:alokdalok/services/storage_service.dart';
import 'package:alokdalok/services/voice_lines.dart';
import 'package:alokdalok/widgets/common.dart';
import 'package:alokdalok/widgets/parental_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/children.dart';

/// 쓰기를 붙잡아 두거나 실패시키는 저장소
class SlowStorage extends MemoryStorage {
  Completer<void>? hold;
  bool full = false;

  @override
  Future<void> writeValue(String key, String value) async {
    await hold?.future;
    if (full) throw StateError('저장 공간 없음');
    super.writeValue(key, value);
  }
}

SaveData saved(MemoryStorage s, int child) =>
    SaveData.decode(s.values[StorageService.keyOf(child)] as String?);

Future<GameState> reopen(StorageService storage) async {
  final s = GameState(storage: storage, audio: RecordingAudio());
  await s.load();
  return s;
}

Finder pressable(String label) =>
    find.byWidgetPredicate((w) => w is Pressable && w.semanticLabel == label);

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> solveGate(WidgetTester t) async {
  final q = t.widget<Text>(find.byKey(ParentalGate.questionKey)).data!;
  for (final d in '${ParentalGate.answerOf(q)}'.split('')) {
    await t.tap(pressable('숫자 $d'));
    await t.pump();
  }
  await settle(t);
}

void main() {
  SaveData tiger() => childSave('별이', Zodiac.tiger, coins: 70);
  SaveData rabbit() => childSave('콩이', Zodiac.rabbit, coins: 30);

  group('옛 기록 옮기기', () {
    test('프로필이 없던 저장값은 그대로 첫째 아이가 되고, 저장 자리도 그대로다', () async {
      final old = tiger().toJson()
        ..['version'] = 9
        ..remove('unlocked');
      SharedPreferences.setMockInitialValues({
        PrefsStorage.key: jsonEncode(old),
      });
      final s = await reopen(PrefsStorage());
      expect(s.children.single.id, 1);
      expect((s.nickname, s.coins, s.zodiac), ('별이', 70, Zodiac.tiger));
      await s.rewardCorrect(firstTry: true);
      // 한 명뿐이면 새 이름의 저장값을 만들지 않는다
      final p = await SharedPreferences.getInstance();
      expect(p.getKeys(), {PrefsStorage.key, PrefsStorage.backupKey});
    });

    test('둘째가 생긴 뒤에도 첫째 기록은 옛 자리에서 옛 방식으로 읽힌다', () async {
      final store = MemoryStorage();
      final s = await family([tiger()], storage: store);
      await s.addChild();
      await s.setNickname('콩이');
      await s.rewardCorrect(firstTry: true);
      final first = SaveData.decode(store.raw);
      expect((first.nickname, first.coins), ('별이', 70));
    });
  });

  group('아이별 분리', () {
    test('기기 공통으로 정한 항목은 모두 실제 저장 항목이다', () {
      final d = SaveData.initial()..eyeCalibration = .2;
      expect(d.toJson().keys, containsAll(DeviceSettings.keys));
    });

    test('기록은 따로, 설정은 함께. 다시 켜도 그대로다', () async {
      final store = MemoryStorage();
      final s = await family([tiger()], storage: store);
      await s.buyVehicle('balloon');
      await s.setPlayLimit(45);
      await s.setSfx(false);
      await s.setLanguage('en');
      final coins = s.coins;

      expect(await s.addChild(), isTrue);
      expect(s.nicknameChosen, isFalse, reason: '첫 실행처럼 친구 고르기부터');
      expect(s.owned, isEmpty);
      expect(s.cameraNoticeNeeded, isFalse, reason: '카메라 안내는 기기에 한 번');
      expect((s.playLimitMin, s.sfxOn, s.language), (45, false, 'en'));
      await s.setZodiac(Zodiac.rabbit);
      await s.setNickname('콩이');
      await s.completeSession(GameKind.number, 1);
      await s.setPlayLimit(20);

      final again = await reopen(store);
      expect((again.currentChild, again.nickname), (2, '콩이'));
      expect(await again.switchChild(1), isTrue);
      expect((again.nickname, again.coins), ('별이', coins));
      expect(again.ownsVehicle('balloon'), isTrue);
      expect(again.unlockedStage(GameKind.number), 1);
      expect(again.playLimitMin, 20, reason: '둘째로 놀 때 바꾼 제한 값');
      expect(again.children.map((c) => c.nickname), ['별이', '콩이']);
    });

    test('최대 세 명', () async {
      final s = await family([tiger(), rabbit()]);
      expect(await s.addChild(), isTrue);
      expect(s.canAddChild, isFalse);
      expect(await s.addChild(), isFalse);
      expect(s.children, hasLength(ChildProfile.maxChildren));
    });

    test('오늘 논 시간은 아이마다 세고, 바꾸는 동안 흐른 시간은 세지 않는다', () async {
      var now = DateTime(2026, 12, 5, 9);
      final s = await family([tiger(), rabbit()], now: () => now);
      await s.setPlayLimit(10);
      await s.setEyeBreak(20);
      void play(int seconds) {
        for (var i = 0; i < seconds; i++) {
          now = now.add(const Duration(seconds: 1));
          s.tickPlay();
        }
      }

      s.tickPlay();
      play(600);
      expect(s.play.limitReached, isTrue);
      await s.switchChild(2);
      expect(s.play.used, Duration.zero);
      expect(s.play.continuous, Duration.zero);
      expect(s.children.map((c) => c.timeUp), [true, false]);
      now = now.add(const Duration(seconds: 20));
      s.tickPlay();
      expect(s.play.used, Duration.zero);
      play(90);
      await s.switchChild(1);
      expect(s.play.used.inSeconds, 600, reason: '바꿨다 돌아와도 시간이 늘지 않는다');
      expect(s.play.limitReached, isTrue);
      await s.switchChild(2);
      expect(s.play.used.inSeconds, 90);
    });
  });

  group('바꾸기 경합', () {
    test('늦게 끝나는 저장은 부른 순간의 아이 자리에 쓴다', () async {
      final store = SlowStorage();
      final s = await family([tiger(), rabbit()], storage: store);
      store.hold = Completer();
      unawaited(s.rewardCorrect(firstTry: true)); // 72, 저장이 붙잡힘
      final switching = s.switchChild(2);
      unawaited(s.rewardCorrect(firstTry: true)); // 74, 바꾸는 중에 온 보상
      await pumpEventQueue();
      expect(s.currentChild, 1, reason: '앞 아이 저장이 끝나야 바뀐다');
      store.hold!.complete();
      expect(await switching, isTrue);
      await pumpEventQueue();
      expect((s.nickname, s.coins), ('콩이', 30));
      expect((saved(store, 1).nickname, saved(store, 1).coins), ('별이', 74));
      expect((saved(store, 2).nickname, saved(store, 2).coins), ('콩이', 30));
      // 바꾸는 순간의 마지막 저장이 다음 아이 자리를 스치지도 않는다
      final backup = store.values[StorageService.backupKeyOf(2)] as String;
      expect(SaveData.decode(backup).nickname, '콩이');
    });

    test('두 번 눌러도 한 번만 바뀐다', () async {
      final s = await family([tiger(), rabbit(), tiger()]);
      final r = await Future.wait([s.switchChild(2), s.switchChild(3)]);
      expect(r, [true, false]);
      expect(s.currentChild, 2);
    });

    test('앞 아이를 저장하지 못하면 바꾸지 않는다', () async {
      final store = SlowStorage();
      final s = await family([tiger(), rabbit()], storage: store);
      store.full = true;
      await s.rewardCorrect(firstTry: true);
      expect(await s.switchChild(2), isFalse);
      expect((s.nickname, s.coins), ('별이', 72));
    });

    testWidgets('놀이 도중 바꾸면 앞 아이의 화면·타이머가 다음 아이에게 보상을 주지 않는다', (t) async {
      t.view.physicalSize = const Size(844, 390);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final store = MemoryStorage();
      final s = await family([tiger(), rabbit()], storage: store);
      await t.pumpWidget(AlokdalokApp(state: s));
      await settle(t);
      t
          .state<NavigatorState>(find.byType(Navigator))
          .push(softRoute(const NumberGameScreen(stageId: 1)));
      await settle(t);
      final game = t.state(find.byType(NumberGameScreen)) as dynamic;
      // 마지막 문제를 맞히고, 끝내기 보상이 오기 전에 바꾼다
      game.done = 4;
      final answer = game.round.question.count as int;
      await t.tap(pressable('$answer').first);
      await t.pump(const Duration(milliseconds: 200));
      expect(s.coins, 72);
      final switching = s.switchChild(2);
      await settle(t);
      expect(await switching, isTrue);
      expect(find.byType(NumberGameScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
      await t.pump(const Duration(seconds: 1));
      expect((s.audio as RecordingAudio).spoken.last, '콩이, 반가워!');
      for (var i = 0; i < 30; i++) {
        await t.pump(const Duration(seconds: 1));
      }
      expect(t.takeException(), isNull);
      expect((s.coins, s.sessionsPlayed, s.lastGame), (30, 0, null));
      expect(saved(store, 1).coins, 72);
      expect(saved(store, 2).coins, 30);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 2));
    });
  });

  group('지우기', () {
    test('마지막 한 명은 지울 수 없다', () async {
      final s = await family([tiger()]);
      expect(await s.deleteChild(1), isFalse);
      expect(s.nickname, '별이');
    });

    test('지운 아이만 사라지고, 지금 아이를 지우면 남은 아이로 바뀐다', () async {
      final store = MemoryStorage();
      final s = await family([tiger(), rabbit()], storage: store);
      await s.rewardCorrect(firstTry: true); // 백업도 생긴다
      expect(await s.deleteChild(1), isTrue);
      expect((s.nickname, s.coins, s.hasSiblings), ('콩이', 30, false));
      expect(store.values.keys, isNot(contains(StorageService.keyOf(1))));
      expect(store.values.keys, isNot(contains(StorageService.backupKeyOf(1))));
      final again = await reopen(store);
      expect(again.children.single.nickname, '콩이');
      expect(again.coins, 30);
    });

    test('기록 모두 지우기는 지금 아이만, 함께 쓰는 설정은 그대로', () async {
      final store = MemoryStorage();
      final s = await family([tiger(), rabbit()], storage: store);
      await s.setPlayLimit(60);
      await s.resetAll();
      expect((s.nicknameChosen, s.playLimitMin), (false, 60));
      expect(store.values.keys, isNot(contains(StorageService.backupKeyOf(1))));
      expect(saved(store, 2).coins, 30);
      expect((await reopen(store)).children, hasLength(2));
    });
  });

  group('손상 복구', () {
    test('한 아이의 저장값이 깨져도 다른 아이는 그대로, 그 아이는 직전 백업으로', () async {
      final store = MemoryStorage();
      final s = await family([tiger(), rabbit()], storage: store);
      await s.switchChild(2);
      await s.rewardCorrect(firstTry: true); // 32
      await s.rewardCorrect(firstTry: true); // 34, 백업 32
      store.values[StorageService.keyOf(2)] = '{{깨짐';
      final again = await reopen(store);
      expect((again.nickname, again.coins), ('콩이', 32));
      store.values[StorageService.keyOf(2)] = 12345;
      store.values[StorageService.backupKeyOf(2)] = 'x';
      final lost = await reopen(store);
      expect(lost.nicknameChosen, isFalse);
      expect(await lost.switchChild(1), isTrue);
      expect((lost.nickname, lost.coins), ('별이', 70));
    });

    test('순서·기기 값 저장이 깨지거나 없어도 아이들과 설정을 되살린다', () async {
      for (final bad in ['{{깨짐', null]) {
        final store = MemoryStorage();
        final s = await family([tiger(), rabbit()], storage: store);
        await s.switchChild(2);
        await s.switchChild(1);
        await s.setPlayLimit(45);
        store.values[StorageService.profilesKey] = bad;
        store.values[StorageService.deviceKey] = bad;
        final again = await reopen(store);
        expect(again.children.map((c) => c.nickname), ['별이', '콩이']);
        expect(again.playLimitMin, 45);
      }
    });

    test('새 아이를 만들다 꺼지면(기록 쓰기 전) 앞 아이로 돌아온다', () async {
      final store = MemoryStorage();
      await family([tiger()], storage: store);
      store.values[StorageService.profilesKey] = jsonEncode({
        'current': 2,
        'order': [1, 2],
      });
      final again = await reopen(store);
      expect((again.children.length, again.nickname), (1, '별이'));
    });
  });

  group('백업', () {
    test('복원은 지금 아이의 기록만 바꾸고, 다른 아이와 기기 설정은 지킨다', () async {
      final other = await family([
        childSave('하늘', Zodiac.dragon, coins: 99)
          ..playLimitMin = 0
          ..parentGateOn = false
          ..language = 'en',
      ]);
      final code = other.exportBackup();
      final store = MemoryStorage();
      final s = await family([tiger(), rabbit()], storage: store);
      await s.switchChild(2);
      await s.setPlayLimit(15);
      expect(await s.restoreBackup(code), isNull);
      expect((s.nickname, s.coins, s.zodiac), ('하늘', 99, Zodiac.dragon));
      expect((s.playLimitMin, s.parentGateOn, s.language), (15, true, 'auto'));
      expect((saved(store, 1).nickname, saved(store, 1).coins), ('별이', 70));
      expect(saved(store, 2).nickname, '하늘');
    });

    test('백업 글자는 지금 아이의 기록이다', () async {
      final s = await family([tiger(), rabbit()]);
      await s.switchChild(2);
      final fresh = await family([]);
      expect(await fresh.restoreBackup(s.exportBackup()), isNull);
      expect((fresh.nickname, fresh.coins), ('콩이', 30));
    });
  });

  test('반기는 말은 이름이 무엇이든 녹음에 있다 (한국어·영어)', () async {
    for (final code in ['ko', 'en']) {
      L10n.use(Locale(code));
      final pack = VoicePack(
        (jsonDecode(
          File('assets/voice/$code/manifest.json').readAsStringSync(),
        ) as Map).cast<String, String>(),
      );
      final names = [...Phrases.current.randomNames, '지우', '꼬마친구'];
      for (final name in names) {
        final s = await family([tiger(), childSave(name, Zodiac.dragon)]);
        await s.switchChild(2);
        final hello = s.takeWelcome()!;
        expect(pack.plan(hello), isNotNull, reason: '$code $hello');
        expect(s.takeWelcome(), isNull);
      }
    }
    L10n.use(AppLanguage.fallback);
  });

  group('화면', () {
    Future<void> sized(WidgetTester t, Size size) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
    }

    Future<void> openSettings(WidgetTester t) async {
      t
          .state<NavigatorState>(find.byType(Navigator))
          .push(softRoute(const SettingsScreen()));
      await settle(t);
      await t.ensureVisible(find.byKey(SettingsScreen.childrenKey));
      await t.pump();
      await t.tap(find.byKey(SettingsScreen.childrenKey));
      await settle(t);
    }

    Future<void> close(WidgetTester t) async {
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 2));
    }

    for (final size in const [
      Size(568, 320),
      Size(844, 390),
      Size(1280, 800),
    ]) {
      testWidgets('추가 → 첫 실행 화면, 바꾸기, 지우기 확인 ${size.width.toInt()}', (t) async {
        await sized(t, size);
        final s = await family([tiger(), rabbit()]);
        await t.pumpWidget(AlokdalokApp(state: s));
        await settle(t);
        await openSettings(t);
        for (final f in [
          find.byKey(ChildPicker.childKey(1)),
          find.byKey(ChildrenScreen.addKey),
          find.byKey(ChildrenScreen.deleteKey(2)),
        ]) {
          expect(t.getSize(f).shortestSide, greaterThanOrEqualTo(60));
        }
        // 기기 글자 크기를 크게 해 둔 부모님 (앱은 1.3배까지 따른다)
        final device = t.platformDispatcher..textScaleFactorTestValue = 1.3;
        addTearDown(device.clearTextScaleFactorTestValue);
        // 지우기: 그대로 두기 → 남고, 지우기 → 사라진다
        await t.tap(find.byKey(ChildrenScreen.deleteKey(2)));
        await settle(t);
        expect(find.textContaining('되돌릴 수 없어요'), findsOneWidget);
        await t.tap(pressable('그대로 두기'));
        await settle(t);
        expect(s.children, hasLength(2));
        await t.tap(find.byKey(ChildrenScreen.deleteKey(2)));
        await settle(t);
        await t.tap(find.byKey(DeleteChildDialog.okKey));
        await settle(t);
        expect(s.children, hasLength(1));
        expect(find.byKey(ChildrenScreen.deleteKey(1)), findsNothing);
        expect(t.takeException(), isNull);
        device.clearTextScaleFactorTestValue();
        await t.pump();

        await t.tap(find.byKey(ChildrenScreen.addKey));
        await settle(t);
        expect(find.byType(ZodiacPickerScreen), findsOneWidget);
        expect(s.currentChild, 2);
        await s.setNickname('솜이');
        await settle(t);
        expect(find.byType(HomeScreen), findsOneWidget);
        await openSettings(t);
        await t.tap(find.byKey(ChildPicker.childKey(1)));
        await settle(t);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect((s.currentChild, s.nickname), (1, '별이'));
        await close(t);
      });
    }

    testWidgets('부모 확인을 꺼 두었어도 아이 바꾸기 앞에서는 묻는다', (t) async {
      await sized(t, const Size(844, 390));
      final s = await family([tiger(), rabbit()]);
      await s.setParentGate(false);
      await t.pumpWidget(AlokdalokApp(state: s));
      await settle(t);
      await openSettings(t);
      expect(find.byType(ChildrenScreen), findsNothing);
      await solveGate(t);
      expect(find.byType(ChildrenScreen), findsOneWidget);
      await close(t);
    });

    Future<GameState> timeUp(WidgetTester t, List<SaveData> kids) async {
      await sized(t, const Size(568, 320));
      final today = DateTime(2026, 12, 5, 9);
      kids.first
        ..playDay = '2026-12-05'
        ..playSeconds = 3600;
      final s = await family(kids, now: () => today);
      await t.pumpWidget(AlokdalokApp(state: s));
      await settle(t);
      expect(find.text('오늘은 여기까지!'), findsOneWidget);
      return s;
    }

    testWidgets('"오늘은 여기까지!"에서 부모 확인 뒤 동생으로 바꿔 이어서 논다', (t) async {
      final s = await timeUp(t, [tiger(), rabbit()]);
      await t.tap(pressable('부모님: 다른 아이로 바꾸기'));
      await settle(t);
      expect(find.byType(ChildPicker), findsNothing, reason: '부모 확인 먼저');
      await solveGate(t);
      expect(s.play.bonusMinutes, 0);
      await t.tap(find.byKey(ChildPicker.childKey(2)));
      await settle(t);
      expect(s.nickname, '콩이');
      expect(find.text('오늘은 여기까지!'), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
      await close(t);
    });

    testWidgets('한 명뿐이면 덮개에 아이 바꾸기가 없다', (t) async {
      await timeUp(t, [tiger()]);
      expect(pressable('부모님: 15분 더'), findsOneWidget);
      expect(pressable('부모님: 다른 아이로 바꾸기'), findsNothing);
      await close(t);
    });
  });
}
