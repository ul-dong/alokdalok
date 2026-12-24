// 아이 프로필과 새 놀이가 함께 있을 때: 진행 분리, 또 하기, 지우기, 백업, v10 형제 기록.
// 그리고 한 문제의 보기 글자 크기, 큰 기기 글자에서 홈·새 놀이의 넘침.
import 'dart:convert';
import 'dart:math';

import 'package:alokdalok/app.dart';
import 'package:alokdalok/character/zodiac.dart';
import 'package:alokdalok/games/common/pick_game.dart';
import 'package:alokdalok/games/game_entry.dart';
import 'package:alokdalok/l10n/l10n.dart';
import 'package:alokdalok/screens/home_screen.dart';
import 'package:alokdalok/screens/playground_screen.dart';
import 'package:alokdalok/services/audio_service.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/services/save_data.dart';
import 'package:alokdalok/services/storage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/children.dart';
import 'l10n_screens.dart';

final _newGames = GameKind.values.skip(5).toList();

SaveData _star() => childSave('별이', Zodiac.tiger, coins: 70);
SaveData _bean() => childSave('콩이', Zodiac.rabbit, coins: 30);

/// 새 놀이마다 [stages]단계까지 깬다
Future<void> _play(GameState s, int stages) async {
  for (final g in _newGames) {
    for (var i = 1; i <= stages; i++) {
      await s.completeSession(g, i);
    }
  }
}

void _expectPlayed(GameState s, int stages) {
  for (final g in _newGames) {
    expect(s.clearedStages(g), {
      for (var i = 1; i <= stages; i++) i,
    }, reason: g.name);
    expect(s.unlockedStage(g), stages + 1, reason: g.name);
  }
}

Future<GameState> _reopen(StorageService store) async {
  final s = GameState(storage: store, audio: RecordingAudio());
  await s.load();
  return s;
}

