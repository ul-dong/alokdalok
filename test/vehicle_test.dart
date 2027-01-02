import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:alokdalok/character/friend_art.dart';
import 'package:alokdalok/character/zodiac.dart';
import 'package:alokdalok/data/vehicles.dart';
import 'package:alokdalok/screens/character_screen.dart';
import 'package:alokdalok/services/audio_service.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/services/save_data.dart';
import 'package:alokdalok/services/storage_service.dart';
import 'package:alokdalok/shop/shop_screen.dart';
import 'package:alokdalok/vehicle/garage_screen.dart';
import 'package:alokdalok/vehicle/sticker_art.dart';
import 'package:alokdalok/vehicle/vehicle_art.dart';
import 'package:alokdalok/vehicle/vehicle_art_data.dart';
import 'package:alokdalok/vehicle/vehicle_painter.dart';
import 'package:alokdalok/widgets/common.dart';
import 'package:alokdalok/widgets/paged_grid.dart';
import 'package:alokdalok/services/backup_code.dart';
import 'package:alokdalok/vehicle/ride_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 탈것 7종: 가격, 저장값 옮기기(자전거·킥보드 → 기차·열기구), 사기 규칙, 탑승 흐름, 한 화면 배치.

Future<GameState> fresh({int rewards = 0}) async {
  final s = GameState(storage: MemoryStorage(), audio: RecordingAudio());
  await s.load();
  await s.setNickname('별이');
  for (var i = 0; i < rewards; i++) {
    await s.rewardCorrect(firstTry: true);
  }
  return s;
}

List<String> spoken(GameState s) => (s.audio as RecordingAudio).spoken;

Widget wrap(GameState s, Widget home) => AppScope(
  state: s,
  child: MaterialApp(home: home),
);

Future<void> setSize(WidgetTester t, Size size) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

