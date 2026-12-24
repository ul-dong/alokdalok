import 'dart:convert';
import 'dart:io';

import 'package:alokdalok/character/character_view.dart';
import 'package:alokdalok/character/friend_art.dart';
import 'package:alokdalok/character/walk_view.dart';
import 'package:alokdalok/character/zodiac.dart';
import 'package:alokdalok/core/features.dart';
import 'package:alokdalok/data/item_catalog.dart';
import 'package:alokdalok/screens/bag_screen.dart';
import 'package:alokdalok/screens/character_screen.dart';
import 'package:alokdalok/services/audio_service.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/services/save_data.dart';
import 'package:alokdalok/services/storage_service.dart';
import 'package:alokdalok/shop/item_widgets.dart';
import 'package:alokdalok/shop/shop_screen.dart';
import 'package:alokdalok/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 친구 그림 이미지 에셋 (2026-12-24)과 옷 상점 닫기·코인 환불 (저장 v12)
void main() {
  group('친구 그림 에셋', () {
    test('24마리 모두 서 있는 그림이 있고, 13마리는 앉은 그림도 있다', () {
      for (final z in Zodiac.values) {
        expect(
          File(FriendArt.asset(z)).existsSync(),
          isTrue,
          reason: FriendArt.asset(z),
        );
      }
      expect(FriendArt.sitters.length, 13);
      expect(FriendArt.sitters, contains(Zodiac.horse));
      expect(
        FriendArt.sitters.where((z) => z.isDino).length,
        12,
        reason: '공룡 12마리 모두',
      );
      for (final z in FriendArt.sitters) {
        final path = FriendArt.asset(z, sit: true);
        expect(File(path).existsSync(), isTrue, reason: path);
      }
      // 앉은 그림이 없는 친구에게 남는 파일이 없다 (목록과 파일이 같다)
      final sits = Directory(FriendArt.folder)
          .listSync()
          .map((f) => f.uri.pathSegments.last)
          .where((n) => n.endsWith('_sit.webp'))
          .toSet();
      expect(sits, {for (final z in FriendArt.sitters) '${z.name}_sit.webp'});
    });

    test('그림은 WebP이고 앱 번들에 들어간다 (pubspec)', () {
      for (final z in Zodiac.values) {
        final head = File(FriendArt.asset(z)).readAsBytesSync().sublist(0, 12);
        expect(ascii.decode(head.sublist(0, 4)), 'RIFF', reason: z.name);
        expect(ascii.decode(head.sublist(8, 12)), 'WEBP', reason: z.name);
      }
      expect(
        File('pubspec.yaml').readAsStringSync(),
        contains('- ${FriendArt.folder}/'),
      );
    });

    test('발바닥은 예전 그림과 같은 땅에 선다 (여백 빼고)', () {
      // 768 x 600 그림 (여백 12px)
      final r = FriendArt.standRectOf(
        const Size(600, 768),
        FriendArt.feet,
        FriendArt.standHeight,
        maxWidth: FriendArt.maxWidth,
      );
      final pad = FriendArt.pad * r.height;
      expect(r.bottom - pad, closeTo(FriendArt.feet.dy, 1e-6));
      expect(r.height - 2 * pad, closeTo(FriendArt.standHeight, 1e-6));
      expect(r.center.dx, closeTo(FriendArt.feet.dx, 1e-6));
      // 넓은 친구(안킬로사우루스처럼)는 폭에 맞춰 줄인다
      final wide = FriendArt.standRectOf(
        const Size(1400, 768),
        FriendArt.feet,
        FriendArt.standHeight,
        maxWidth: FriendArt.maxWidth,
      );
      final wpad = FriendArt.pad * wide.height;
      expect(wide.width - 2 * wpad, closeTo(FriendArt.maxWidth, 1e-6));
      expect(wide.bottom - wpad, closeTo(FriendArt.feet.dy, 1e-6));
    });

    test('걸을 때는 정면 그대로 통통: 걸음마다 한 번 떴다가 땅에 닿는다', () {
      expect(WalkPainter.hop(0), 0);
      expect(WalkPainter.hop(.5), closeTo(0, 1e-9));
      expect(WalkPainter.hop(.25), WalkPainter.hopHeight);
      expect(WalkPainter.hop(.75), closeTo(WalkPainter.hopHeight, 1e-9));
      expect(WalkPainter.tilt(.25), -WalkPainter.tilt(.75));
    });
  });

  group('옷 상점 닫기', () {
    Future<GameState> make({int coins = 500, Set<String>? owned}) async {
      final d = SaveData.initial()
        ..nicknameChosen = true
        ..coins = coins;
      if (owned != null) d.owned = owned;
      final storage = MemoryStorage()..raw = d.encode();
      final s = GameState(storage: storage, audio: RecordingAudio());
      await s.load();
      return s;
    }

    Widget wrap(GameState s, Widget home) => AppScope(
      state: s,
      child: MaterialApp(home: home),
    );

    Future<void> settle(WidgetTester t) async {
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    test('기능 플래그는 꺼져 있다', () {
      expect(kWearablesOpen, isFalse);
    });

    for (final size in const [
      Size(568, 320),
      Size(844, 390),
      Size(1280, 800),
    ]) {
      testWidgets('상점은 탈것만, 옷 칸·테마 탭이 없다 (${size.width.toInt()})', (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final s = await make();
        await t.pumpWidget(wrap(s, const ShopScreen()));
        await settle(t);
        expect(t.takeException(), isNull);
        expect(find.byType(ItemTile), findsNothing);
        expect(find.byType(ThemeTabs), findsNothing);
        expect(find.byType(GoodsTile), findsWidgets, reason: '탈것 칸');
      });
    }

    testWidgets('내 친구 화면: 옷 칸·처음 모습 버튼 없이 내 탈것', (t) async {
      t.view.physicalSize = const Size(844, 390);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = await make();
      await s.buyVehicle('car');
      await t.pumpWidget(wrap(s, const CharacterScreen()));
      await settle(t);
      expect(t.takeException(), isNull);
      expect(find.byType(ItemTile), findsNothing);
      expect(find.byType(ThemeTabs), findsNothing);
      expect(find.byIcon(Icons.refresh_rounded), findsNothing);
      expect(find.byType(GoodsTile), findsOneWidget);
      expect(find.byType(CharacterView), findsOneWidget);
    });

    testWidgets('가방은 옷 대신 가진 탈것을 센다', (t) async {
      t.view.physicalSize = const Size(844, 390);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = await make();
      await s.buyVehicle('car');
      await t.pumpWidget(wrap(s, const BagScreen()));
      await settle(t);
      expect(t.takeException(), isNull);
      expect(find.textContaining('/ ${ItemCatalog.all.length}'), findsNothing);
      expect(find.text('1 / 7'), findsOneWidget);
    });
  });

  group('저장 v12: 옷은 산 값만큼 코인으로 돌려준다', () {
    int price(String id) => ItemCatalog.byId(id)!.price;

    test('가진 옷 값을 모두 더해 돌려주고, 가진 옷·입은 옷을 비운다. 탈것·색은 그대로', () {
      final d = SaveData.decode(
        jsonEncode({
          'version': 11,
          'nicknameChosen': true,
          'zodiac': 'trex',
          'coins': 12,
          'owned': [
            'crown_gold',
            'helmet_robot',
            'ribbon_pink',
            'car',
            'paint_red@car',
          ],
          'equipped': {'head': 'crown_gold', 'accessory': 'ribbon_pink'},
          'ride': 'car',
        }),
      );
      expect(
        d.coins,
        12 + price('crown_gold') + price('helmet_robot') + price('ribbon_pink'),
      );
      expect(d.owned, {'car', 'paint_red@car'});
      expect(d.equipped, isEmpty);
      expect(d.ride, 'car');
      expect(d.zodiac, Zodiac.trex);
    });

    test('옷이 없으면 코인은 그대로, 한 번만 돌려준다 (다시 읽어도 늘지 않는다)', () {
      final none = SaveData.decode(
        jsonEncode({
          'version': 11,
          'coins': 30,
          'owned': ['car'],
        }),
      );
      expect(none.coins, 30);
      expect(none.owned, {'car'});

      final once = SaveData.decode(
        jsonEncode({
          'version': 11,
          'coins': 0,
          'owned': ['ribbon_pink'],
        }),
      );
      expect(once.coins, price('ribbon_pink'));
      final again = SaveData.decode(once.encode());
      expect(again.coins, price('ribbon_pink'));
      expect(again.owned, isEmpty);
    });

    test('72가지를 모두 가졌어도 값을 모두 돌려준다 (코인 상한 안에서)', () {
      final all = ItemCatalog.all.map((i) => i.id).toList();
      final total = ItemCatalog.all.fold<int>(0, (a, i) => a + i.price);
      final json = SaveData.migrate({
        'version': 11,
        'coins': 3,
        'owned': all,
        'equipped': {'head': all.first},
      });
      expect(json['coins'], 3 + total);
      expect(json['owned'], isEmpty);
      expect(json['equipped'], isEmpty);
      expect(json['version'], SaveData.currentVersion);
    });

    test('기기 공통 값(코인·물건 없음)은 건드리지 않는다', () {
      final json = SaveData.migrate({'version': 11, 'language': 'ko'});
      expect(json.containsKey('coins'), isFalse);
      expect(json.containsKey('owned'), isFalse);
      expect(json.containsKey('equipped'), isFalse);
    });

    test('아이마다 따로 돌려준다 (둘째 저장값도)', () async {
      final store = MemoryStorage();
      final first = SaveData.initial()
        ..nicknameChosen = true
        ..coins = 1;
      final second = SaveData.initial()
        ..nicknameChosen = true
        ..coins = 2;
      Map<String, Object?> v11(SaveData d, List<String> owned) => {
        ...d.toJson(),
        'version': 11,
        'owned': owned,
      };
      store.raw = jsonEncode(v11(first, ['crown_gold']));
      store.values[StorageService.keyOf(2)] = jsonEncode(
        v11(second, ['helmet_robot', 'ribbon_pink']),
      );
      final s = GameState(storage: store, audio: RecordingAudio());
      await s.load();
      expect(s.coins, 1 + price('crown_gold'));
      expect(s.owned, isEmpty);
      expect(await s.switchChild(2), isTrue);
      expect(s.coins, 2 + price('helmet_robot') + price('ribbon_pink'));
      expect(s.owned, isEmpty);
    });
  });
}
