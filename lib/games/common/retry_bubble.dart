import 'dart:async';

import 'package:flutter/foundation.dart';

/// 틀린 뒤의 말("다시 찾아볼까요?")은 [showFor] 동안만 말풍선에 두고,
/// 그 뒤에는 문제 글로 돌아가게 한다 (부모가 문제를 다시 볼 수 있게).
/// 다시 틀리면 시계를 처음부터 다시 잰다.
class RetryBubble {
  static const showFor = Duration(seconds: 3);

  Timer? _timer;

  /// [clear]는 [showFor] 뒤에 한 번 불린다. 그 말이 아직 떠 있는지는 부르는 쪽이 확인한다.
  void start(VoidCallback clear) {
    _timer?.cancel();
    _timer = Timer(showFor, clear);
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
  }
}
