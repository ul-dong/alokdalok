// 낮은 단계는 한 판 3문제 (2027-01-02 사용자 결정): 1~3단계 3문제, 4단계부터 5문제, 짝 맞추기 3판.
import 'dart:math';

import 'package:alokdalok/core/economy.dart';
import 'package:alokdalok/games/game_entry.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/theme/app_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'game_stage_test.dart' show makeState, wrap, settle, setSize;

void main() {
  test('1~3단계 3문제, 4단계부터 5문제, 짝 맞추기는 모든 단계 3판', () {
    expect(Economy.shortQuestionsPerSession, 3);
    expect(Economy.shortStageMax, 3);
    for (final k in GameKind.values) {
      for (var id = 1; id <= k.stageCount; id++) {
        final want = k == GameKind.match ? 3 : (id <= 3 ? 3 : 5);
        expect(k.questionsAt(id), want, reason: '${k.name} $id단계');
      }
    }
  });

  for (final size in const [Size(568, 320), Size(844, 390), Size(1280, 800)]) {
    testWidgets('발자국 돌 수가 단계를 따른다 (${size.width.toInt()})', (t) async {
      await setSize(t, size);
      final s = await makeState();
      for (final k in GameKind.values) {
        for (final id in {1, 3, min(4, k.stageCount)}) {
          await t.pumpWidget(wrap(s, gameScreen(k, id, random: Random(3))));
          await settle(t, 900);
          expect(
            t.widget<ProgressTrack>(find.byType(ProgressTrack)).total,
            k.questionsAt(id),
            reason: '${k.name} $id단계',
          );
          expect(t.takeException(), isNull, reason: '${k.name} $id단계 넘침');
          await t.pumpWidget(const SizedBox());
          await settle(t, 1500);
        }
      }
    });
  }
}
