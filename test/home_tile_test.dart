// 홈의 큰 칸(휴대폰): 놀이 이름이 뒤 언덕 경계에 걸치지 않고 칸 색 면 안에 다 들어간다.
import 'package:alokdalok/l10n/l10n.dart';
import 'package:alokdalok/screens/home_screen.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'l10n_screens.dart';

void main() {
  tearDown(() => L10n.use(AppLanguage.fallback));

  for (final size in const [Size(568, 320), Size(844, 390)]) {
    for (final code in ['ko', 'en']) {
      for (final kind in [null, ...GameKind.playable(code)]) {
        testWidgets('$code ${kind?.name ?? '놀이터 가기'} ${size.width}', (t) async {
          t.view.physicalSize = size;
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.reset);
          final s = await l10nState(code);
          if (kind != null) await s.rememberPlay(kind, 1);
          await t.pumpWidget(l10nApp(s, const HomeScreen(), code));
          await t.pump(const Duration(milliseconds: 600));
          final text = find.text(kind?.title ?? L10n.current.home_playground);
          final tile = t.getRect(
            find.ancestor(of: text, matching: find.byType(Pressable)).first,
          );
          final label = t.getRect(text);
          expect(label.left, greaterThan(tile.left + 6));
          expect(
            label.right,
            lessThan(tile.left + tile.width * homeTileLabel - 4),
          );
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 3));
        });
      }
    }
  }
}