void main() {
  tearDown(() => L10n.use(AppLanguage.fallback));

  group('아이마다 새 놀이 진행', () {
    test('바꿔도 섞이지 않고, 다시 켜도 그대로', () async {
      final store = MemoryStorage();
      final s = await family([_star(), _bean()], storage: store);
      await _play(s, 2);
      await s.rememberPlay(GameKind.clock, 3);
      await s.switchChild(2);
      _expectPlayed(s, 0);
      expect(s.lastGame, isNull, reason: '또 하기도 아이마다');
      await _play(s, 1);
      await s.rememberPlay(GameKind.money, 2);
      await s.switchChild(1);
      _expectPlayed(s, 2);
      expect((s.lastGame, s.replayStage(GameKind.clock)), (GameKind.clock, 3));
      final again = await _reopen(store);
      _expectPlayed(again, 2);
      await again.switchChild(2);
      _expectPlayed(again, 1);
      expect(again.lastGame, GameKind.money);
    });

    test('기록 지우기와 아이 지우기는 그 아이의 새 놀이만 지운다', () async {
      final s = await family([_star(), _bean()]);
      await _play(s, 2);
      await s.switchChild(2);
      await _play(s, 3);
      await s.resetAll();
      _expectPlayed(s, 0);
      await s.switchChild(1);
      _expectPlayed(s, 2);
      await s.deleteChild(1);
      expect(s.currentChild, 2);
      _expectPlayed(s, 0);
      // 지운 자리에 새로 온 아이는 처음부터
      await s.addChild();
      expect(s.currentChild, 1);
      _expectPlayed(s, 0);
    });

    test('백업 복원: 한 명일 때', () async {
      final s = await family([_star()]);
      await _play(s, 2);
      final other = await family([_bean()]);
      expect(await other.restoreBackup(s.exportBackup()), isNull);
      _expectPlayed(other, 2);
    });

    test('백업 복원: 여러 명이면 지금 아이만', () async {
      final from = await family([_bean()]);
      await _play(from, 3);
      final store = MemoryStorage();
      final s = await family([_star(), _bean()], storage: store);
      await _play(s, 1);
      await s.switchChild(2);
      expect(await s.restoreBackup(from.exportBackup()), isNull);
      _expectPlayed(s, 3);
      await s.switchChild(1);
      _expectPlayed(s, 1);
      final again = await _reopen(store);
      _expectPlayed(again, 1);
    });

    test('v10으로 저장된 둘째·셋째도 v11로 바뀌고 예전 진행은 그대로', () async {
      final store = MemoryStorage();
      String v10(SaveData d, int stage) => jsonEncode(
        d.toJson()
          ..['version'] = 10
          ..remove('plays')
          ..['numberStageUnlocked'] = stage
          ..['numberStageCleared'] = [for (var i = 1; i < stage; i++) i],
      );
      for (var i = 1; i <= 3; i++) {
        store.writeValue(StorageService.keyOf(i), v10(_star(), i + 2));
      }
      store
        ..writeValue(
          StorageService.profilesKey,
          jsonEncode({
            'current': 1,
            'order': [1, 2, 3],
          }),
        )
        ..writeValue(
          StorageService.deviceKey,
          jsonEncode({'version': 10, 'playLimitMin': 20}),
        );
      final s = await _reopen(store);
      for (final id in [2, 3, 1]) {
        expect(await s.switchChild(id), isTrue);
        expect(s.unlockedStage(GameKind.number), id + 2, reason: '$id');
        expect(s.playLimitMin, 20);
        _expectPlayed(s, 0);
        await _play(s, 1);
        final json = jsonDecode(
          store.values[StorageService.keyOf(id)]! as String,
        );
        expect(json['version'], SaveData.currentVersion);
      }
      final again = await _reopen(store);
      for (final id in [2, 3, 1]) {
        await again.switchChild(id);
        _expectPlayed(again, 1);
        expect(again.unlockedStage(GameKind.number), id + 2);
      }
    });

    testWidgets('영어에서 마지막 놀이가 한글이던 아이로 바꿔도 안전하다', (t) async {
      t.view.physicalSize = const Size(844, 390);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = await family([
        _star()..language = 'en',
        _bean()
          ..lastGame = 'hangul'
          ..lastStage = 4
          ..plays['hangul'] = (PlayProgress()..unlocked = 4),
      ]);
      await t.pumpWidget(AlokdalokApp(state: s));
      await t.pump(const Duration(seconds: 1));
      final switching = s.switchChild(2);
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(await switching, isTrue);
      expect((s.currentChild, L10n.code, s.lastGame), (2, 'en', null));
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('Hangul'), findsNothing);
      expect(t.takeException(), isNull);
      // 한국어로 돌아오면 이어서
      L10n.use(const Locale('ko'));
      expect(s.lastGame, GameKind.hangul);
      expect(s.replayStage(GameKind.hangul), 4);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 12));
    });
  });

  for (final code in ['ko', 'en']) {
    testWidgets('$code: 한 문제의 보기 글자는 모두 같은 크기', (t) async {
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = await l10nState(code);
      for (final size in const [Size(568, 320), Size(1280, 800)]) {
        t.view.physicalSize = size;
        for (final g in [GameKind.number, ...GameKind.playable(code).skip(5)]) {
          for (var id = 1; id <= g.stageCount; id++) {
            for (var seed = 0; seed < 4; seed++) {
              await t.pumpWidget(
                l10nApp(
                  s,
                  KeyedSubtree(
                    key: UniqueKey(),
                    child: gameScreen(g, id, random: Random(seed)),
                  ),
                  code,
                ),
              );
              await t.pump(const Duration(milliseconds: 300));
              // [like]를 준 글자가 보기다
              final faces = find.byWidgetPredicate(
                (w) => w is BigText && w.like.isNotEmpty,
              );
              final heights = {
                for (final e in faces.evaluate())
                  t
                      .getRect(
                        find.descendant(
                          of: find.byWidget(e.widget),
                          matching: find.byType(Text),
                        ),
                      )
                      .height
                      .toStringAsFixed(1),
              };
              expect(
                heights.length,
                faces.evaluate().isEmpty ? 0 : 1,
                reason: '$size ${g.name} $id: $heights',
              );
              if (g == GameKind.number) expect(faces, findsAtLeast(2));
            }
          }
        }
      }
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 20));
    });

    for (final size in const [
      Size(568, 320),
      Size(844, 390),
      Size(1280, 800),
    ]) {
      testWidgets('$code ${size.width.toInt()}: 기기 글자 1.3배에서 넘치지 않는다', (
        t,
      ) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        t.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        final s = await l10nState(code);
        for (final page in <Widget>[
          const HomeScreen(),
          const PlaygroundScreen(),
          for (final g in GameKind.playable(code).skip(5))
            for (var id = 1; id <= 5; id++)
              gameScreen(g, id, random: Random(id)),
        ]) {
          await t.pumpWidget(
            l10nApp(s, KeyedSubtree(key: UniqueKey(), child: page), code),
          );
          await t.pump(const Duration(milliseconds: 600));
          expect(
            MediaQuery.textScalerOf(t.element(find.byWidget(page))).scale(10),
            13,
          );
          expect(t.takeException(), isNull, reason: '$page');
        }
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 20));
      });
    }
  }
}
