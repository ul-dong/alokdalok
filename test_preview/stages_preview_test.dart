// 놀이 다섯 가지의 모든 단계 (보기가 다 나온 첫 화면): shots/stage_<놀이><단계>_<폭>.png
import 'dart:math';

import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/games/game_entry.dart';
import 'package:alokdalok/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/l10n_screens.dart';

void main() {
  tearDown(() => L10n.use(AppLanguage.fallback));
  for (final size in l10nSizes) {
    // 앱은 높이 340 미만이면 통째로 줄여 그린다 (568x320 → 603.5x340)
    final k = size.height < 340 ? size.height / 340 : 1.0;
    for (final kind in GameKind.values) {
      for (var id = 1; id <= kind.stageCount; id++) {
        final name = '${kind.name}${id}_${size.width.toInt()}';
        testWidgets(name, (t) async {
          t.view.physicalSize = size;
          t.view.devicePixelRatio = k;
          addTearDown(t.view.reset);
          final s = await l10nState('ko');
          await t.pumpWidget(
            l10nApp(s, gameScreen(kind, id, random: Random(id * 3)), 'ko'),
          );
          for (var i = 0; i < 15; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
          await expectLater(
            find.byType(MaterialApp).first,
            matchesGoldenFile('shots/stage_$name.png'),
          );
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 3));
        });
      }
    }
  }
}
