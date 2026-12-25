// 모든 놀이의 공통 배치: 모든 단계·세 화면 크기·두 언어에서
// 다시 듣기는 위 말풍선, 큰 친구는 왼쪽 아래, 보기는 그 사이에 겹치지 않게 60px 이상으로, 발자국 돌은 보기 아래.
import 'dart:math';

import 'package:alokdalok/games/common/game_frame.dart';
import 'package:alokdalok/games/common/paw_stones.dart';
import 'package:alokdalok/games/common/quiz_widgets.dart';
import 'package:alokdalok/games/game_entry.dart';
import 'package:alokdalok/games/number_game/number_game_screen.dart';
import 'package:alokdalok/l10n/l10n.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'l10n_screens.dart';

import 'package:alokdalok/theme/app_widgets.dart';

void main() {
  tearDown(() => L10n.use(AppLanguage.fallback));

  for (final size in l10nSizes) {
    for (final kind in GameKind.values) {
      testWidgets('${kind.name} ${size.width.toInt()}', (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        for (final code in ['ko', 'en']) {
          if (!GameKind.playable(code).contains(kind)) continue;
          for (var id = 1; id <= kind.stageCount; id++) {
            final why = '$code ${kind.name} $id단계';
            final s = await l10nState(code);
            await t.pumpWidget(
              l10nApp(s, gameScreen(kind, id, random: Random(id)), code),
            );
            for (var i = 0; i < 10; i++) {
              await t.pump(const Duration(milliseconds: 100));
            }
            expect(t.takeException(), isNull, reason: why);

            final card = t.getRect(find.byKey(QuizCard.bodyKey));
            final bubble = t.getRect(find.byKey(QuizCard.bubbleKey));
            final replay = t.getRect(find.byType(ReplayButton));
            // 다시 듣기는 위 말풍선의 왼쪽 끝
            expect(replay.left - bubble.left, lessThan(24), reason: why);
            expect(bubble.contains(replay.center), isTrue, reason: why);
            expect(replay.width, QuizCard.replaySize, reason: why);
            // 큰 친구는 왼쪽 아래, 보기 자리 왼쪽에
            final friend = t.getRect(find.byKey(GameStage.friendKey));
            expect(friend.right, lessThanOrEqualTo(card.left), reason: why);
            expect(friend.bottom, greaterThan(size.height * .8), reason: why);

            final choices = kind == GameKind.number
                ? find.descendant(
                    of: find.byType(QuizCard),
                    matching: find.byType(AppPillButton),
                  )
                : find.byType(QuizTile);
            expect(choices, findsAtLeastNWidgets(2), reason: why);
            final rects = [
              for (final e in choices.evaluate())
                t.getRect(find.byWidget(e.widget)),
            ];
            for (var i = 0; i < rects.length; i++) {
              final r = rects[i];
              expect(r.shortestSide, greaterThanOrEqualTo(60), reason: why);
              expect(r.top, greaterThanOrEqualTo(replay.bottom), reason: why);
              expect(r.left, greaterThanOrEqualTo(card.left), reason: why);
              expect(r.right, lessThanOrEqualTo(card.right + .01), reason: why);
              expect(
                r.bottom,
                lessThanOrEqualTo(card.bottom + .01),
                reason: why,
              );
              for (final other in rects.skip(i + 1)) {
                expect(r.overlaps(other), isFalse, reason: why);
              }
            }
            // 태블릿: 흩어 놓은 물건도 크고 서로 겹치지 않는다
            final scatter = find.byType(ScatterField);
            if (size.width == 1280 && scatter.evaluate().isNotEmpty) {
              final things = [
                for (final e
                    in find
                        .descendant(
                          of: scatter,
                          matching: find.byType(Positioned),
                        )
                        .evaluate())
                  t.getRect(find.byWidget(e.widget)),
              ];
              for (var i = 0; i < things.length; i++) {
                expect(things[i].width, greaterThan(100), reason: why);
                for (final other in things.skip(i + 1)) {
                  expect(things[i].overlaps(other), isFalse, reason: why);
                }
              }
            }
            // 발자국 돌은 보기 아래 모래 길에
            expect(
              t.getRect(find.byType(PawStones)).top,
              greaterThanOrEqualTo(card.bottom - 1),
              reason: why,
            );
            await t.pumpWidget(const SizedBox());
            await t.pump(const Duration(seconds: 3));
          }
        }
      });
    }
  }
}
