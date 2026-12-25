import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:alokdalok/character/character_view.dart';
import 'package:alokdalok/character/friend_art.dart';
import 'package:alokdalok/character/friend_decor_data.dart';
import 'package:alokdalok/character/zodiac.dart';
import 'package:alokdalok/core/economy.dart';
import 'package:alokdalok/data/friend_decor.dart';
import 'package:alokdalok/data/vehicles.dart';
import 'package:alokdalok/l10n/ko/voice_lines_ko.dart';
import 'package:alokdalok/screens/character_screen.dart';
import 'package:alokdalok/services/audio_service.dart';
import 'package:alokdalok/services/backup_code.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/services/save_data.dart';
import 'package:alokdalok/services/storage_service.dart';
import 'package:alokdalok/shop/item_widgets.dart';
import 'package:alokdalok/shop/shop_screen.dart';
import 'package:alokdalok/vehicle/vehicle_art.dart';
import 'package:alokdalok/vehicle/vehicle_painter.dart';
import 'package:alokdalok/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 친구 전용 꾸미기 (2026-12-24 사용자 결정): 친구마다 꾸민 모습(60코인)과 곁 소품(40코인).
/// 놀이 코인으로만 사고, 그 친구만 입는다. 저장 v14.

Future<GameState> make({int coins = 0, Zodiac zodiac = Zodiac.tiger}) async {
  final s = GameState(storage: MemoryStorage(), audio: RecordingAudio());
  await s.load();
  await s.setNickname('별이');
  await s.setZodiac(zodiac);
  // 코인은 놀이로만: 정답 보상을 여러 번 받는다 (한 번에 2개)
  while (s.coins < coins) {
    await s.rewardCorrect(firstTry: true);
  }
  return s;
}

List<String> spoken(GameState s) => (s.audio as RecordingAudio).spoken;

Widget wrap(GameState s, Widget home) => AppScope(
  state: s,
  child: MaterialApp(home: home),
);

