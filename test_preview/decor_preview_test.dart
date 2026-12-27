// 친구 전용 꾸미기 미리보기 (shots/decor_<화면>_<폭>.png, decor_toggle.png)
// 실행: flutter test test_preview/decor_preview_test.dart --update-goldens
import 'dart:math';

import 'package:alokdalok/app.dart';
import 'package:alokdalok/character/friend_art.dart';
import 'package:alokdalok/character/zodiac.dart';
import 'package:alokdalok/core/app_theme.dart';
import 'package:alokdalok/data/friend_decor.dart';
import 'package:alokdalok/games/game_entry.dart';
import 'package:alokdalok/screens/character_screen.dart';
import 'package:alokdalok/services/audio_service.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/services/save_data.dart';
import 'package:alokdalok/services/storage_service.dart';
import 'package:alokdalok/shop/item_widgets.dart';
import 'package:alokdalok/shop/shop_screen.dart';
import 'package:alokdalok/vehicle/ride_view.dart';
import 'package:alokdalok/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// [z] 친구가 꾸민 모습·곁 소품을 모두 사서 입은 상태 (코인은 놀이로 모은 것처럼 넉넉히)
Future<GameState> dressed(Zodiac z, {bool wear = true, String? ride}) async {
  final storage = MemoryStorage();
  final d = SaveData.decode(null)
    ..cameraNoticeSeen = true
    ..coins = 200
    ..zodiac = z
    ..nicknameChosen = true;
  if (ride != null) d.owned.add(ride);
  d.ride = ride;
  storage.raw = d.encode();
  final s = GameState(storage: storage, audio: RecordingAudio());
  await s.load();
  await s.setNickname('별이');
  for (final k in DecorKind.values) {
    await s.buyDecor(FriendDecors.of(z, k));
    if (!wear) await s.toggleDecor(FriendDecors.of(z, k));
  }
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

Finder _pressable(String label) =>
    find.byWidgetPredicate((w) => w is Pressable && w.semanticLabel == label);

void main() {
  for (final size in const [Size(568, 320), Size(844, 390), Size(1280, 800)]) {
    final w = size.width.toInt();

    testWidgets('decor home $w', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      final s = await dressed(Zodiac.tiger);
      await t.pumpWidget(AlokdalokApp(state: s));
      await _pump(t, 20);
      expect(t.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp).first,
        matchesGoldenFile('shots/decor_home_$w.png'),
      );
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 9));
    });

    testWidgets('decor character $w', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      final s = await dressed(Zodiac.dog);
      await t.toggleDecorOff(s, Zodiac.dog, DecorKind.side);
      await t.pumpWidget(_app(s, const CharacterScreen()));
      await _pump(t);
      await t.tap(_pressable('꾸미기'));
      await _pump(t);
      expect(t.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp).first,
        matchesGoldenFile('shots/decor_character_$w.png'),
      );
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('decor shop $w', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      // 꾸민 모습은 샀고, 곁 소품은 골라서 입어 보는 중
      final s = await dressed(Zodiac.trex);
      await t.pumpWidget(_app(s, const ShopScreen(startWithDecor: true)));
      await _pump(t);
      expect(t.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp).first,
        matchesGoldenFile('shots/decor_shop_$w.png'),
      );
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('decor shop try $w', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      final s = await dressed(Zodiac.rabbit, wear: false);
      // 산 것 없이 처음부터: 새 친구로
      await s.setZodiac(Zodiac.monkey);
      await t.pumpWidget(_app(s, const ShopScreen(startWithDecor: true)));
      await _pump(t);
      await t.tap(_pressable('꾸민 모습, 코인 60개'));
      await _pump(t);
      expect(t.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp).first,
        matchesGoldenFile('shots/decor_shop_try_$w.png'),
      );
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('decor game $w', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      final s = await dressed(Zodiac.pig);
      await t.pumpWidget(
        _app(s, gameScreen(GameKind.number, 1, random: Random(7))),
      );
      await _pump(t);
      expect(t.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp).first,
        matchesGoldenFile('shots/decor_game_$w.png'),
      );
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('decor game ride $w', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      final s = await dressed(Zodiac.tiger, ride: 'car');
      await t.pumpWidget(
        _app(s, gameScreen(GameKind.color, 1, random: Random(7))),
      );
      await _pump(t);
      expect(t.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp).first,
        matchesGoldenFile('shots/decor_game_ride_$w.png'),
      );
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });
  }

  // 탈것: 서서 타는 친구(꾸민 모습)와 앉아서 타는 친구(맨몸 앉은 그림) — 모든 탈것
  testWidgets('decor ride', (t) async {
    t.view.physicalSize = const Size(1400, 760);
    t.view.devicePixelRatio = 1;
    final rows = <Widget>[];
    for (final z in const [
      Zodiac.tiger,
      Zodiac.dog,
      Zodiac.rabbit,
      Zodiac.monkey,
      Zodiac.trex,
    ]) {
      final s = await dressed(z, ride: 'car');
      rows.add(
        AppScope(
          state: s,
          child: Row(
            children: [
              for (final v in const [
                'car',
                'balloon',
                'train',
                'rocket',
                'airplane',
                'firetruck',
                'motorcycle',
              ])
                Padding(
                  padding: const EdgeInsets.all(4),
                  child: _OwnedRide(state: s, id: v),
                ),
            ],
          ),
        ),
      );
    }
    await t.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: ColoredBox(
          color: const Color(0xFFE1EEFA),
          child: Column(children: rows),
        ),
      ),
    );
    await _pump(t, 5);
    await expectLater(
      find.byType(MaterialApp).first,
      matchesGoldenFile('shots/decor_ride.png'),
    );
  });

  // 입고 벗어도 몸이 뛰지 않는지: 맨몸 / 꾸민 모습 / + 곁 소품 / 맨몸 위에 꾸민 모습 겹쳐 보기
  testWidgets('decor toggle', (t) async {
    t.view.physicalSize = const Size(1600, 1500);
    t.view.devicePixelRatio = 1;
    Widget cell(Zodiac z, int mode) => Container(
      width: 96,
      height: 116,
      margin: const EdgeInsets.all(1),
      color: mode == 3 ? const Color(0xFFDDDDDD) : const Color(0xFFE1EEFA),
      child: CustomPaint(
        foregroundPainter: _FeetLine(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (mode != 3)
              CustomPaint(painter: FriendPainter(z, outfit: mode > 0)),
            if (mode == 2) CustomPaint(painter: FriendPainter(z, side: true)),
            if (mode == 3) ...[
              CustomPaint(painter: FriendPainter(z, outfit: true)),
              Opacity(
                opacity: .5,
                child: CustomPaint(painter: FriendPainter(z)),
              ),
            ],
          ],
        ),
      ),
    );
    await t.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: ColoredBox(
          color: Colors.white,
          child: Wrap(
            children: [
              for (final z in Zodiac.values)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [for (var m = 0; m < 4; m++) cell(z, m)],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    await _pump(t, 3);
    await expectLater(
      find.byType(MaterialApp).first,
      matchesGoldenFile('shots/decor_toggle.png'),
    );
  });

  testWidgets('decor tabs', (t) async {
    t.view.physicalSize = const Size(400, 120);
    t.view.devicePixelRatio = 1;
    final s = await dressed(Zodiac.tiger);
    await t.pumpWidget(
      _app(
        s,
        Center(
          child: SectionTabs(
            selected: 1,
            tabs: [
              (SectionTabs.vehicleIcon, '탈것'),
              (SectionTabs.friendIcon(Zodiac.tiger), '꾸미기'),
            ],
            onSelect: (_) {},
          ),
        ),
      ),
    );
    await _pump(t, 3);
    await expectLater(
      find.byType(MaterialApp).first,
      matchesGoldenFile('shots/decor_tabs.png'),
    );
  });
}

extension on WidgetTester {
  Future<void> toggleDecorOff(GameState s, Zodiac z, DecorKind k) =>
      s.toggleDecor(FriendDecors.of(z, k));
}

class _OwnedRide extends StatelessWidget {
  const _OwnedRide({required this.state, required this.id});
  final GameState state;
  final String id;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 190,
    height: 140,
    child: RideView(width: 190, vehicleId: id),
  );
}

/// 발 줄 (캐릭터 좌표 y = 232)
class _FeetLine extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    const d = FriendPainter.design;
    final k = min(s.width / d.width, s.height / d.height);
    final y = (s.height - d.height * k) / 2 + FriendArt.feet.dy * k;
    c.drawLine(
      Offset(0, y),
      Offset(s.width, y),
      Paint()
        ..color = const Color(0x55FF0000)
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
