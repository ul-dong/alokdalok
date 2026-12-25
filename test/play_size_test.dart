// 놀이 화면의 문제 그림·보기 단추·친구 크기 (시안3에 가깝게 키운 크기의 아래 한계).
// 세 화면 크기에서 숫자 놀이 물건·보기 단추, 고르기 놀이 보기 칸, 친구·탈것이 이 크기 이상이다.
import 'dart:math';

import 'package:alokdalok/games/common/game_frame.dart';
import 'package:alokdalok/games/common/object_art.dart';
import 'package:alokdalok/games/common/quiz_widgets.dart';
import 'package:alokdalok/games/game_entry.dart';
import 'package:alokdalok/games/number_game/number_game_screen.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/vehicle/ride_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'game_stage_test.dart' show makeState, wrap, settle;

import 'package:alokdalok/theme/app_widgets.dart';

const _sizes = [Size(568, 320), Size(844, 390), Size(1280, 800)];

/// 화면 너비 → (숫자 물건, 숫자 보기 단추 짧은 변, 고르기 보기 칸 짧은 변, 친구 키, 탈것 그림 너비).
/// 키우기 전(2026-12-24 시안3 첫 배치): 숫자 물건 42·63·89, 탈것 그림 130·212·300.
const _min = {
  568: (50.0, 72.0, 180.0, 125.0, 150.0),
  844: (80.0, 72.0, 240.0, 190.0, 245.0),
  1280: (160.0, 180.0, 420.0, 310.0, 350.0),
};

void main() {
  for (final size in _sizes) {
    final w = size.width.toInt();
    final (obj, btn, tile, friend, ride) = _min[w]!;

    for (final id in [1, 3, 5]) {
      testWidgets('$w 숫자 놀이 $id단계: 물건 $obj·보기 $btn 이상, 친구 키 $friend 이상', (
        t,
      ) async {
        await _setSize(t, size);
        final s = await makeState();
        await t.pumpWidget(
          wrap(s, NumberGameScreen(stageId: id, random: Random(1))),
        );
        await settle(t, 900);
        final icons = find.descendant(
          of: find.byType(QuizCard),
          matching: find.byType(ObjectIcon),
        );
        expect(icons, findsWidgets);
        for (final e in icons.evaluate()) {
          expect(t.getSize(find.byWidget(e.widget)).width, greaterThan(obj));
        }
        final buttons = find.descendant(
          of: find.byType(QuizCard),
          matching: find.byType(AppPillButton),
        );
        expect(buttons, findsWidgets);
        for (final e in buttons.evaluate()) {
          expect(
            t.getSize(find.byWidget(e.widget)).shortestSide,
            greaterThanOrEqualTo(btn),
          );
        }
        expect(
          t.getSize(find.byKey(GameStage.friendKey)).height,
          greaterThan(friend),
        );
        await t.pumpWidget(const SizedBox());
        await settle(t, 3000);
      });
    }

    for (final kind in [GameKind.shape, GameKind.color, GameKind.size]) {
      testWidgets('$w ${kind.name}: 보기 칸 $tile 이상', (t) async {
        await _setSize(t, size);
        final s = await makeState();
        await t.pumpWidget(wrap(s, gameScreen(kind, 1, random: Random(2))));
        await settle(t, 900);
        final tiles = find.byType(QuizTile);
        expect(tiles, findsWidgets);
        for (final e in tiles.evaluate()) {
          expect(
            t.getSize(find.byWidget(e.widget)).shortestSide,
            greaterThan(tile),
          );
        }
        await t.pumpWidget(const SizedBox());
        await settle(t, 3000);
      });
    }

    testWidgets('$w 탈것: 그림을 친구 칸보다 넓게 그려 칸을 채운다 ($ride 이상)', (t) async {
      await _setSize(t, size);
      final s = await makeState(ride: 'car');
      await t.pumpWidget(wrap(s, gameScreen(GameKind.shape, 1)));
      await settle(t, 900);
      final slot = t.getRect(find.byKey(GameStage.friendKey));
      final view = t.getRect(find.byType(RideView));
      expect(view.width, greaterThan(ride));
      expect(view.width, closeTo(slot.width * GameStage.rideScale, .5));
      // 탈것 그림 아래는 모래 길 위, 보기와 겹치지 않는다
      expect(
        slot.right,
        lessThanOrEqualTo(t.getRect(find.byKey(QuizCard.bodyKey)).left),
      );
      await t.pumpWidget(const SizedBox());
      await settle(t, 3000);
    });
  }
}

Future<void> _setSize(WidgetTester t, Size size) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}