Future<void> settle(WidgetTester t, [int ms = 600]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder pressable(String label) =>
    find.byWidgetPredicate((w) => w is Pressable && w.semanticLabel == label);

/// 자전거·킥보드를 가졌던 예전 저장값
Map<String, Object?> oldSave(int version) => {
  'version': version,
  'nickname': '별이',
  'nicknameChosen': true,
  'zodiac': 'tiger',
  'coins': 7,
  'owned': [
    'bicycle',
    'kickboard',
    'car',
    'paint_red@bicycle',
    'paint_blue@kickboard',
    'paint_green@car',
  ],
  'ride': 'bicycle',
  'stickers': {
    'bicycle': [
      {'k': 'star', 'c': 0xFFFFCC00, 'x': .3, 'y': .6},
      {'k': 'heart', 'c': 0xFFE8352B, 'x': .5, 'y': .6},
    ],
    'kickboard': [
      {'k': 'moon', 'c': 0xFF1E6FE0, 'x': .4, 'y': .2},
    ],
    'car': [
      {'k': 'paw', 'c': 0xFF19A84A, 'x': .5, 'y': .6},
    ],
  },
  'paints': {'bicycle': 'paint_red', 'kickboard': 'paint_pink'},
  'voiceStyle': 'pack',
};

void main() {
  group('탈것 7종과 가격', () {
    test('열기구 20 · 기차 25 · 자동차 40 · 오토바이 40 · 소방차 50 · 비행기 50 · 우주선 50', () {
      expect(
        {for (final v in Vehicles.all) v.name: v.price},
        {
          '열기구': 20,
          '기차': 25,
          '자동차': 40,
          '오토바이': 40,
          '소방차': 50,
          '비행기': 50,
          '우주선': 50,
        },
      );
      expect(Vehicles.all.map((v) => v.id), [
        'balloon',
        'train',
        'car',
        'motorcycle',
        'firetruck',
        'airplane',
        'rocket',
      ]);
      // 자전거·킥보드는 없다 (다리가 어색하고 스티커 자리가 좁아서 뺐다)
      expect(Vehicles.exists('bicycle'), isFalse);
      expect(Vehicles.exists('kickboard'), isFalse);
      for (final old in Vehicles.retired.keys) {
        expect(Vehicles.exists(old), isFalse, reason: old);
        expect(Vehicles.exists(Vehicles.retired[old]!.$1), isTrue);
      }
      // 탱크는 소방차로 바꿨다 (2026-12-27)
      expect(Vehicles.exists('tank'), isFalse);
      for (final e in Vehicles.renamed.entries) {
        expect(Vehicles.exists(e.key), isFalse, reason: e.key);
        expect(Vehicles.exists(e.value.$1), isTrue, reason: e.value.$1);
      }
      expect(Vehicles.byId('firetruck')!.defaultPaint, 'paint_red');
    });

    test('스티커 10종 × 원색 6가지, 색칠은 한 색 10코인', () {
      expect(StickerKind.values.length, 10);
      expect(Vehicles.stickerColors.length, 6);
      expect(Vehicles.stickerColors.toSet().length, 6);
      expect(Vehicles.paintPrice, 10);
      expect(Vehicles.maxStickers, greaterThanOrEqualTo(10));
    });

    test('탈것마다 스티커를 겹치지 않게 4장 이상 붙일 자리가 있다', () {
      for (final k in VehicleKind.values) {
        final spec = VehicleArt.spec(k);
        // 놓을 수 있는 칸 가운데를 차례로, 이미 놓은 것과 겹치지 않게 (지름만큼 떨어지게)
        final placed = <Offset>[];
        for (var gy = 0; gy < spec.stickerCells.length; gy++) {
          for (var gx = 0; gx < spec.stickerCells[gy].length; gx++) {
            final c = Offset(
              (gx + .5) * spec.stickerCell,
              (gy + .5) * spec.stickerCell,
            );
            if (!spec.canPlace(c)) continue;
            if (placed.every(
              (p) => (p - c).distance >= spec.stickerRadius * 2,
            )) {
              placed.add(c);
            }
          }
        }
        expect(placed.length, greaterThanOrEqualTo(4), reason: k.name);
        // 놓는 칸은 모두 그림 안
        expect(
          (Offset.zero & Size(spec.width, spec.height)).contains(
            spec.stickerAreaRect.bottomRight - const Offset(1, 1),
          ),
          isTrue,
          reason: k.name,
        );
      }
    });
  });

  group('탈것 그림 에셋', () {
    test('탈것 7종 모두 바탕·칠하기·스티커 자리(·유리) 그림이 있고 WebP다', () {
      final files = <String>{};
      for (final k in VehicleKind.values) {
        expect(vehicleArtSpecs[k], isNotNull, reason: k.name);
        for (final l in VehicleArt.layers(k)) {
          final path = VehicleArt.asset(k, l);
          files.add(path.split('/').last);
          final f = File(path);
          expect(f.existsSync(), isTrue, reason: path);
          final head = f.readAsBytesSync().sublist(0, 12);
          expect(ascii.decode(head.sublist(0, 4)), 'RIFF', reason: path);
          expect(ascii.decode(head.sublist(8, 12)), 'WEBP', reason: path);
        }
      }
      // 남는 파일이 없다 (목록과 파일이 같다)
      expect(
        Directory(VehicleArt.folder)
            .listSync()
            .map((f) => f.uri.pathSegments.last)
            .where((n) => n.endsWith('.webp'))
            .toSet(),
        files,
      );
      expect(
        File('pubspec.yaml').readAsStringSync(),
        contains('- ${VehicleArt.folder}/'),
      );
    });

    test('그림 자료: 자리 가운데가 틀 가운데, 틀이 탈것을 다 담는다', () {
      for (final k in VehicleKind.values) {
        final s = VehicleArt.spec(k);
        final f = s.frameRect;
        expect(
          f.center.dx,
          closeTo(s.seatX, .01),
          reason: '${k.name} 카드는 자리 가운데 기준',
        );
        expect(f.bottom, lessThanOrEqualTo(s.height + .01), reason: k.name);
        expect(s.seatX, inExclusiveRange(0, s.width), reason: k.name);
        expect(s.neckY, inExclusiveRange(0, s.height), reason: k.name);
        expect(s.front, isNotEmpty, reason: k.name);
      }
      // 열기구는 바구니 테두리 아래로 친구를 자른다 (꼬리·발이 바구니 밖으로 안 나오게)
      final b = VehicleArt.spec(VehicleKind.balloon);
      final clip = ArtShape.union(b.riderClip);
      expect(clip.contains(Offset(b.seatX, b.neckY - 40)), isTrue);
      expect(clip.contains(const Offset(10, 480)), isFalse);
    });
  });

  group('저장값 옮기기 (자전거 → 기차, 킥보드 → 열기구)', () {
    test('가진 탈것·타는 탈것·스티커·칠한 색·산 색을 함께 옮긴다', () {
      final d = SaveData.decode(jsonEncode(oldSave(5)));
      expect(d.ownsVehicle('train'), isTrue);
      expect(d.ownsVehicle('balloon'), isTrue);
      expect(d.ownsVehicle('car'), isTrue);
      expect(d.owned.any((id) => id.contains('bicycle')), isFalse);
      expect(d.owned.any((id) => id.contains('kickboard')), isFalse);
      expect(d.ride, 'train');
      expect(d.stickers['train']!.map((s) => s.kind), [
        StickerKind.star,
        StickerKind.heart,
      ]);
      expect(d.stickers['balloon']!.single.kind, StickerKind.moon);
      expect(d.stickers['car']!.single.kind, StickerKind.paw);
      expect(d.paints['train'], 'paint_red');
      expect(d.paints['balloon'], 'paint_pink', reason: '킥보드 처음 색 = 열기구 처음 색');
      expect(d.canPaint('train', 'paint_red'), isTrue, reason: '자전거용으로 산 색');
      expect(d.canPaint('balloon', 'paint_blue'), isTrue, reason: '킥보드용으로 산 색');
      expect(d.canPaint('car', 'paint_green'), isTrue);
      expect(d.coins, 7, reason: '코인은 그대로');
    });

    test('버전 번호와 상관없이 옮긴다 (예전 버전·지금 버전·앞으로의 버전)', () {
      for (final v in [0, 3, 4, SaveData.currentVersion, 99]) {
        final d = SaveData.decode(jsonEncode(oldSave(v)));
        expect(d.ownsVehicle('train'), isTrue, reason: 'v$v');
        expect(d.ownsVehicle('balloon'), isTrue, reason: 'v$v');
        expect(d.ride, 'train', reason: 'v$v');
        expect(d.stickers['train']?.length, 2, reason: 'v$v');
        expect(d.canPaint('train', 'paint_red'), isTrue, reason: 'v$v');
      }
    });

    test('여러 번 돌려도 결과가 같다', () {
      final once = SaveData.migrate(oldSave(SaveData.currentVersion));
      final twice = SaveData.migrate(Map.of(once));
      final thrice = SaveData.migrate(
        Map<String, Object?>.from(jsonDecode(jsonEncode(twice)) as Map),
      );
      expect(jsonEncode(twice), jsonEncode(once));
      expect(jsonEncode(thrice), jsonEncode(once));
      // 저장 → 다시 읽기를 거쳐도 같다
      final a = SaveData.decode(jsonEncode(oldSave(5)));
      final b = SaveData.decode(a.encode());
      expect(b.encode(), a.encode());
    });

    test('없어진 탈것이 없으면 아무것도 바꾸지 않는다 (버전 번호도 그대로)', () {
      final json = <String, Object?>{
        'version': SaveData.currentVersion,
        'owned': ['car', 'paint_blue@car'],
        'ride': 'car',
        'stickers': <String, Object?>{},
        'paints': {'car': 'paint_blue'},
        'voiceStyle': 'pack',
      };
      final out = SaveData.migrate(Map.of(json));
      expect(jsonEncode(out), jsonEncode(json));
    });

    test('새 탈것이 이미 있으면 스티커는 합치고(최대 12장) 칠한 색은 새 탈것 것을 둔다', () {
      final json = oldSave(5);
      (json['owned'] as List).add('train');
      (json['stickers'] as Map)['train'] = [
        for (var i = 0; i < 11; i++)
          {'k': 'note', 'c': 0xFF7E3FD1, 'x': .5, 'y': .6},
      ];
      (json['paints'] as Map)['train'] = 'paint_yellow';
      final d = SaveData.decode(jsonEncode(json));
      expect(d.owned.where((id) => id == 'train').length, 1);
      expect(d.stickers['train']!.length, Vehicles.maxStickers);
      expect(d.stickers['train']!.first.kind, StickerKind.note);
      expect(d.stickers['train']!.last.kind, StickerKind.star);
      expect(d.paints['train'], 'paint_yellow');
    });

    test('없어진 탈것의 처음 색(공짜)은 새 탈것에서도 공짜로 쓸 수 있다', () {
      for (final e in Vehicles.retired.entries) {
        final (to, free) = e.value;
        final d = SaveData.decode(
          jsonEncode({
            'version': 4,
            'owned': [e.key],
            'paints': {e.key: free},
          }),
        );
        expect(d.paints[to], free, reason: e.key);
        expect(d.canPaint(to, free), isTrue, reason: e.key);
      }
    });

    test('ALOK1- 백업 글자로 복구할 때도 옮긴다', () {
      final json = oldSave(5);
      final body = base64Url
          .encode(utf8.encode(jsonEncode(json)))
          .replaceAll('=', '');
      final text = '${BackupCode.prefix}$body-${BackupCode.checksum(body)}';
      final d = BackupCode.decode(text).data!;
      expect(d.ownsVehicle('train'), isTrue);
      expect(d.ownsVehicle('balloon'), isTrue);
      expect(d.ride, 'train');
      expect(d.stickers['train']!.length, 2);
      expect(d.canPaint('train', 'paint_red'), isTrue);
    });

    test('타고 있던 킥보드는 열기구로, 손상된 값은 버린다', () {
      final d = SaveData.decode(
        jsonEncode({
          'version': 2,
          'owned': ['kickboard', 7, null],
          'ride': 'kickboard',
          'stickers': {'kickboard': 'garbage', 'ufo': []},
          'paints': {'kickboard': 'paint_gold'},
        }),
      );
      expect(d.ride, 'balloon');
      expect(d.stickers, isEmpty);
      expect(d.paints, isEmpty);
    });
  });

  group('사기 규칙', () {
    test('사면 코인이 줄지만 바로 타지는 않는다. 코인이 모자라면 못 산다', () async {
      final s = await fresh(rewards: 20);
      final before = s.coins;
      expect(await s.buyVehicle('balloon'), PurchaseResult.ok);
      expect(s.coins, before - 20);
      expect(s.ride, isNull);
      final poor = await fresh();
      final coins = poor.coins;
      expect(await poor.buyVehicle('train'), PurchaseResult.notEnoughCoins);
      expect(poor.coins, coins);
      expect(poor.ownsVehicle('train'), isFalse);
    });

    test('처음 색은 공짜, 다른 색은 탈것마다 따로 10코인', () async {
      final s = await fresh(rewards: 60);
      await s.buyVehicle('train');
      await s.buyVehicle('balloon');
      expect(s.canPaint('train', 'paint_yellow'), isTrue, reason: '기차 처음 색');
      expect(s.canPaint('balloon', 'paint_pink'), isTrue, reason: '열기구 처음 색');
      final before = s.coins;
      expect(
        await s.buyPaint('train', 'paint_yellow'),
        PurchaseResult.alreadyOwned,
      );
      expect(s.coins, before, reason: '처음 색은 사지 않는다');
      expect(await s.buyPaint('train', 'paint_blue'), PurchaseResult.ok);
      expect(s.coins, before - 10);
      expect(s.canPaint('balloon', 'paint_blue'), isFalse, reason: '탈것마다 따로');
      expect(await s.buyPaint('balloon', 'paint_blue'), PurchaseResult.ok);
      expect(s.coins, before - 20);
      expect(
        await s.buyPaint('rocket', 'paint_red'),
        PurchaseResult.unknownItem,
        reason: '안 산 탈것',
      );
    });
  });

  group('탄 모습 (정면으로 앉기)', () {
    test('24마리 모두 탈 때 쓰는 자리 자료가 있다 (앉은 그림이 있으면 앉은 그림)', () {
      for (final z in Zodiac.values) {
        final r = riderSpecs[z];
        expect(r, isNotNull, reason: z.name);
        expect(r!.sit, FriendArt.sitters.contains(z), reason: z.name);
        expect(r.eyeX, inExclusiveRange(.2, .8), reason: z.name);
        expect(r.neckY, inExclusiveRange(.3, .7), reason: z.name);
        expect(r.height, inExclusiveRange(120, 400), reason: z.name);
      }
    });

    test('친구는 두 눈 가운데가 탈것 자리 가운데에, 목이 목 높이에 온다', () {
      for (final k in VehicleKind.values) {
        final v = VehicleArt.spec(k);
        for (final z in Zodiac.values) {
          final r = RiderSpec.of(z);
          final rect = r.rectOn(v, const Size(600, 768));
          expect(
            rect.left + rect.width * r.eyeX,
            closeTo(v.seatX, 1e-6),
            reason: '${k.name} ${z.name}',
          );
          expect(rect.top + rect.height * r.neckY, closeTo(v.neckY, 1e-6));
          expect(rect.height, closeTo(r.height * v.riderScale, 1e-6));
        }
      }
    });

    test('24마리 × 7종 모두 그려진다 (그림이 아직 안 풀려도)', () {
      for (final v in Vehicles.all) {
        for (final z in [null, ...Zodiac.values]) {
          final rec = ui.PictureRecorder();
          VehiclePainter(
            vehicle: v,
            stickers: const [
              PlacedSticker(
                kind: StickerKind.star,
                color: 0xFFFFCC00,
                x: .5,
                y: .6,
              ),
            ],
            paint: Vehicles.paints[z == null ? 0 : z.index % 9],
            zodiac: z,
          ).paint(Canvas(rec), const Size(300, 200));
          rec.endRecording().dispose();
        }
      }
    });

    test('칸 좌표 ↔ 탈것 그림 좌표가 서로 맞고, 탈것은 칸 가운데 아래에 놓인다', () {
      for (final k in VehicleKind.values) {
        const size = Size(300, 200);
        final s = VehicleArt.spec(k);
        final (scale, o) = VehiclePainter.layout(k, size);
        // 자리 가운데가 칸 가로 가운데
        expect(
          o.dx + s.seatX * scale,
          closeTo(size.width / 2, 1e-6),
          reason: k.name,
        );
        // 틀 아래가 칸 아래
        expect(o.dy + s.frameRect.bottom * scale, closeTo(size.height, 1e-6));
        final p = VehiclePainter.toImage(k, size, const Offset(150, 120));
        expect(o + p * scale, offsetMoreOrLessEquals(const Offset(150, 120)));
      }
    });
  });

  group('탈것 크기 (공통 배율)', () {
    test('한 칸에서는 모든 탈것이 같은 배율: 친구 크기가 같고, 가장 큰 탈것도 칸 안에', () {
      for (final size in const [
        Size(300, 200),
        Size(170, 170),
        Size(600, 400),
      ]) {
        final scales = {
          for (final k in VehicleKind.values) VehiclePainter.layout(k, size).$1,
        };
        expect(scales.length, 1, reason: '$size');
        final s = scales.single;
        for (final k in VehicleKind.values) {
          final (_, o) = VehiclePainter.layout(k, size);
          final f = VehicleArt.spec(k).frameRect;
          final r = Rect.fromLTRB(
            o.dx + f.left * s,
            o.dy + f.top * s,
            o.dx + f.right * s,
            o.dy + f.bottom * s,
          );
          expect(
            r.left,
            greaterThanOrEqualTo(-1e-6),
            reason: '${k.name} $size',
          );
          expect(r.right, lessThanOrEqualTo(size.width + 1e-6), reason: k.name);
          expect(r.top, greaterThanOrEqualTo(-1e-6), reason: k.name);
          expect(r.bottom, closeTo(size.height, 1e-6), reason: k.name);
        }
      }
    });
  });

  group('색칠 (차체·포인트 색 바꾸기)', () {
    test('칠하기 층의 기준 픽셀(A=1, B=0)은 고른 색 그대로, 그늘은 어둡게', () {
      for (final p in Vehicles.paints) {
        // A = 1 → R = 127.5, B = 0 → G = 127.5
        final c = VehicleArt.applyPaint(128, 128, p.body);
        expect((c.r - p.body.r).abs(), lessThan(.02), reason: p.id);
        expect((c.g - p.body.g).abs(), lessThan(.02), reason: p.id);
        expect((c.b - p.body.b).abs(), lessThan(.02), reason: p.id);
        final dark = VehicleArt.applyPaint(64, 128, p.body);
        expect(dark.r, lessThanOrEqualTo(c.r), reason: '그늘 ${p.id}');
      }
      // 색을 바꾸면 차체 색이 바뀐다
      final red = VehicleArt.applyPaint(
        128,
        128,
        Vehicles.paintById('paint_red')!.body,
      );
      final blue = VehicleArt.applyPaint(
        128,
        128,
        Vehicles.paintById('paint_blue')!.body,
      );
      expect(red.r, greaterThan(red.b));
      expect(blue.b, greaterThan(blue.r));
    });

    test('기본 색이면 원래 그림 그대로, 다른 색이면 다시 그린다', () {
      final car = Vehicles.byId('car')!;
      final a = VehiclePainter(vehicle: car, stickers: const []);
      final b = VehiclePainter(
        vehicle: car,
        stickers: const [],
        paint: Vehicles.paintById('paint_blue'),
      );
      expect(a.color.id, car.defaultPaint);
      expect(b.shouldRepaint(a), isTrue);
      expect(
        VehiclePainter(vehicle: car, stickers: const []).shouldRepaint(a),
        isFalse,
      );
    });
  });

  group('스티커 붙이기 (덮어쓰기, 같은 스티커로 떼기)', () {
    final car = VehicleArt.spec(VehicleKind.car);
    // 자동차에서 스티커를 놓을 수 있는 두 곳 (멀리 떨어진)
    Offset spot(bool left) {
      for (var gx = 0; gx < car.stickerCells.first.length; gx++) {
        final x = left ? gx : car.stickerCells.first.length - 1 - gx;
        for (var gy = 0; gy < car.stickerCells.length; gy++) {
          final c = Offset(
            (x + .5) * car.stickerCell,
            (gy + .5) * car.stickerCell,
          );
          if (car.canPlace(c)) return car.toRatio(c);
        }
      }
      throw StateError('no spot');
    }

    PlacedSticker st(StickerKind k, Offset r, [int color = 0xFFFFCC00]) =>
        PlacedSticker(kind: k, color: color, x: r.dx, y: r.dy);

    test('빈 곳에 붙이고, 차체 밖에는 안 붙는다', () {
      final (one, r1) = StickerRules.tap(
        const [],
        st(StickerKind.star, spot(true)),
        car,
      );
      expect(r1, StickerTap.added);
      expect(one.length, 1);
      final (same, r2) = StickerRules.tap(
        one,
        st(StickerKind.star, const Offset(.02, .02)),
        car,
      );
      expect(r2, StickerTap.outside);
      expect(same, one);
    });

    test('겹치게 붙이면 겹친 스티커를 덮어쓴다', () {
      final a = spot(true), b = spot(false);
      var (list, _) = StickerRules.tap(const [], st(StickerKind.star, a), car);
      (list, _) = StickerRules.tap(list, st(StickerKind.moon, b), car);
      expect(list.length, 2);
      // 별 바로 옆(반지름 절반)에 하트 → 별이 없어지고 하트
      final near = car.toRatio(
        car.toPx(st(StickerKind.star, a)) + Offset(car.stickerRadius * .5, 0),
      );
      final (out, r) = StickerRules.tap(
        list,
        st(StickerKind.heart, near, 0xFFE8352B),
        car,
      );
      expect(r, StickerTap.replaced);
      expect(
        out.map((s) => s.kind),
        unorderedEquals([StickerKind.moon, StickerKind.heart]),
      );
    });

    test('같은 스티커를 고른 채 붙은 스티커를 누르면 떼어진다 (색이 달라도)', () {
      final a = spot(true);
      final (list, _) = StickerRules.tap(
        const [],
        st(StickerKind.star, a),
        car,
      );
      final (out, r) = StickerRules.tap(
        list,
        st(StickerKind.star, a, 0xFF1E6FE0),
        car,
      );
      expect(r, StickerTap.removed);
      expect(out, isEmpty);
    });

    test('가득 차면 빈 곳에는 더 못 붙이지만 덮어쓰기·떼기는 된다', () {
      final a = spot(true), b = spot(false);
      final full = [
        for (var i = 0; i < Vehicles.maxStickers; i++) st(StickerKind.note, a),
      ];
      final (_, r1) = StickerRules.tap(full, st(StickerKind.star, b), car);
      expect(r1, StickerTap.full);
      final (o2, r2) = StickerRules.tap(full, st(StickerKind.star, a), car);
      expect(r2, StickerTap.replaced);
      expect(o2.single.kind, StickerKind.star);
    });

    test('GameState: 붙이기 → 덮어쓰기 → 떼기가 저장된다', () async {
      final s = await fresh(rewards: 60);
      await s.buyVehicle('car');
      final a = spot(true);
      expect(
        await s.tapSticker('car', st(StickerKind.star, a)),
        StickerTap.added,
      );
      expect(
        await s.tapSticker('car', st(StickerKind.heart, a)),
        StickerTap.replaced,
      );
      expect(s.stickersOf('car').single.kind, StickerKind.heart);
      expect(
        await s.tapSticker('car', st(StickerKind.heart, a)),
        StickerTap.removed,
      );
      expect(s.stickersOf('car'), isEmpty);
      expect(
        await s.tapSticker('rocket', st(StickerKind.star, a)),
        StickerTap.outside,
        reason: '안 산 탈것',
      );
    });
  });

  group('저장값 옮기기 (탱크 → 소방차, 버전 15 → 16)', () {
    Map<String, Object?> tankSave() => {
      'version': 15,
      'coins': 7,
      'owned': [
        'car',
        'tank',
        'paint_pink@tank',
        'paint_blue@car',
        'tank_fire', // 탈것과 상관없는 예전 물건 id
      ],
      'ride': 'tank',
      'paints': {'tank': 'paint_pink', 'car': 'paint_blue'},
      'stickers': {
        'tank': [
          {'k': 'star', 'c': 0xFFFFCC00, 'x': .4, 'y': .5},
          {'k': 'heart', 'c': 0xFFE8352B, 'x': .6, 'y': .55},
        ],
        'car': [
          {'k': 'moon', 'c': 0xFF1E6FE0, 'x': .5, 'y': .6},
        ],
      },
    };

    test('탱크를 산 아이는 소방차를 가진다: 산 색, 칠한 색, 스티커, 타는 탈것 그대로', () {
      final m = SaveData.migrate(tankSave());
      expect(m['version'], SaveData.currentVersion);
      expect(m['owned'], [
        'car',
        'firetruck',
        'paint_green@firetruck', // 탱크의 공짜 색(초록)은 소방차용으로 선물
        'paint_pink@firetruck',
        'paint_blue@car',
        'tank_fire',
      ]);
      expect(m['ride'], 'firetruck');
      expect(m['paints'], {'car': 'paint_blue', 'firetruck': 'paint_pink'});
      final st = m['stickers'] as Map;
      expect(st.keys.toSet(), {'car', 'firetruck'});
      expect((st['firetruck'] as List).map((j) => (j as Map)['k']), [
        'star',
        'heart',
      ]);

      final d = SaveData.fromJson(m);
      expect(d.ownsVehicle('firetruck'), isTrue);
      expect(d.owned.contains('tank'), isFalse);
      expect(d.ride, 'firetruck');
      expect(d.paints['firetruck'], 'paint_pink');
      expect(d.canPaint('firetruck', 'paint_pink'), isTrue);
      expect(d.canPaint('firetruck', 'paint_green'), isTrue);
      expect(d.canPaint('firetruck', 'paint_red'), isTrue, reason: '처음 색');
      expect(d.stickers['firetruck']!.map((s) => s.kind), [
        StickerKind.star,
        StickerKind.heart,
      ]);
      final fs = d.stickers['firetruck']!;
      expect(fs.first.x, lessThan(fs.last.x), reason: '좌우 순서 그대로');
      expect(fs.first.color, 0xFFFFCC00);
      expect(d.paints['car'], 'paint_blue');
      expect(d.stickers['car']!.single.kind, StickerKind.moon);
      expect(d.coins, 7, reason: '코인은 그대로');
    });

    test('탱크 그림 기준 스티커는 소방차 그림의 스티커 자리 안으로 옮겨진다 (어디에 붙였든)', () {
      final ft = VehicleArt.spec(VehicleKind.firetruck);
      final list = [
        for (final x in [0.0, .1, .3, .5, .7, .9, 1.0])
          for (final y in [0.0, .3, .5, .7, 1.0])
            {'k': 'star', 'c': 0xFFFFCC00, 'x': x, 'y': y},
      ];
      final m = SaveData.migrate({
        'version': 15,
        'owned': ['tank'],
        'stickers': {'tank': list},
      });
      final moved = (m['stickers'] as Map)['firetruck'] as List;
      expect(moved.length, list.length);
      for (final j in moved.cast<Map>()) {
        final p = Offset(
          (j['x'] as num) * ft.width,
          (j['y'] as num) * ft.height,
        );
        expect(ft.canPlace(p), isTrue, reason: '$j');
      }
      // 모양이 이상한 값은 그대로 (읽을 때 버려진다)
      expect(SaveData.tankToFiretruckSticker('x'), 'x');
      expect(SaveData.tankToFiretruckSticker({'k': 'star'}), {'k': 'star'});
    });

    test('초록(탱크 처음 색)을 칠해 두었으면 소방차도 초록', () {
      final d = SaveData.decode(
        jsonEncode({
          'version': 15,
          'owned': ['tank'],
          'paints': {'tank': 'paint_green'},
        }),
      );
      expect(d.ownsVehicle('firetruck'), isTrue);
      expect(d.paints['firetruck'], 'paint_green');
      expect(d.canPaint('firetruck', 'paint_green'), isTrue);
    });

    test('탱크가 없는 저장값과 기기 공통 값은 그대로', () {
      final plain = <String, Object?>{
        'version': 15,
        'owned': ['car', 'tank_fire'],
        'ride': 'car',
        'paints': {'car': 'paint_red'},
        'stickers': <String, Object?>{},
      };
      expect(
        jsonEncode(SaveData.migrate(Map.of(plain))),
        // v17 단계(친구 색 바꾸기)는 빈 목록을 더할 뿐이다
        jsonEncode({
          ...plain,
          'version': SaveData.currentVersion,
          'friendColors': <Object?>[],
          'friendColorOn': <String, Object?>{},
        }),
      );
      final device = <String, Object?>{'version': 15, 'language': 'ko'};
      expect(SaveData.migrate(Map.of(device)), {
        'version': SaveData.currentVersion,
        'language': 'ko',
      });
    });

    test('ALOK1- 백업 글자(v15)로 복구할 때도 소방차로 옮긴다', () {
      final body = base64Url
          .encode(utf8.encode(jsonEncode(tankSave())))
          .replaceAll('=', '');
      final text = '${BackupCode.prefix}$body-${BackupCode.checksum(body)}';
      final d = BackupCode.decode(text).data!;
      expect(d.ownsVehicle('firetruck'), isTrue);
      expect(d.ride, 'firetruck');
      expect(d.paints['firetruck'], 'paint_pink');
      expect(d.stickers['firetruck']!.length, 2);
    });
  });

  group('저장값 옮기기 (탈것 그림이 바뀜, 버전 12 → 13)', () {
    test('예전 스티커는 새 그림의 스티커 자리 안으로 옮겨지고, 좌우 순서는 그대로', () {
      final d = SaveData.decode(
        jsonEncode({
          'version': 12,
          'owned': ['car', 'balloon', 'tank'],
          'stickers': {
            'car': [
              {'k': 'star', 'c': 0xFFFFCC00, 'x': .2, 'y': .65},
              {'k': 'heart', 'c': 0xFFE8352B, 'x': .8, 'y': .65},
            ],
            'balloon': [
              {'k': 'moon', 'c': 0xFF1E6FE0, 'x': .5, 'y': .2},
            ],
            'tank': [
              {'k': 'paw', 'c': 0xFF19A84A, 'x': .99, 'y': .01},
            ],
          },
        }),
      );
      for (final e in d.stickers.entries) {
        final spec = VehicleArt.spec(Vehicles.byId(e.key)!.kind);
        for (final st in e.value) {
          expect(
            spec.canPlace(spec.toPx(st)),
            isTrue,
            reason: '${e.key} ${st.kind}',
          );
        }
      }
      final car = d.stickers['car']!;
      expect(car.map((s) => s.kind), [StickerKind.star, StickerKind.heart]);
      expect(car.first.x, lessThan(car.last.x));
      expect(d.stickers['balloon']!.single.color, 0xFF1E6FE0);
    });

    test('지금 버전 저장값은 다시 옮기지 않는다', () {
      final json = <String, Object?>{
        'version': SaveData.currentVersion,
        'owned': ['car'],
        'stickers': {
          'car': [
            {'k': 'star', 'c': 0xFFFFCC00, 'x': .3, 'y': .5},
          ],
        },
      };
      expect(jsonEncode(SaveData.migrate(Map.of(json))), jsonEncode(json));
    });
  });

  group('탑승 흐름', () {
    testWidgets('내 친구 화면: 탈것을 누르면 이름만 말하고, "탑승!"을 눌러야 탄다', (t) async {
      await setSize(t, const Size(844, 390));
      final s = await fresh(rewards: 60);
      await s.buyVehicle('train');
      await s.buyVehicle('balloon');
      await t.pumpWidget(wrap(s, const CharacterScreen()));
      await settle(t);
      // 옷 탭을 닫아서 내 친구 화면은 처음부터 탈것이다
      await t.tap(pressable('기차'));
      await settle(t, 300);
      expect(spoken(s).last, '기차');
      expect(s.ride, isNull, reason: '고르기만 하면 타지 않는다');
      await t.tap(pressable('탑승'));
      await settle(t, 300);
      expect(s.ride, 'train');
      expect(spoken(s).last, '출발!');
      // 다른 탈것을 골라도 타던 탈것은 그대로, 다시 탑승해야 바뀐다
      await t.tap(pressable('열기구'));
      await settle(t, 300);
      expect(spoken(s).last, '열기구');
      expect(s.ride, 'train');
      await t.tap(pressable('탑승'));
      await settle(t, 300);
      expect(s.ride, 'balloon');
      await t.tap(pressable('내리기'));
      await settle(t, 300);
      expect(s.ride, isNull);
      expect(t.takeException(), isNull);
    });

    testWidgets('꾸미기 화면: 탈것을 바꾸면 이름을 말하고, "탑승!"을 눌러야 탄다', (t) async {
      await setSize(t, const Size(1280, 800));
      final s = await fresh(rewards: 60);
      await s.buyVehicle('train');
      await s.buyVehicle('car');
      await t.pumpWidget(wrap(s, const GarageScreen(vehicleId: 'train')));
      await settle(t);
      await t.tap(pressable('자동차'));
      await settle(t, 300);
      expect(spoken(s).last, '자동차');
      expect(s.ride, isNull);
      await t.tap(pressable('탑승'));
      await settle(t, 300);
      expect(s.ride, 'car');
      expect(t.takeException(), isNull);
    });

    testWidgets('상점: 안 산 탈것은 친구 없이 흐리게, 사면 바로 탄다', (t) async {
      await setSize(t, const Size(844, 390));
      final s = await fresh(rewards: 20);
      await t.pumpWidget(wrap(s, const ShopScreen(startWithVehicles: true)));
      await settle(t);
      await t.tap(pressable('열기구, 코인 20개'));
      await settle(t, 300);
      expect(spoken(s).last, '열기구');
      // 무대: 흐린 열기구, 친구는 타지 않는다 (탈 수 있는 줄 알지 않게)
      final preview = find.byKey(const ValueKey('shop-unowned-preview'));
      expect(preview, findsOneWidget);
      final ride = t.widget<RideView>(
        find.descendant(of: preview, matching: find.byType(RideView)),
      );
      expect(ride.vehicleId, 'balloon');
      expect(ride.showRider, isFalse);
      expect(s.ride, isNull);
      await t.tap(pressable('코인 20개로 사기'));
      await settle(t, 400);
      expect(find.byType(Dialog), findsOneWidget, reason: '큰 ✔ / ✖ 확인 창');
      await t.tap(pressable('네'));
      await settle(t, 600);
      expect(s.ownsVehicle('balloon'), isTrue);
      expect(s.ride, 'balloon', reason: '"탑승!"을 또 누르지 않아도 바로 탄다');
      expect(preview, findsNothing);
      final riding = t.widget<RideView>(find.byType(RideView));
      expect(riding.showRider, isTrue);
      expect(pressable('내리기'), findsOneWidget);
      // 같은 탈것을 다시 누르면 내리기 (그대로)
      await t.tap(pressable('내리기'));
      await settle(t, 300);
      expect(s.ride, isNull);
      expect(t.takeException(), isNull);
    });

    testWidgets('상점: 코인이 모자란 탈것도 친구 없이 흐리게만 보인다', (t) async {
      await setSize(t, const Size(568, 320));
      final s = await fresh(rewards: 0);
      await t.pumpWidget(wrap(s, const ShopScreen(startWithVehicles: true)));
      await settle(t);
      await t.tap(pressable('소방차, 코인 50개'));
      await settle(t, 300);
      final preview = find.byKey(const ValueKey('shop-unowned-preview'));
      expect(preview, findsOneWidget);
      expect(
        t
            .widget<RideView>(
              find.descendant(of: preview, matching: find.byType(RideView)),
            )
            .showRider,
        isFalse,
      );
      expect(s.ride, isNull);
      expect(t.takeException(), isNull);
    });
  });

  group('한 화면에 모두 (밀어서 보기 없음)', () {
    for (final size in const [
      Size(568, 320),
      Size(844, 390),
      Size(1280, 800),
    ]) {
      final name = '${size.width.toInt()}x${size.height.toInt()}';

      testWidgets('꾸미기: $name에서 탈것 7종·스티커 10종·색 6가지가 넘치지 않고 보인다', (t) async {
        await setSize(t, size);
        final s = await fresh(rewards: 160);
        for (final v in Vehicles.all) {
          await s.buyVehicle(v.id);
        }
        await t.pumpWidget(wrap(s, const GarageScreen()));
        await settle(t);
        expect(t.takeException(), isNull);
        expect(find.byType(Scrollable), findsNothing);
        final screen = Offset.zero & size;
        void allOnScreen(List<Finder> fs) {
          for (final f in fs) {
            for (final e in f.evaluate()) {
              final r = t.getRect(find.byWidget(e.widget));
              expect(
                screen.contains(r.bottomRight - const Offset(1, 1)),
                isTrue,
              );
            }
          }
        }

        final stickers = pressable('스티커');
        expect(stickers, findsNWidgets(StickerKind.values.length + 1));
        allOnScreen([stickers]);
        expect(pressable('지우개'), findsNothing, reason: '같은 스티커를 눌러서 뗀다');
        // 좁은 판은 색을 '물감' 탭에서 크게 고른다 (칸을 60px 이상으로)
        if (pressable('물감').evaluate().isNotEmpty) {
          expect(pressable('색'), findsNothing);
          await t.tap(pressable('물감'));
          await settle(t, 300);
        }
        expect(pressable('색'), findsNWidgets(6));
        allOnScreen([pressable('색')]);
        expect(t.takeException(), isNull);
        // 고르기: 모두 보이거나, 큰 화살표로 하나씩 넘긴다
        final all = Vehicles.all.every(
          (v) => pressable(v.name).evaluate().isNotEmpty,
        );
        if (!all) {
          expect(pressable('다음 쪽'), findsOneWidget);
          await t.tap(pressable('다음 쪽'));
          await settle(t, 300);
          expect(t.takeException(), isNull);
        }
      });

      testWidgets('꾸미기: $name에서 스티커·색·색칠 칸이 모두 60px 이상', (t) async {
        await setSize(t, size);
        final s = await fresh(rewards: 160);
        for (final v in Vehicles.all) {
          await s.buyVehicle(v.id);
        }
        await t.pumpWidget(wrap(s, const GarageScreen()));
        await settle(t);
        void atLeast60(Finder f, int count, String what) {
          expect(f, findsNWidgets(count), reason: what);
          for (final e in f.evaluate()) {
            final r = t.getRect(find.byWidget(e.widget));
            expect(
              r.width >= 60 && r.height >= 60,
              isTrue,
              reason:
                  '$what ${r.width.toStringAsFixed(1)}x'
                  '${r.height.toStringAsFixed(1)}',
            );
          }
        }

        // 스티커 칸 (탭 '스티커'는 빼고 StickerIcon이 든 칸만)
        final stickerCells = find.ancestor(
          of: find.byType(StickerIcon),
          matching: pressable('스티커'),
        );
        atLeast60(stickerCells, StickerKind.values.length, '스티커');
        if (pressable('물감').evaluate().isNotEmpty) {
          await t.tap(pressable('물감'));
          await settle(t, 300);
        }
        atLeast60(pressable('색'), 6, '색');
        await t.tap(pressable('색칠'));
        await settle(t, 300);
        final paints = find.byWidgetPredicate(
          (w) =>
              w is Pressable &&
              Vehicles.paints.any(
                (p) => w.semanticLabel?.startsWith(p.name) ?? false,
              ),
        );
        atLeast60(paints, Vehicles.paints.length, '색칠');
        expect(t.takeException(), isNull);
      });

      testWidgets('색칠: $name에서 코인이 모자라면 모으자는 안내와 진행 막대', (t) async {
        await setSize(t, size);
        final s = await fresh(rewards: 6);
        await s.buyVehicle('balloon');
        expect(s.coins, lessThan(Vehicles.paintPrice));
        await t.pumpWidget(wrap(s, const GarageScreen()));
        await settle(t);
        await t.tap(pressable('색칠'));
        await settle(t, 300);
        await t.tap(pressable('파란색, 코인 10개'));
        await settle(t, 300);
        expect(find.byType(Dialog), findsNothing, reason: '결제·구매 창으로 보내지 않는다');
        expect(find.textContaining('놀이하면서 코인을 모아요'), findsOneWidget);
        expect(find.byType(LinearProgressIndicator), findsOneWidget);
        expect(s.paintOf('balloon').id, 'paint_pink');
        expect(t.takeException(), isNull);
      });

      testWidgets('내 친구·상점 탈것: $name에서 7종이 모두 화면 안에', (t) async {
        await setSize(t, size);
        final s = await fresh(rewards: 160);
        for (final v in Vehicles.all) {
          await s.buyVehicle(v.id);
        }
        final screen = Offset.zero & size;
        await t.pumpWidget(wrap(s, const CharacterScreen()));
        await settle(t);
        expect(find.byType(PagedGrid), findsWidgets);
        for (final v in Vehicles.all) {
          final r = t.getRect(pressable(v.name));
          expect(
            screen.contains(r.bottomRight - const Offset(1, 1)),
            isTrue,
            reason: v.name,
          );
        }
        await t.pumpWidget(wrap(s, const ShopScreen(startWithVehicles: true)));
        await settle(t);
        for (final v in Vehicles.all) {
          final r = t.getRect(pressable('${v.name}, 가지고 있음'));
          expect(
            screen.contains(r.bottomRight - const Offset(1, 1)),
            isTrue,
            reason: v.name,
          );
        }
        expect(t.takeException(), isNull);
      });
    }
  });
}
