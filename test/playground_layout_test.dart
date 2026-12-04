// 놀이터: 세로가 넉넉한 화면은 두 줄로 크게, 휴대폰은 한 줄. 놀이 칸은 겹치지 않고 60px 이상.
import 'package:alokdalok/l10n/l10n.dart';
import 'package:alokdalok/screens/playground_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'l10n_screens.dart';

void main() {
  tearDown(() => L10n.use(AppLanguage.fallback));

  for (final (size, rows) in const [
    (Size(568, 320), 1),
    (Size(844, 390), 1),
    (Size(1024, 768), 2),
    (Size(1280, 800), 2),
  ]) {
    testWidgets('놀이터 ${size.width}x${size.height}: $rows줄', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = await l10nState('ko');
      await t.pumpWidget(l10nApp(s, const PlaygroundScreen(), 'ko'));
      await t.pump(const Duration(milliseconds: 600));
      expect(t.takeException(), isNull);
      final rects = [
        for (final e in find.byType(PlaygroundRide).evaluate())
          t.getRect(find.byWidget(e.widget)),
      ];
      expect(rects, hasLength(5));
      expect(rects.map((r) => r.top.round()).toSet(), hasLength(rows));
      for (var i = 0; i < 5; i++) {
        expect(rects[i].shortestSide, greaterThanOrEqualTo(60));
        for (var j = i + 1; j < 5; j++) {
          expect(rects[i].overlaps(rects[j]), isFalse);
        }
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 3));
    });
  }
}
