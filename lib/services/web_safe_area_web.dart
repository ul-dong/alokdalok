// 웹: 아이폰 사파리의 노치(다이내믹 아일랜드)·홈 막대 여백을 CSS env(safe-area-inset-*)에서 읽는다.
// Flutter 웹은 이 값을 MediaQuery.padding 으로 넘겨주지 않아서, web/index.html 의
// #safe-area-probe (테두리 두께 = 안전 영역, ?safeArea= 시험 모드면 그 값)를 읽어 온다.
import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

double _px(String v) => double.tryParse(v.replaceAll('px', '').trim()) ?? 0;

EdgeInsets readWebSafeArea() {
  final probe = web.document.getElementById('safe-area-probe');
  if (probe == null) return EdgeInsets.zero;
  final s = web.window.getComputedStyle(probe);
  return EdgeInsets.fromLTRB(
    _px(s.borderLeftWidth),
    _px(s.borderTopWidth),
    _px(s.borderRightWidth),
    _px(s.borderBottomWidth),
  );
}

VoidCallback watchWebSafeArea(VoidCallback onChange) {
  final timers = <Timer>[];
  void changed(web.Event _) {
    // 사파리는 돌린 직후 env() 값이 늦게 바뀔 때가 있어서 조금 뒤에 한 번 더 읽는다
    onChange();
    for (final ms in const [120, 400]) {
      timers.add(Timer(Duration(milliseconds: ms), onChange));
    }
    timers.removeWhere((t) => !t.isActive);
  }

  final listener = changed.toJS;
  web.window.addEventListener('resize', listener);
  web.window.addEventListener('orientationchange', listener);
  web.window.visualViewport?.addEventListener('resize', listener);
  return () {
    web.window.removeEventListener('resize', listener);
    web.window.removeEventListener('orientationchange', listener);
    web.window.visualViewport?.removeEventListener('resize', listener);
    for (final t in timers) {
      t.cancel();
    }
  };
}
