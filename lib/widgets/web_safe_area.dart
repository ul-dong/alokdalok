import 'package:flutter/material.dart';

import '../services/web_safe_area_stub.dart'
    if (dart.library.js_interop) '../services/web_safe_area_web.dart';

/// 웹(아이폰 사파리·홈 화면 웹앱)에서 노치·홈 막대 여백을 [MediaQuery.padding]으로 넘겨준다.
///
/// 앱은 화면 끝까지(viewport-fit=cover) 그리고, 배경 장면은 여백까지 채우며, 버튼·글자는
/// 각 화면의 [SafeArea]가 여백 안쪽에 둔다 (안드로이드 edge-to-edge와 같은 방식).
/// 예전에는 앱 전체를 여백 안쪽 상자에 넣어서, 장면이 아래·양옆에서 반듯하게 잘린 띠가 보였다.
class WebSafeArea extends StatefulWidget {
  const WebSafeArea({super.key, required this.child, this.read, this.watch});

  final Widget child;

  /// 시험용: 여백 읽는 함수·변화를 듣는 함수 (없으면 브라우저에서 읽는다)
  final EdgeInsets Function()? read;
  final VoidCallback Function(VoidCallback onChange)? watch;

  /// [mq]에 웹 여백 [web]을 더한다 (원래 있던 여백보다 큰 쪽).
  static MediaQueryData apply(MediaQueryData mq, EdgeInsets web) {
    if (web == EdgeInsets.zero) return mq;
    EdgeInsets most(EdgeInsets a) => EdgeInsets.fromLTRB(
      a.left > web.left ? a.left : web.left,
      a.top > web.top ? a.top : web.top,
      a.right > web.right ? a.right : web.right,
      a.bottom > web.bottom ? a.bottom : web.bottom,
    );
    return mq.copyWith(
      padding: most(mq.padding),
      viewPadding: most(mq.viewPadding),
    );
  }

  @override
  State<WebSafeArea> createState() => _WebSafeAreaState();
}

class _WebSafeAreaState extends State<WebSafeArea> {
  EdgeInsets _insets = EdgeInsets.zero;
  VoidCallback? _stop;

  EdgeInsets _read() => (widget.read ?? readWebSafeArea)();

  void _update() {
    final now = _read();
    if (mounted && now != _insets) setState(() => _insets = now);
  }

  @override
  void initState() {
    super.initState();
    _insets = _read();
    _stop = (widget.watch ?? watchWebSafeArea)(_update);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 창 크기가 바뀌어 다시 그릴 때도 한 번 더 읽는다
    _insets = _read();
  }

  @override
  void dispose() {
    _stop?.call();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return MediaQuery(
      data: WebSafeArea.apply(mq, _insets),
      child: widget.child,
    );
  }
}
