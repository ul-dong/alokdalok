// 아이폰 사파리 가로에서 "하단 부분이 잘려 보인다": 예전 web/index.html 은 앱 전체를 안전 영역 안쪽 상자에
// 넣어서, 장면이 아래(홈 막대 위)·양옆(노치 쪽)에서 반듯하게 잘리고 그 밖은 빈 띠로 보였다.
// 이제 앱은 화면 끝까지 그리고, 여백은 WebSafeArea 가 MediaQuery.padding 으로 넘겨 버튼만 안쪽에 둔다.
import 'dart:io';

import 'package:alokdalok/app.dart';
import 'package:alokdalok/widgets/common.dart';
import 'package:alokdalok/widgets/web_safe_area.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'l10n_screens.dart' show l10nState;

/// CSS 규칙 하나의 본문 (선택자 { ... })
String _rule(String css, String selector) {
  final i = css.indexOf('$selector {');
  expect(i, isNot(-1), reason: '$selector 규칙이 없다');
  return css.substring(i, css.indexOf('}', i));
}

void main() {
  group('web/index.html', () {
    final html = File('web/index.html').readAsStringSync();

    test('화면 끝까지 그린다 (viewport-fit=cover, 앱 상자는 네 변 0)', () {
      expect(html, contains('viewport-fit=cover'));
      final host = _rule(html, '#app-host');
      for (final side in ['top', 'right', 'bottom', 'left']) {
        expect(host, contains('$side: 0;'), reason: '#app-host $side');
      }
      expect(host, isNot(contains('--sa-')), reason: '앱 상자를 안전 영역만큼 줄이지 않는다');
      expect(html, contains('<div id="app-host"></div>'));
    });

    test('안전 영역 재는 상자: env() 값, 보이지 않고 누르기를 막지 않는다', () {
      for (final side in ['top', 'right', 'bottom', 'left']) {
        expect(html, contains('--sa-$side: env(safe-area-inset-$side, 0px);'));
      }
      final probe = _rule(html, '#safe-area-probe');
      expect(probe, contains('border-style: solid;'));
      expect(
        probe,
        contains(
          'border-width: var(--sa-top) var(--sa-right) var(--sa-bottom) var(--sa-left);',
        ),
      );
      expect(probe, contains('visibility: hidden;'));
      expect(probe, contains('pointer-events: none;'));
      expect(html, contains('<div id="safe-area-probe"></div>'));
      // ?safeArea=위,오른쪽,아래,왼쪽 시험 모드는 그대로
      expect(
        html,
        contains('safeArea=([0-9.]+),([0-9.]+),([0-9.]+),([0-9.]+)'),
      );
      expect(html, contains("r.style.setProperty('--sa-' + side"));
    });

    test('Flutter 는 hostElement 로 띄운다 (viewport 메타를 바꿔 쓰지 않게)', () {
      final boot = File('web/flutter_bootstrap.js').readAsStringSync();
      expect(
        boot,
        contains("hostElement: document.getElementById('app-host')"),
      );
    });
  });

  test('WebSafeArea.apply: 원래 여백과 웹 여백 중 큰 쪽', () {
    const mq = MediaQueryData(
      size: Size(874, 339),
      padding: EdgeInsets.only(left: 10, bottom: 30),
    );
    final out = WebSafeArea.apply(mq, const EdgeInsets.fromLTRB(62, 0, 62, 20));
    expect(out.padding, const EdgeInsets.fromLTRB(62, 0, 62, 30));
    expect(out.viewPadding, const EdgeInsets.fromLTRB(62, 0, 62, 20));
    expect(identical(WebSafeArea.apply(mq, EdgeInsets.zero), mq), isTrue);
  });

  testWidgets('WebSafeArea: 읽은 여백을 넘겨주고, 화면이 바뀌면 다시 읽는다', (t) async {
    var insets = const EdgeInsets.fromLTRB(62, 0, 62, 20);
    VoidCallback? changed;
    var stopped = false;
    late EdgeInsets seen;
    await t.pumpWidget(
      WebSafeArea(
        read: () => insets,
        watch: (onChange) {
          changed = onChange;
          return () => stopped = true;
        },
        child: Builder(
          builder: (context) {
            seen = MediaQuery.paddingOf(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(seen, const EdgeInsets.fromLTRB(62, 0, 62, 20));
    // 돌려서 노치가 오른쪽으로
    insets = const EdgeInsets.fromLTRB(0, 0, 62, 20);
    changed!();
    await t.pump();
    expect(seen, const EdgeInsets.fromLTRB(0, 0, 62, 20));
    await t.pumpWidget(const SizedBox());
    expect(stopped, isTrue);
  });

  // 아이폰 사파리 가로: 주소창 있음(874×339)·탭 막대까지(874×292)·홈 화면 웹앱(874×402).
  // 배경은 화면 끝까지, 누르는 것은 모두 노치(양옆 62)·홈 막대(아래 20) 안쪽에.
  for (final size in const [Size(874, 339), Size(874, 292), Size(874, 402)]) {
    testWidgets('아이폰 사파리 ${size.height.toInt()}: 홈 화면 버튼이 안전 영역 안', (t) async {
      const pad = FakeViewPadding(left: 62, right: 62, bottom: 20);
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      t.view.padding = pad;
      t.view.viewPadding = pad;
      addTearDown(t.view.reset);
      final s = await l10nState('ko');
      await t.pumpWidget(AlokdalokApp(state: s));
      for (var i = 0; i < 15; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(t.takeException(), isNull);
      // 배경(Scaffold)은 화면 전체
      expect(t.getRect(find.byType(Scaffold).first), Offset.zero & size);
      final buttons = find.byType(Pressable);
      expect(buttons, findsWidgets);
      for (final e in buttons.evaluate()) {
        final r = t.getRect(find.byWidget(e.widget));
        final label = (e.widget as Pressable).semanticLabel;
        expect(r.left, greaterThanOrEqualTo(62 - .5), reason: '$label 왼쪽');
        expect(
          r.right,
          lessThanOrEqualTo(size.width - 62 + .5),
          reason: '$label 오른쪽',
        );
        expect(
          r.bottom,
          lessThanOrEqualTo(size.height - 20 + .5),
          reason: '$label 아래',
        );
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 3));
    });
  }
}
