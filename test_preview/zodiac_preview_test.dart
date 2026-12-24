import 'package:alokdalok/character/character_view.dart';
import 'package:alokdalok/character/friend_art.dart';
import 'package:alokdalok/character/zodiac.dart';
import 'package:alokdalok/core/app_theme.dart';
import 'package:alokdalok/character/animal_painter.dart' show CharMood;
import 'package:alokdalok/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screens_preview_test.dart' show st;

/// 친구 그림 (이미지 에셋) 미리보기.
/// shots/zodiac.png: 24마리 작은 칸, shots/zodiac_big.png: 원래 크기(200 x 240, 발바닥 선 표시),
/// shots/zodiac_sit.png: 탈것용 앉은 그림 13장
void main() {
  Widget sheet(Widget child, {Color color = Colors.white}) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildAppTheme(),
    home: RepaintBoundary(
      child: Container(color: color, child: child),
    ),
  );

  testWidgets('zodiac', (t) async {
    t.view.physicalSize = const Size(1200, 760);
    t.view.devicePixelRatio = 1;
    await t.pumpWidget(
      sheet(
        color: const Color(0xFFF4F4F6),
        Wrap(
          children: [
            for (final z in Zodiac.values)
              SizedBox(
                width: 150,
                height: 180,
                child: CustomPaint(painter: FriendPainter(z, small: true)),
              ),
          ],
        ),
      ),
    );
    await expectLater(
      find.byType(RepaintBoundary).first,
      matchesGoldenFile('shots/zodiac.png'),
    );
  });

  // 크게 보기: 24마리를 원래 크기(200 x 240)로. 빨간 선 = 발바닥 (예전 그림과 같은 땅)
  testWidgets('zodiac big', (t) async {
    t.view.physicalSize = const Size(1200, 960);
    t.view.devicePixelRatio = 1;
    await t.pumpWidget(
      sheet(
        Wrap(
          children: [
            for (final z in Zodiac.values)
              Stack(
                children: [
                  SizedBox(
                    width: 200,
                    height: 240,
                    child: CustomPaint(painter: FriendPainter(z)),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: FriendArt.feet.dy,
                    child: Container(height: 1, color: Colors.red),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
    await expectLater(
      find.byType(RepaintBoundary).first,
      matchesGoldenFile('shots/zodiac_big.png'),
    );
  });

  testWidgets('zodiac sit', (t) async {
    t.view.physicalSize = const Size(1200, 480);
    t.view.devicePixelRatio = 1;
    await t.pumpWidget(
      sheet(
        Wrap(
          children: [
            for (final z in FriendArt.sitters)
              SizedBox(
                width: 170,
                height: 220,
                child: CustomPaint(painter: _SitPainter(z)),
              ),
          ],
        ),
      ),
    );
    await expectLater(
      find.byType(RepaintBoundary).first,
      matchesGoldenFile('shots/zodiac_sit.png'),
    );
  });

  // 기분: 보통 · 기쁨(통통) · 생각(갸웃) 을 시간 여러 곳에서
  testWidgets('zodiac moods', (t) async {
    t.view.physicalSize = const Size(900, 300);
    t.view.devicePixelRatio = 1;
    final s = await st();
    await t.pumpWidget(
      AppScope(
        state: s,
        child: sheet(
          Row(
            children: [
              for (final mood in CharMood.values)
                CharacterView(
                  equipped: const {},
                  zodiac: Zodiac.tiger,
                  mood: mood,
                  size: 200,
                ),
            ],
          ),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 700));
    await expectLater(
      find.byType(RepaintBoundary).first,
      matchesGoldenFile('shots/zodiac_moods.png'),
    );
  });
}

class _SitPainter extends CustomPainter {
  _SitPainter(this.zodiac);
  final Zodiac zodiac;

  @override
  void paint(Canvas canvas, Size size) {
    final img = FriendArt.image(zodiac, sit: true);
    if (img == null) return;
    FriendArt.draw(
      canvas,
      img,
      FriendArt.fitRect(img, (Offset.zero & size).deflate(8)),
    );
  }

  @override
  bool shouldRepaint(_SitPainter old) => old.zodiac != zodiac;
}
