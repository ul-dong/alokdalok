// 한글·셈·시계·동전 놀이와 놀이터 둘째 쪽 미리보기
// (shots/new_<놀이>_<단계>_<언어>_<폭>.png, 힌트는 ..._hint_, 낱말 그림은 pics.png)
// 실행: flutter test test_preview/new_games_preview_test.dart --update-goldens
import 'dart:math';

import 'package:alokdalok/data/pic_kinds.dart';
import 'package:alokdalok/games/common/pic_art.dart';
import 'package:alokdalok/games/common/quiz_widgets.dart';
import 'package:alokdalok/games/game_entry.dart';
import 'package:alokdalok/l10n/l10n.dart';
import 'package:alokdalok/screens/playground_screen.dart';
import 'package:alokdalok/screens/stage_picker.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/widgets/paged_grid.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/l10n_screens.dart';

const _sizes = [Size(568, 320), Size(844, 390), Size(1280, 800)];

Future<void> _pump(WidgetTester t, int ms) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  tearDown(() => L10n.use(AppLanguage.fallback));

  Future<void> shot(
    WidgetTester t,
    Size size,
    String code,
    Widget page,
    String name, {
    Future<void> Function()? act,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = await l10nState(code);
    await t.pumpWidget(l10nApp(s, page, code));
    await _pump(t, 3500);
    await act?.call();
    await expectLater(
      find.byType(MaterialApp).first,
      matchesGoldenFile('shots/new_${name}_${code}_${size.width.toInt()}.png'),
    );
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 12));
  }

  for (final size in _sizes) {
    for (final code in ['ko', 'en']) {
      final kinds = GameKind.playable(code).skip(PlaygroundScreen.firstPage);
      for (var page = 0; page < 2; page++) {
        testWidgets('놀이터 $page $code $size', (t) async {
          await shot(
            t,
            size,
            code,
            const PlaygroundScreen(),
            'playground$page',
            act: page == 0
                ? null
                : () async {
                    await t.tap(find.byType(PageArrow));
                    await _pump(t, 500);
                  },
          );
        }, skip: page == 1 && kinds.isEmpty);
      }
      for (final kind in kinds) {
        testWidgets('${kind.name} 단계 고르기 $code $size', (t) async {
          await shot(
            t,
            size,
            code,
            StagePicker(game: kind),
            'stages_${kind.name}',
          );
        });
        for (var id = 1; id <= kind.stageCount; id++) {
          testWidgets('${kind.name} $id $code $size', (t) async {
            final page = gameScreen(kind, id, random: Random(id * 7));
            await shot(t, size, code, page, '${kind.name}_$id');
            if (code == 'en') return;
            // 한 번 틀린 뒤의 그림 힌트
            await shot(
              t,
              size,
              code,
              gameScreen(kind, id, random: Random(id * 7)),
              '${kind.name}_${id}_hint',
              act: () async {
                final dynamic game = t.state(
                  find.byWidgetPredicate(
                    (w) => w.runtimeType == page.runtimeType,
                  ),
                );
                final int answer = game.round.question.answerIndex as int;
                await t.tap(find.byType(QuizTile).at(answer == 0 ? 1 : 0));
                await _pump(t, 1400);
              },
            );
          });
        }
      }
    }
  }

  testWidgets('낱말 그림', (t) async {
    t.view.physicalSize = const Size(900, 560);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        home: ColoredBox(
          color: Colors.white,
          child: Wrap(
            children: [for (final k in PicKind.values) PicIcon(k, size: 180)],
          ),
        ),
      ),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('shots/new_pics.png'),
    );
  });
}
