// 친구 색 바꾸기 미리보기 (shots/color_<화면>_<폭>.png, color_all.png)
// 실행: flutter test test_preview/friend_color_preview_test.dart --update-goldens
import 'dart:math';

import 'package:alokdalok/app.dart';
import 'package:alokdalok/character/friend_art.dart';
import 'package:alokdalok/character/zodiac.dart';
import 'package:alokdalok/core/app_theme.dart';
import 'package:alokdalok/data/friend_colors.dart';
import 'package:alokdalok/data/friend_decor.dart';
import 'package:alokdalok/games/game_entry.dart';
import 'package:alokdalok/screens/character_screen.dart';
import 'package:alokdalok/services/audio_service.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/services/save_data.dart';
import 'package:alokdalok/services/storage_service.dart';
import 'package:alokdalok/vehicle/ride_view.dart';
import 'package:alokdalok/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// [z] 친구에게 [color]를 사서 칠한 상태 (코인은 놀이로 모은 것처럼 넉넉히)
Future<GameState> painted(
  Zodiac z,
  String? color, {
  String? ride,
  bool decor = false,
  List<String> alsoOwn = const [],
}) async {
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
  for (final c in alsoOwn) {
    await s.buyFriendColor(c);
  }
  if (decor) {
    for (final k in DecorKind.values) {
      await s.buyDecor(FriendDecors.of(z, k));
    }
  }
  if (color != null) {
    await s.buyFriendColor(color);
    await s.setFriendColor(color);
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

    testWidgets('color character $w', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      final s = await painted(Zodiac.tiger, 'mint', alsoOwn: ['sky']);
      await t.pumpWidget(_app(s, const CharacterScreen()));
      await _pump(t);
      await t.tap(_pressable('색깔'));
      await _pump(t);
      expect(t.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp).first,
        matchesGoldenFile('shots/color_character_$w.png'),
      );
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('color home $w', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      final s = await painted(Zodiac.dragon, 'purple');
      await t.pumpWidget(AlokdalokApp(state: s));
      await _pump(t, 20);
      expect(t.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp).first,
        matchesGoldenFile('shots/color_home_$w.png'),
      );
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 9));
    });

    testWidgets('color game $w', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      final s = await painted(Zodiac.sheep, 'sky');
      await t.pumpWidget(
        _app(s, gameScreen(GameKind.number, 1, random: Random(7))),
      );
      await _pump(t);
      expect(t.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp).first,
        matchesGoldenFile('shots/color_game_$w.png'),
      );
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('color game ride $w', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      final s = await painted(Zodiac.triceratops, 'pink', ride: 'car');
      await t.pumpWidget(
        _app(s, gameScreen(GameKind.color, 1, random: Random(7))),
      );
      await _pump(t);
      expect(t.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp).first,
        matchesGoldenFile('shots/color_game_ride_$w.png'),
      );
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('color decor $w', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      final s = await painted(Zodiac.dog, 'purple', decor: true);
      await t.pumpWidget(_app(s, const CharacterScreen()));
      await _pump(t);
      await t.tap(_pressable('꾸미기'));
      await _pump(t);
      expect(t.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp).first,
        matchesGoldenFile('shots/color_decor_$w.png'),
      );
      await t.pumpWidget(const SizedBox());
    });
  }

  // 24마리 x (원래 + 고를 수 있는 색): 서 있는 그림 / 앉은 그림 / 꾸민 모습
  for (final pose in const ['stand', 'sit', 'outfit']) {
    testWidgets('color all $pose', (t) async {
      t.view.physicalSize = const Size(1240, 2400);
      t.view.devicePixelRatio = 1;
      Widget cell(Zodiac z, Color? tint) => Container(
        width: 96,
        height: 116,
        margin: const EdgeInsets.all(1),
        color: const Color(0xFFE1EEFA),
        child: pose == 'sit'
            ? CustomPaint(painter: _SitPainter(z, tint))
            : CustomPaint(
                painter: FriendPainter(z, outfit: pose == 'outfit', tint: tint),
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
                  if (pose != 'sit' || FriendArt.sitters.contains(z))
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          cell(z, null),
                          for (final c in FriendColors.forFriend(z))
                            cell(z, c.color),
                          for (
                            var i = FriendColors.forFriend(z).length;
                            i < 4;
                            i++
                          )
                            const SizedBox(width: 98),
                        ],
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
        matchesGoldenFile('shots/color_all_$pose.png'),
      );
    });
  }

  // 확인용: 여섯 친구 x (원래 + 고를 수 있는 색), 크게
  testWidgets('color six', (t) async {
    t.view.physicalSize = const Size(900, 900);
    t.view.devicePixelRatio = 1;
    Widget cell(Zodiac z, Color? tint) => Container(
      width: 160,
      height: 140,
      margin: const EdgeInsets.all(2),
      color: const Color(0xFFE1EEFA),
      child: CustomPaint(painter: FriendPainter(z, tint: tint)),
    );
    await t.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: ColoredBox(
          color: Colors.white,
          child: Column(
            children: [
              for (final z in const [
                Zodiac.tiger,
                Zodiac.rabbit,
                Zodiac.dragon,
                Zodiac.sheep,
                Zodiac.trex,
                Zodiac.pteranodon,
              ])
                Row(
                  children: [
                    cell(z, null),
                    for (final c in FriendColors.forFriend(z)) cell(z, c.color),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
    await _pump(t, 3);
    await expectLater(
      find.byType(MaterialApp).first,
      matchesGoldenFile('shots/color_six.png'),
    );
  });

  testWidgets('color ride', (t) async {
    t.view.physicalSize = const Size(1400, 600);
    t.view.devicePixelRatio = 1;
    final rows = <Widget>[];
    for (final (z, c) in const [
      (Zodiac.tiger, 'sky'),
      (Zodiac.rabbit, 'purple'),
      (Zodiac.trex, 'peach'),
      (Zodiac.horse, 'mint'),
    ]) {
      final s = await painted(z, c, ride: 'car');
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
                  child: SizedBox(
                    width: 190,
                    height: 140,
                    child: RideView(width: 190, vehicleId: v),
                  ),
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
      matchesGoldenFile('shots/color_ride.png'),
    );
  });
}

/// 앉은 그림 (탈것에 앉는 모습) 칸에 맞춰
class _SitPainter extends CustomPainter {
  _SitPainter(this.z, this.tint) : super(repaint: FriendArt.revision);
  final Zodiac z;
  final Color? tint;

  @override
  void paint(Canvas canvas, Size size) {
    final img = FriendArt.image(z, sit: true);
    if (img == null) return;
    FriendArt.drawArt(
      canvas,
      FriendArt.pathOf(z, sit: true),
      img,
      FriendArt.fitRect(img, Offset.zero & size),
      tint: tint,
    );
  }

  @override
  bool shouldRepaint(_SitPainter old) => old.z != z || old.tint != tint;
}
