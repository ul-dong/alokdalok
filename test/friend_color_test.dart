import 'dart:convert';
import 'dart:io';

import 'package:alokdalok/character/character_view.dart';
import 'package:alokdalok/character/friend_art.dart';
import 'package:alokdalok/character/zodiac.dart';
import 'package:alokdalok/core/paint_tint.dart';
import 'package:alokdalok/data/friend_colors.dart';
import 'package:alokdalok/data/vehicles.dart';
import 'package:alokdalok/l10n/en/english_phrases.dart';
import 'package:alokdalok/l10n/ko/korean_phrases.dart';
import 'package:alokdalok/screens/character_screen.dart';
import 'package:alokdalok/screens/friend_color_shelf.dart';
import 'package:alokdalok/services/audio_service.dart';
import 'package:alokdalok/services/backup_code.dart';
import 'package:alokdalok/services/child_profile.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/services/save_data.dart';
import 'package:alokdalok/services/storage_service.dart';
import 'package:alokdalok/services/voice_lines.dart';
import 'package:alokdalok/vehicle/vehicle_art.dart';
import 'package:alokdalok/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 친구 색 바꾸기 (2027-01-02 사용자 결정): 몸 털·피부만 칠한다. 친구마다 색깔마다 10코인(원래 색은 공짜),
/// 놀이 코인으로만 산다. 저장 v17.