Future<void> settle(WidgetTester t, [int ms = 600]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder pressable(String label) =>
    find.byWidgetPredicate((w) => w is Pressable && w.semanticLabel == label);

FriendDecor outfit(Zodiac z) => FriendDecors.of(z, DecorKind.outfit);
FriendDecor side(Zodiac z) => FriendDecors.of(z, DecorKind.side);

const sizes = [Size(568, 320), Size(844, 390), Size(1280, 800)];

void main() {
  group('꾸미기 목록', () {
    test('24마리 x 2가지, 꾸민 모습 60코인 · 곁 소품 40코인', () {
      expect(FriendDecors.all.length, 48);
      expect(FriendDecors.all.map((d) => d.id).toSet().length, 48);
      for (final z in Zodiac.values) {
        final two = FriendDecors.forFriend(z);
        expect(two.map((d) => d.kind), [DecorKind.outfit, DecorKind.side]);
        expect(two.every((d) => d.zodiac == z), isTrue);
        expect(outfit(z).price, 60);
        expect(side(z).price, 40);
        expect(outfit(z).nameKo, '꾸민 모습');
      }
    });

    test('곁 소품 이름 (사용자 목록)', () {
      expect(FriendDecors.sideNamesKo, {
        Zodiac.rat: '치즈',
        Zodiac.ox: '클로버',
        Zodiac.tiger: '복주머니',
        Zodiac.rabbit: '당근',
        Zodiac.dragon: '여의주',
        Zodiac.snake: '버섯',
        Zodiac.horse: '사과',
        Zodiac.sheep: '털실',
        Zodiac.monkey: '바나나',
        Zodiac.rooster: '마이크',
        Zodiac.dog: '뼈다귀',
        Zodiac.pig: '딸기',
        Zodiac.trex: '쿠키',
        Zodiac.triceratops: '물뿌리개',
        Zodiac.stegosaurus: '화분',
        Zodiac.brachiosaurus: '가방',
        Zodiac.pteranodon: '종이비행기',
        Zodiac.parasaurolophus: '나팔',
        Zodiac.spinosaurus: '물고기',
        Zodiac.iguanodon: '축구공',
        Zodiac.dilophosaurus: '우산',
        Zodiac.velociraptor: '운동화',
        Zodiac.pachycephalosaurus: '블록',
        Zodiac.ankylosaurus: '북',
      });
    });

    test('id로 찾기: 저장 id만 받고 이상한 값은 null', () {
      for (final d in FriendDecors.all) {
        final back = FriendDecors.byId(d.id)!;
        expect((back.zodiac, back.kind), (d.zodiac, d.kind));
      }
      for (final bad in [null, '', 'tiger', 'tiger_hat', 'cat_outfit', 7]) {
        expect(FriendDecors.byId(bad), isNull, reason: '$bad');
      }
    });

    test('이름은 모두 녹음 목록에 있다', () {
      final lines = KoVoiceLines.all().toSet();
      for (final d in FriendDecors.all) {
        expect(lines, contains(d.nameKo));
      }
    });
  });

  group('그림 파일과 자리', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('꾸민 모습·곁 소품 WebP가 모두 있고 앱 번들에 들어간다', () {
      for (final z in Zodiac.values) {
        for (final p in [FriendArt.outfitAsset(z), FriendArt.sideAsset(z)]) {
          final f = File(p);
          expect(f.existsSync(), isTrue, reason: p);
          final head = f.readAsBytesSync().sublist(0, 12);
          expect(ascii.decode(head.sublist(8, 12)), 'WEBP', reason: p);
        }
        expect(friendDecorSpecs[z], isNotNull, reason: z.name);
      }
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('- assets/chars/'));
      expect(pubspec, contains('- assets/items/'));
    });

    test('자료의 맨몸 폭은 맨몸 그림 크기와 같고, 꾸민 그림 비율은 자리 비율과 같다', () async {
      Future<Size> sizeOf(String path) async {
        final codec = await ui.instantiateImageCodec(
          File(path).readAsBytesSync(),
        );
        final f = await codec.getNextFrame();
        final s = Size(f.image.width.toDouble(), f.image.height.toDouble());
        f.image.dispose();
        return s;
      }

      for (final z in Zodiac.values) {
        final spec = friendDecorSpecs[z]!;
        final bare = await sizeOf(FriendArt.asset(z));
        expect(bare.height, FriendArt.artHeight, reason: z.name);
        expect(bare.width, spec.bareWidth, reason: z.name);
        final o = await sizeOf(FriendArt.outfitAsset(z));
        expect(o.width, closeTo(spec.outfit.width, 1), reason: z.name);
        expect(o.height, closeTo(spec.outfit.height, 1), reason: z.name);
        final side = await sizeOf(FriendArt.sideAsset(z));
        expect(side.height, lessThanOrEqualTo(256), reason: z.name);
        expect(
          side.width / side.height,
          closeTo(spec.side.width / spec.side.height, .02),
          reason: z.name,
        );
      }
    });

    test('입고 벗어도 몸이 뛰지 않는다: 발 줄이 같고, 몸 크기가 비슷하다', () {
      final pad = FriendArt.pad * FriendArt.artHeight; // 12px
      for (final z in Zodiac.values) {
        final spec = friendDecorSpecs[z]!;
        // 꾸민 그림의 발 줄(아래 여백 위) = 맨몸 그림의 발 줄
        expect(
          spec.outfit.bottom - pad,
          closeTo(FriendArt.artHeight - pad, 1),
          reason: z.name,
        );
        // 모자로 키는 늘 수 있어도 몸이 작아지지 않는다 (같은 px 배율)
        expect(
          spec.outfit.height,
          greaterThanOrEqualTo(FriendArt.artHeight * .97),
          reason: z.name,
        );
        expect(
          spec.outfit.height,
          lessThan(FriendArt.artHeight * 1.25),
          reason: z.name,
        );
        // 가로 가운데도 맨몸과 거의 같다
        expect(
          spec.outfit.center.dx,
          closeTo(spec.bareWidth / 2, spec.bareWidth * .08),
          reason: z.name,
        );
      }
    });

    test('곁 소품은 발 옆 땅 위: 친구 키의 1/3쯤, 아래가 발 줄', () {
      const inner = 768.0 - 24;
      for (final z in Zodiac.values) {
        final s = friendDecorSpecs[z]!.side;
        expect(s.height, closeTo(inner * .32, 5), reason: z.name);
        expect(s.bottom, closeTo(768 - 12, 20), reason: z.name);
      }
    });

    test('캐릭터 좌표: 꾸민 모습은 맨몸과 같은 배율로 그린다', () {
      for (final z in Zodiac.values) {
        final bare = FriendArt.bareStandRect(z);
        final o = FriendArt.decorRect(z, friendDecorSpecs[z]!.outfit);
        final k = bare.height / FriendArt.artHeight;
        expect(o.width, closeTo(friendDecorSpecs[z]!.outfit.width * k, 1e-6));
        // 발 줄은 [FriendArt.feet]
        expect(
          o.bottom - FriendArt.pad * FriendArt.artHeight * k,
          closeTo(FriendArt.feet.dy, 1),
          reason: z.name,
        );
      }
    });
  });

  group('사기·입기 규칙', () {
    test('코인이 모자라면 살 수 없고 코인도 줄지 않는다', () async {
      final s = await make(coins: 50);
      final before = s.coins;
      expect(before, lessThan(60));
      expect(
        await s.buyDecor(outfit(Zodiac.tiger)),
        PurchaseResult.notEnoughCoins,
      );
      expect(s.coins, before);
      expect(s.ownsDecor(outfit(Zodiac.tiger)), isFalse);
      expect(s.lookOf(Zodiac.tiger), FriendLook.bare);
    });

    test('놀이 코인으로 사면 값만큼 줄고, 바로 입는다. 두 번 사지 않는다', () async {
      final s = await make(coins: 90);
      final c = s.coins;
      expect(await s.buyDecor(outfit(Zodiac.tiger)), PurchaseResult.ok);
      expect(s.coins, c - 60);
      expect(s.ownsDecor(outfit(Zodiac.tiger)), isTrue);
      expect(s.lookOf(Zodiac.tiger), const FriendLook(outfit: true));
      expect(
        await s.buyDecor(outfit(Zodiac.tiger)),
        PurchaseResult.alreadyOwned,
      );
      expect(s.coins, c - 60);
      expect(
        await s.buyDecor(side(Zodiac.tiger)),
        PurchaseResult.notEnoughCoins,
      );
      expect(s.coins, c - 60);
    });

    test('다른 친구의 꾸미기는 살 수도 입을 수도 없다', () async {
      final s = await make(coins: 200);
      final c = s.coins;
      expect(await s.buyDecor(outfit(Zodiac.rat)), PurchaseResult.unknownItem);
      expect(s.coins, c);
      expect(await s.toggleDecor(outfit(Zodiac.rat)), isFalse);
      expect(s.lookOf(Zodiac.rat), FriendLook.bare);
    });

    test('입기 / 벗기, 친구를 바꾸면 그 친구 모습으로 (산 것은 그대로)', () async {
      final s = await make(coins: 200);
      await s.buyDecor(side(Zodiac.tiger));
      expect(s.lookOf(Zodiac.tiger), const FriendLook(side: true));
      expect(await s.toggleDecor(side(Zodiac.tiger)), isTrue);
      expect(s.lookOf(Zodiac.tiger), FriendLook.bare);
      expect(s.ownsDecor(side(Zodiac.tiger)), isTrue);
      await s.toggleDecor(side(Zodiac.tiger));
      expect(s.wearsDecor(side(Zodiac.tiger)), isTrue);

      await s.setZodiac(Zodiac.rabbit);
      expect(s.lookOf(Zodiac.rabbit), FriendLook.bare);
      // 호랑이 것은 토끼일 때 벗길 수 없다
      expect(await s.toggleDecor(side(Zodiac.tiger)), isFalse);
      await s.setZodiac(Zodiac.tiger);
      expect(s.lookOf(Zodiac.tiger), const FriendLook(side: true));
    });

    test('틀려도 코인은 줄지 않는다 (꾸미기를 산 뒤에도)', () async {
      final s = await make(coins: 70);
      await s.buyDecor(outfit(Zodiac.tiger));
      final c = s.coins;
      await s.rewardCorrect(firstTry: false);
      expect(s.coins, c + Economy.correctAfterRetry);
    });
  });

  group('저장 v14', () {
    test('버전 14, v13 저장값은 꾸미기 없이 옮긴다', () {
      expect(SaveData.currentVersion, greaterThanOrEqualTo(14));
      final json = SaveData.migrate({
        'version': 13,
        'nicknameChosen': true,
        'coins': 33,
        'owned': ['car'],
        'ride': 'car',
      });
      expect(json['version'], SaveData.currentVersion);
      expect(json['decor'], isEmpty);
      expect(json['decorOn'], isEmpty);
      final d = SaveData.fromJson(json);
      expect(d.decor, isEmpty);
      expect(d.coins, 33);
      expect(d.owned, {'car'});
    });

    test('기기 공통 값(물건 없음)에는 넣지 않는다', () {
      final json = SaveData.migrate({'version': 13, 'language': 'ko'});
      expect(json.containsKey('decor'), isFalse);
    });

    test('가진 것·입은 것을 저장하고 다시 읽는다. 없는 id·안 가진 것을 입은 값은 버린다', () {
      final d = SaveData.decode(
        jsonEncode({
          'version': 14,
          'nicknameChosen': true,
          'owned': [],
          'decor': ['tiger_outfit', 'rat_side', 'cat_outfit', 3],
          'decorOn': ['tiger_outfit', 'rat_outfit', 'nope'],
        }),
      );
      expect(d.decor, {'tiger_outfit', 'rat_side'});
      expect(d.decorOn, {'tiger_outfit'});
      final again = SaveData.decode(d.encode());
      expect(again.decor, d.decor);
      expect(again.decorOn, d.decorOn);
    });

    test('백업 글자로 옮겨도 그대로', () async {
      final s = await make(coins: 100);
      await s.buyDecor(outfit(Zodiac.tiger));
      final d = SaveData.decode((s.storage as MemoryStorage).raw);
      final back = BackupCode.decode(BackupCode.encode(d));
      expect(back.ok, isTrue);
      expect(back.data!.decor, {'tiger_outfit'});
      expect(back.data!.decorOn, {'tiger_outfit'});
    });

    test('저장소에 남아 다시 켜도 입고 있다', () async {
      final store = MemoryStorage();
      final s = GameState(storage: store, audio: RecordingAudio());
      await s.load();
      while (s.coins < 40) {
        await s.rewardCorrect(firstTry: true);
      }
      await s.buyDecor(side(s.zodiac));
      final s2 = GameState(storage: store, audio: RecordingAudio());
      await s2.load();
      expect(s2.lookOf(s2.zodiac), const FriendLook(side: true));
    });
  });

  group('탈것에 탈 때', () {
    test('앉은 그림으로 타는 친구(말·공룡)는 맨몸, 서서 타는 친구는 꾸민 모습', () {
      for (final z in Zodiac.values) {
        final sits = RiderSpec.of(z).sit;
        expect(VehiclePainter.ridesInOutfit(z, true), !sits, reason: z.name);
        expect(VehiclePainter.ridesInOutfit(z, false), isFalse);
      }
      expect(VehiclePainter.ridesInOutfit(Zodiac.horse, true), isFalse);
      expect(VehiclePainter.ridesInOutfit(Zodiac.tiger, true), isTrue);
    });

    test('꾸민 모습으로 타도 몸·눈 자리는 맨몸과 같은 배율', () {
      final car = VehicleArt.spec(VehicleKind.car);
      for (final z in Zodiac.values.where((z) => !RiderSpec.of(z).sit)) {
        final spec = friendDecorSpecs[z]!;
        final bare = RiderSpec.of(z)
            .rectOn(car, Size(spec.bareWidth, FriendArt.artHeight));
        final o = FriendArt.mapDecor(bare, spec.outfit);
        final k = bare.height / FriendArt.artHeight;
        expect(o.bottom, closeTo(bare.top + spec.outfit.bottom * k, 1e-6));
        expect(o.width / spec.outfit.width, closeTo(k, 1e-9));
      }
    });
  });

  group('화면', () {
    for (final size in sizes) {
      final w = size.width.toInt();
      testWidgets('상점 친구 꾸미기 탭: 두 칸, 넘침 없음 ($w)', (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final s = await make(coins: 70);
        await t.pumpWidget(wrap(s, const ShopScreen(startWithDecor: true)));
        await settle(t);
        expect(t.takeException(), isNull);
        expect(find.byType(SectionTabs), findsOneWidget);
        expect(find.byType(DecorTile), findsNWidgets(2));
        for (final r in [
          t.getRect(find.byType(DecorTile).first),
          t.getRect(find.byType(DecorTile).last),
        ]) {
          expect(r.shortestSide, greaterThanOrEqualTo(60), reason: '$r');
        }
      });

      testWidgets('내 캐릭터 친구 꾸미기 탭: 입은 칸은 체크, 넘침 없음 ($w)', (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final s = await make(coins: 100);
        await s.buyDecor(outfit(Zodiac.tiger));
        await s.buyDecor(side(Zodiac.tiger));
        await t.pumpWidget(wrap(s, const CharacterScreen()));
        await settle(t);
        await t.tap(pressable('꾸미기'));
        await settle(t);
        expect(t.takeException(), isNull);
        expect(find.byType(DecorTile), findsNWidgets(2));
        expect(find.byIcon(Icons.check_circle_rounded), findsNWidgets(2));
        final cv = t.widget<CharacterView>(find.byType(CharacterView));
        expect(cv.look, isNull, reason: '지금 입은 모습을 그대로 그린다');
        expect(
          s.lookOf(Zodiac.tiger),
          const FriendLook(outfit: true, side: true),
        );
      });
    }

    testWidgets('상점: 누르면 이름을 말하고 입어 보며, 사면 입는다', (t) async {
      t.view.physicalSize = const Size(844, 390);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = await make(coins: 70);
      final c = s.coins;
      await t.pumpWidget(wrap(s, const ShopScreen()));
      await settle(t);
      await t.tap(pressable('꾸미기'));
      await settle(t);
      await t.tap(pressable('복주머니, 코인 40개'));
      await settle(t);
      expect(spoken(s).last, '복주머니');
      // 사기 전에 입어 본다
      final cv = t.widget<CharacterView>(find.byType(CharacterView));
      expect(cv.look, const FriendLook(side: true));
      await t.tap(pressable('코인 40개로 사기'));
      await settle(t);
      await t.tap(pressable('네'));
      await settle(t);
      expect(s.coins, c - 40);
      expect(s.lookOf(Zodiac.tiger), const FriendLook(side: true));
      expect(spoken(s).last, '복주머니, 정말 멋져요!');
      expect(t.takeException(), isNull);
    });

    testWidgets('상점: 코인이 모자라면 사기 단추 대신 모으자는 안내', (t) async {
      t.view.physicalSize = const Size(844, 390);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = await make(coins: 20);
      final c = s.coins;
      await t.pumpWidget(wrap(s, const ShopScreen(startWithDecor: true)));
      await settle(t);
      await t.tap(pressable('꾸민 모습, 코인 60개'));
      await settle(t);
      expect(spoken(s).last, '꾸민 모습, 놀이하면서 모아 볼까요?');
      expect(pressable('코인 60개로 사기'), findsNothing);
      expect(s.coins, c);
    });

    testWidgets('내 캐릭터: 누르면 입고, 다시 누르면 벗는다. 없으면 상점 가기', (t) async {
      t.view.physicalSize = const Size(844, 390);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = await make(coins: 60);
      await t.pumpWidget(wrap(s, const CharacterScreen()));
      await settle(t);
      await t.tap(pressable('꾸미기'));
      await settle(t);
      expect(find.byType(DecorTile), findsNothing);
      expect(pressable('상점 가기'), findsOneWidget);

      await s.buyDecor(outfit(Zodiac.tiger));
      await s.toggleDecor(outfit(Zodiac.tiger)); // 벗어 둔다
      await settle(t);
      await t.tap(pressable('꾸민 모습, 가지고 있음'));
      await settle(t);
      expect(spoken(s).last, '꾸민 모습');
      expect(s.lookOf(Zodiac.tiger).outfit, isTrue);
      expect(pressable('꾸민 모습, 입는 중'), findsOneWidget);
      await t.tap(pressable('꾸민 모습, 입는 중'));
      await settle(t);
      expect(s.lookOf(Zodiac.tiger).outfit, isFalse);
    });

    testWidgets('곁 소품은 친구와 따로 땅에 그린다 (친구가 뛰어도 그대로)', (t) async {
      final s = await make(coins: 40);
      await s.buyDecor(side(Zodiac.tiger));
      await t.pumpWidget(
        wrap(s, const Center(child: CharacterView(equipped: {}))),
      );
      await t.pump();
      final painters = t
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((c) => c.painter)
          .whereType<FriendPainter>()
          .toList();
      expect(painters.where((p) => p.side).length, 1);
      expect(painters.where((p) => !p.side && !p.outfit).length, 1);
    });
  });
}
