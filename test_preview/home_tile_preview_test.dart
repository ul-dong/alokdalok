// 홈 큰 칸 미리보기: 마지막 놀이 다섯 가지를 한국어·영어로 (shots/tile_<언어>_<놀이>_<폭>.png)
import 'package:alokdalok/l10n/l10n.dart';
import 'package:alokdalok/screens/home_screen.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/l10n_screens.dart';

void main() {
  tearDown(() => L10n.use(AppLanguage.fallback));

  for (final size in l10nSizes) {
    for (final code in ['ko', 'en']) {
      for (final kind in [null, ...GameKind.values]) {
        final name = '${code}_${kind?.name ?? 'none'}_${size.width.toInt()}';
        testWidgets(name, (t) async {
          t.view.physicalSize = size;
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.reset);
          final s = await l10nState(code);
          if (kind != null) await s.rememberPlay(kind, 1);
          await t.pumpWidget(l10nApp(s, const HomeScreen(), code));
          await t.pump(const Duration(milliseconds: 600));
          await expectLater(
            find.byType(MaterialApp).first,
            matchesGoldenFile('shots/tile_$name.png'),
          );
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 3));
        });
      }
    }
  }
}