Future<GameState> make({int coins = 0, Zodiac zodiac = Zodiac.tiger}) async {
  final s = GameState(storage: MemoryStorage(), audio: RecordingAudio());
  await s.load();
  await s.setNickname('별이');
  await s.setZodiac(zodiac);
  // 코인은 놀이로만: 정답 보상을 여러 번 받는다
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

const sizes = [Size(568, 320), Size(844, 390), Size(1280, 800)];

/// 앱에 들어간 친구 그림 파일 (서 있는 그림, 앉은 그림, 꾸민 모습)
List<String> charArts() => [
  for (final z in Zodiac.values) ...[
    FriendArt.asset(z),
    if (FriendArt.sitters.contains(z)) FriendArt.asset(z, sit: true),
    FriendArt.outfitAsset(z),
  ],
];

/// WebP 그림 크기 (VP8L 무손실 머리말)
(int, int, bool) webpInfo(String path) {
  final b = File(path).readAsBytesSync();
  final chunk = ascii.decode(b.sublist(12, 16));
  if (chunk == 'VP8L') {
    final bits =
        b[21] | (b[22] << 8) | (b[23] << 16) | (b[24] << 24); // 14+14 bit
    return ((bits & 0x3FFF) + 1, ((bits >> 14) & 0x3FFF) + 1, true);
  }
  if (chunk == 'VP8X') {
    final w = 1 + (b[24] | (b[25] << 8) | (b[26] << 16));
    final h = 1 + (b[27] | (b[28] << 8) | (b[29] << 16));
    return (w, h, false);
  }
  return (0, 0, false);
}

void main() {
  group('색 목록', () {
    test('친구마다 3~4가지, 여섯 색 안에서 겹치지 않게. 원래 색 동그라미 색도 있다', () {
      expect(FriendColors.all.length, 6);
      expect(FriendColors.price, 10);
      expect(FriendColors.choices.keys.toSet(), Zodiac.values.toSet());
      expect(FriendColors.originals.keys.toSet(), Zodiac.values.toSet());
      for (final z in Zodiac.values) {
        final cs = FriendColors.forFriend(z);
        expect(cs.length, inInclusiveRange(3, 4), reason: z.name);
        expect(cs.map((c) => c.id).toSet().length, cs.length, reason: z.name);
        expect(cs.every(FriendColors.all.contains), isTrue);
      }
      // 시안에서 정한 호랑이 색
      expect(FriendColors.forFriend(Zodiac.tiger).map((c) => c.id), [
        'pink',
        'mint',
        'sky',
        'purple',
      ]);
      // 흰 토끼는 온몸이 한 색이 되어 세 가지만 (분홍은 귓속·볼과 겹쳐서 뺌)
      expect(
        FriendColors.forFriend(Zodiac.rabbit).map((c) => c.id),
        isNot(contains('pink')),
      );
    });

    test('자기 몸과 비슷한 색은 없다 (예: 분홍 돼지에 분홍, 노란 닭에 노랑)', () {
      bool has(Zodiac z, String id) => FriendColors.offered(z, id);
      expect(has(Zodiac.pig, 'pink'), isFalse);
      expect(has(Zodiac.rooster, 'yellow'), isFalse);
      expect(has(Zodiac.tiger, 'peach'), isFalse);
      expect(has(Zodiac.triceratops, 'sky'), isFalse);
      expect(has(Zodiac.ankylosaurus, 'mint'), isFalse);
      expect(has(Zodiac.stegosaurus, 'purple'), isFalse);
      expect(has(Zodiac.dragon, 'yellow'), isFalse, reason: '노란 배·날개와 붙음');
    });

    test('저장 이름: 있는 친구·고를 수 있는 색만', () {
      expect(FriendColors.key(Zodiac.tiger, 'pink'), 'pink@tiger');
      expect(FriendColors.keyValid('pink@tiger'), isTrue);
      for (final bad in [
        null,
        '',
        'pink',
        '@tiger',
        'pink@cat',
        'peach@tiger', // 호랑이에는 없는 색
        'gold@tiger',
        7,
      ]) {
        expect(FriendColors.keyValid(bad), isFalse, reason: '$bad');
      }
    });

    test('색 이름은 탈것 색 이름과 녹음을 그대로 쓴다 (새 녹음은 원래 색 한 줄뿐)', () {
      final ko = VoiceLines.forLocale('ko').toSet();
      final en = VoiceLines.forLocale('en').toSet();
      final kp = KoreanPhrases(), ep = EnglishPhrases();
      for (final c in FriendColors.all) {
        expect(Vehicles.paintExists(c.paintId), isTrue);
        expect(ko, contains(kp.paintedWith(c.paint)));
        expect(ko, contains(kp.paintNeedsCoins(c.paint, FriendColors.price)));
        expect(en, contains(ep.paintedWith(c.paint)));
        expect(
          en,
          contains(ep.paintNeedsCoinsAsk(c.paint, FriendColors.price)),
        );
      }
      expect(kp.friendColorOriginal, '원래 색으로 돌아왔어요!');
      expect(ko, contains(kp.friendColorOriginal));
      expect(en, contains(ep.friendColorOriginal));
      // 녹음 팩에 있다 (manifest)
      for (final (lang, line) in [
        ('ko', kp.friendColorOriginal),
        ('en', ep.friendColorOriginal),
      ]) {
        final m = jsonDecode(
          File('assets/voice/$lang/manifest.json').readAsStringSync(),
        ) as Map;
        expect(m, contains(line), reason: lang);
        expect(File('assets/voice/$lang/${m[line]}').existsSync(), isTrue);
      }
    });
  });

  group('칠하기 층 그림', () {
    test('친구 그림마다 칠하기 층(무손실, 절반 크기)이 있고 남는 층은 없다', () {
      final arts = charArts();
      expect(arts.length, 61);
      for (final p in arts) {
        final body = FriendArt.bodyAsset(p);
        expect(File(body).existsSync(), isTrue, reason: body);
        final (bw, bh, lossless) = webpInfo(body);
        final (w, h, _) = webpInfo(p);
        expect(lossless, isTrue, reason: '$body 무손실');
        expect(bw, (w + 1) ~/ 2, reason: body);
        expect(bh, (h + 1) ~/ 2, reason: body);
      }
      final layers = Directory(FriendArt.folder)
          .listSync()
          .map((f) => f.path.replaceAll('\\', '/'))
          .where((n) => n.endsWith('_body.webp'))
          .toSet();
      expect(layers, arts.map(FriendArt.bodyAsset).toSet());
    });

    test('칠하기 층 크기를 모두 합쳐 2MB 아래 (웹 오프라인 묶음)', () {
      final total = charArts()
          .map((p) => File(FriendArt.bodyAsset(p)).lengthSync())
          .fold(0, (a, b) => a + b);
      expect(total, lessThan(2 * 1024 * 1024));
    });

    test('칠하는 식은 탈것과 같다 (몫 1이면 고른 색 그대로)', () {
      expect(VehicleArt.paintMatrix(FriendColors.mint.color), [
        ...paintMatrix(FriendColors.mint.color),
      ]);
      // 층 R = 128 (A = 1), G = 128 (B = 0) → 고른 색
      final c = VehicleArt.applyPaint(128, 128, FriendColors.sky.color);
      expect((c.r * 255).round(), closeTo(0x7C, 2));
      expect((c.g * 255).round(), closeTo(0xC4, 2));
      expect((c.b * 255).round(), closeTo(0xFF, 2));
    });

    test('층 이름', () {
      expect(
        FriendArt.bodyAsset('assets/chars/tiger.webp'),
        'assets/chars/tiger_body.webp',
      );
      expect(
        FriendArt.bodyAsset(FriendArt.outfitAsset(Zodiac.dog)),
        'assets/chars/dog_outfit_body.webp',
      );
      expect(
        FriendArt.pathOf(Zodiac.tiger, sit: true),
        FriendArt.asset(Zodiac.tiger),
      );
      expect(
        FriendArt.pathOf(Zodiac.trex, sit: true),
        'assets/chars/trex_sit.webp',
      );
    });
  });

  group('사기와 고르기', () {
    test('코인으로 사면 10코인이 줄고 바로 칠한다', () async {
      final s = await make(coins: 30);
      final c = s.coins;
      expect(s.colorOf(Zodiac.tiger), isNull);
      expect(s.lookOf(Zodiac.tiger).tint, isNull);
      expect(await s.buyFriendColor('mint'), PurchaseResult.ok);
      expect(s.coins, c - 10);
      expect(s.colorOf(Zodiac.tiger), FriendColors.mint);
      expect(s.lookOf(Zodiac.tiger).tint, FriendColors.mint.color);
      expect(s.ownsFriendColor(Zodiac.tiger, 'mint'), isTrue);
      // 다시 사지 않는다
      expect(await s.buyFriendColor('mint'), PurchaseResult.alreadyOwned);
      expect(s.coins, c - 10);
    });

    test('코인이 모자라면 아무것도 바뀌지 않는다 (코인도 그대로)', () async {
      final s = await make(coins: 0);
      // 처음 코인으로 한 가지를 사고 나면 모자란다
      if (s.coins >= FriendColors.price) await s.buyFriendColor('mint');
      final c = s.coins;
      expect(c, lessThan(FriendColors.price));
      final before = s.colorOf(Zodiac.tiger);
      expect(await s.buyFriendColor('pink'), PurchaseResult.notEnoughCoins);
      expect(s.coins, c);
      expect(s.ownsFriendColor(Zodiac.tiger, 'pink'), isFalse);
      expect(s.colorOf(Zodiac.tiger), before);
      // 안 산 색은 칠할 수 없다
      expect(await s.setFriendColor('pink'), isFalse);
      expect(s.colorOf(Zodiac.tiger), before);
    });

    test('그 친구에게 없는 색은 살 수 없다', () async {
      final s = await make(coins: 30);
      final c = s.coins;
      expect(await s.buyFriendColor('peach'), PurchaseResult.unknownItem);
      expect(await s.buyFriendColor('gold'), PurchaseResult.unknownItem);
      expect(s.coins, c);
    });

    test('산 색끼리 바꾸고, 원래 색으로 돌아간다 (원래 색은 늘 공짜)', () async {
      final s = await make(coins: 40);
      await s.buyFriendColor('pink');
      await s.buyFriendColor('sky');
      expect(s.colorOf(Zodiac.tiger), FriendColors.sky);
      final c = s.coins;
      expect(await s.setFriendColor('pink'), isTrue);
      expect(s.colorOf(Zodiac.tiger), FriendColors.pink);
      expect(s.ownsFriendColor(Zodiac.tiger, null), isTrue);
      expect(await s.setFriendColor(null), isTrue);
      expect(s.colorOf(Zodiac.tiger), isNull);
      expect(await s.setFriendColor(null), isFalse, reason: '이미 원래 색');
      expect(s.coins, c, reason: '고르기는 공짜');
      expect(s.ownsFriendColor(Zodiac.tiger, 'pink'), isTrue);
    });

    test('친구마다 따로 사고 따로 기억한다', () async {
      final s = await make(coins: 40);
      await s.buyFriendColor('pink');
      await s.setZodiac(Zodiac.trex);
      expect(s.colorOf(Zodiac.trex), isNull);
      expect(s.ownsFriendColor(Zodiac.trex, 'pink'), isFalse);
      expect(s.colorOf(Zodiac.tiger), FriendColors.pink, reason: '호랑이는 그대로');
      await s.buyFriendColor('peach');
      await s.setZodiac(Zodiac.tiger);
      expect(s.lookOf(Zodiac.tiger).tint, FriendColors.pink.color);
      expect(s.lookOf(Zodiac.trex).tint, FriendColors.peach.color);
    });

    test('꾸미기와 함께: 꾸민 모습에도 색이 남는다', () async {
      final s = await make(coins: 80);
      await s.buyFriendColor('purple');
      final look = s.lookOf(Zodiac.tiger);
      expect(look.copyWith(outfit: true).tint, FriendColors.purple.color);
      expect(look.withTint(null).tint, isNull);
      expect(
        const FriendLook(outfit: true),
        isNot(const FriendLook(outfit: true, tint: Color(0xFFFF8FA0))),
      );
    });
  });

  group('저장 (v17)', () {
    test('저장했다 읽어도 그대로, 아이 카드에도 색', () async {
      final s = await make(coins: 30);
      await s.buyFriendColor('mint');
      await s.buyFriendColor('pink');
      await s.setFriendColor('mint');
      final d = SaveData.decode((s.storage as MemoryStorage).raw);
      expect(d.friendColors, {'mint@tiger', 'pink@tiger'});
      expect(d.friendColorOn, {'tiger': 'mint'});
      expect(ChildProfile(1, d, timeUp: false).tint, FriendColors.mint.color);
    });

    test('v16 저장값: 산 색·칠한 색 없이 v17로', () {
      final old = <String, Object?>{
        'version': 16,
        'nickname': '별이',
        'zodiac': 'tiger',
        'coins': 50,
        'owned': <Object?>[],
      };
      final m = SaveData.migrate(Map.of(old));
      expect(m['version'], 17);
      expect(m['friendColors'], isEmpty);
      expect(m['friendColorOn'], isEmpty);
      final d = SaveData.fromJson(m);
      expect(d.friendColors, isEmpty);
      expect(d.coins, 50);
      // 기기 공통 값에는 넣지 않는다
      expect(SaveData.migrate({'version': 16, 'language': 'ko'}), {
        'version': 17,
        'language': 'ko',
      });
    });

    test('이상한 값은 버리고, 안 산 색은 칠하지 않는다', () {
      final d = SaveData.fromJson(
        SaveData.migrate({
          'version': 17,
          'zodiac': 'tiger',
          'owned': <Object?>[],
          'friendColors': ['pink@tiger', 'peach@tiger', 'x@cat', 3, 'sky@trex'],
          'friendColorOn': {
            'tiger': 'pink',
            'trex': 'pink', // 안 샀다
            'cat': 'pink',
            'dog': 7,
          },
        }),
      );
      expect(d.friendColors, {'pink@tiger', 'sky@trex'});
      expect(d.friendColorOn, {'tiger': 'pink'});
    });

    test('백업 글자로 옮겨도 색이 남는다 (migrate를 거친다)', () async {
      final s = await make(coins: 30);
      await s.buyFriendColor('sky');
      final code = BackupCode.encode(
        SaveData.decode((s.storage as MemoryStorage).raw),
      );
      final back = BackupCode.decode(code);
      expect(back.data!.friendColors, {'sky@tiger'});
      expect(back.data!.friendColorOn, {'tiger': 'sky'});
      // 예전(v16) 백업 글자
      final old = jsonEncode({
        'version': 16,
        'zodiac': 'tiger',
        'coins': 5,
        'owned': <Object?>[],
      });
      final body = base64Url.encode(utf8.encode(old)).replaceAll('=', '');
      final text = '${BackupCode.prefix}$body-${BackupCode.checksum(body)}';
      final r = BackupCode.decode(text);
      expect(r.data!.friendColors, isEmpty);
      expect(r.data!.coins, 5);
    });
  });

  group('화면: 내 캐릭터 색깔 탭', () {
    for (final size in sizes) {
      final w = size.width.toInt();
      testWidgets('동그라미 72px, 넘침 없음 ($w)', (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final s = await make(coins: 20);
        await s.buyFriendColor('mint');
        await t.pumpWidget(wrap(s, const CharacterScreen()));
        await settle(t);
        await t.tap(pressable('색깔'));
        await settle(t);
        expect(t.takeException(), isNull);
        expect(find.byType(FriendColorShelf), findsOneWidget);
        expect(find.byType(ColorDot), findsNWidgets(5));
        final rects = [
          for (final id in [null, 'pink', 'mint', 'sky', 'purple'])
            t.getRect(find.byKey(FriendColorShelf.dotKey(id))),
        ];
        for (final r in rects) {
          expect(r.width, closeTo(72, .5), reason: '$r');
        }
        // 568: 3개 + 2개 두 줄, 큰 화면: 한 줄
        final rows = rects.map((r) => r.top.round()).toSet().length;
        expect(rows, w == 568 ? 2 : 1);
        // 가진 민트는 체크(칠한 색), 안 가진 색은 코인 값
        expect(find.byIcon(Icons.check_rounded), findsOneWidget);
        expect(pressable('분홍색, 코인 10개'), findsOneWidget);
        expect(pressable('초록색'), findsOneWidget);
        expect(pressable('원래'), findsOneWidget);
      });
    }

    testWidgets('사기: 확인하면 10코인으로 사서 바로 칠하고 말해 준다', (t) async {
      t.view.physicalSize = const Size(844, 390);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = await make(coins: 20);
      final c = s.coins;
      await t.pumpWidget(wrap(s, const CharacterScreen()));
      await settle(t);
      await t.tap(pressable('색깔'));
      await settle(t);
      await t.tap(find.byKey(FriendColorShelf.dotKey('sky')));
      await settle(t);
      await t.tap(pressable('네'));
      await settle(t);
      expect(s.coins, c - 10);
      expect(s.colorOf(Zodiac.tiger), FriendColors.sky);
      expect(spoken(s).last, '파란색으로 칠했어요!');
      // 친구 그림이 새 색으로
      expect(
        t.widget<CharacterView>(find.byType(CharacterView)).look,
        isNull,
        reason: '지금 색(lookOf)을 그대로 그린다',
      );
      expect(t.takeException(), isNull);
    });

    testWidgets('사기 창에서 아니요를 누르면 코인이 그대로', (t) async {
      t.view.physicalSize = const Size(844, 390);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = await make(coins: 20);
      final c = s.coins;
      await t.pumpWidget(wrap(s, const CharacterScreen()));
      await settle(t);
      await t.tap(pressable('색깔'));
      await settle(t);
      await t.tap(find.byKey(FriendColorShelf.dotKey('pink')));
      await settle(t);
      await t.tap(pressable('아니요'));
      await settle(t);
      expect(s.coins, c);
      expect(s.colorOf(Zodiac.tiger), isNull);
    });

    testWidgets('코인이 모자라면 모으자는 안내, 코인은 그대로', (t) async {
      t.view.physicalSize = const Size(568, 320);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = await make(coins: 0);
      if (s.coins >= FriendColors.price) await s.buyFriendColor('mint');
      final c = s.coins;
      await t.pumpWidget(wrap(s, const CharacterScreen()));
      await settle(t);
      await t.tap(pressable('색깔'));
      await settle(t);
      await t.tap(find.byKey(FriendColorShelf.dotKey('purple')));
      await settle(t);
      expect(find.byKey(FriendColorShelf.needKey), findsOneWidget);
      expect(spoken(s).last, startsWith('보라색은 코인 10개가 필요해요.'));
      expect(s.coins, c);
      expect(s.colorOf(Zodiac.tiger)?.id, isNot('purple'));
      expect(t.takeException(), isNull);
    });

    testWidgets('원래를 누르면 원래 색으로 돌아온다', (t) async {
      t.view.physicalSize = const Size(844, 390);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = await make(coins: 20);
      await s.buyFriendColor('pink');
      await t.pumpWidget(wrap(s, const CharacterScreen()));
      await settle(t);
      await t.tap(pressable('색깔'));
      await settle(t);
      await t.tap(find.byKey(FriendColorShelf.dotKey(null)));
      await settle(t);
      expect(s.colorOf(Zodiac.tiger), isNull);
      expect(spoken(s).last, '원래 색으로 돌아왔어요!');
      // 산 색을 다시 누르면 다시 칠한다 (코인 안 줄어듦)
      final c = s.coins;
      await t.tap(find.byKey(FriendColorShelf.dotKey('pink')));
      await settle(t);
      expect(s.colorOf(Zodiac.tiger), FriendColors.pink);
      expect(s.coins, c);
    });

    testWidgets('친구 그림은 칠한 색으로 그린다 (painter에 색)', (t) async {
      t.view.physicalSize = const Size(844, 390);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = await make(coins: 20);
      await s.buyFriendColor('mint');
      await t.pumpWidget(wrap(s, const CharacterScreen()));
      await settle(t);
      final painters = t
          .widgetList<CustomPaint>(
            find.descendant(
              of: find.byType(CharacterView),
              matching: find.byType(CustomPaint),
            ),
          )
          .map((c) => c.painter)
          .whereType<FriendPainter>()
          .where((p) => !p.side);
      expect(painters, isNotEmpty);
      expect(painters.first.tint, FriendColors.mint.color);
    });
  });
}
