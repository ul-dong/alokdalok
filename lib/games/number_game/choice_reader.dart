import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../widgets/common.dart';

/// 숫자를 못 읽는 아이를 위해 보기를 왼쪽부터 하나씩 읽어 준다 ("하나", "둘", "다섯").
///
/// 문제를 말한 뒤 [idle] 동안 아이가 아무것도 누르지 않으면 문제마다 한 번만 읽고,
/// "다시 듣기"를 누르면 문제에 이어 바로 읽는다. 읽는 보기를 [reading]에 알려 잠깐 키운다.
/// 정답을 따로 다루지 않는다 (모두 같은 박자·같은 강조).
///
/// 화면을 누르거나, 멈춤·결과·눈 지킴이·쉬기 덮개가 가리면([TickerMode] 꺼짐) 바로 그만둔다.
class ChoiceReader extends StatefulWidget {
  const ChoiceReader({
    super.key,
    required this.question,
    required this.values,
    required this.say,
    required this.reading,
    required this.child,
  });

  /// 지금 문제 (바뀌면 다시 한 번 읽을 수 있다)
  final Object question;

  /// 읽을 보기 (왼쪽부터)
  final List<int> Function() values;
  final String Function(int value) say;

  /// 지금 읽는 보기 (없으면 null)
  final ValueNotifier<int?> reading;
  final Widget child;

  static const idle = Duration(seconds: 4);

  /// 한 보기를 강조하는 가장 짧은 시간
  static const beat = Duration(milliseconds: 800);

  @override
  State<ChoiceReader> createState() => ChoiceReaderState();
}

class ChoiceReaderState extends State<ChoiceReader> {
  bool _visible = true;
  bool _read = false;
  bool _waiting = false;
  bool _now = false;
  int _token = 0;
  Timer? _timer;

  /// 화면을 누른 횟수 (문제를 말하는 사이에 눌렀는지 알아보는 데 쓴다)
  int touches = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final on = TickerMode.valuesOf(context).enabled;
    if (on == _visible) return;
    _visible = on;
    if (on) {
      _schedule();
    } else {
      final waiting = _waiting;
      stop();
      _waiting = waiting; // 아직 읽기 전이면 덮개가 걷힌 뒤 다시 기다린다
      _now = false;
    }
  }

  @override
  void didUpdateWidget(ChoiceReader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.question, widget.question)) {
      stop();
      _read = false;
    }
  }

  @override
  void dispose() {
    _token++;
    _timer?.cancel();
    super.dispose();
  }

  /// 문제를 다 말했다: 잠시 기다렸다가 읽는다. [now]면(다시 듣기) 바로 읽는다.
  void arm({bool now = false}) {
    if (_read && !now) return;
    stop();
    _now = now;
    _waiting = true;
    _schedule();
  }

  /// 읽기와 기다리기를 그만둔다. 읽는 중이었으면 true.
  bool stop() {
    _token++;
    _timer?.cancel();
    _waiting = false;
    final was = widget.reading.value != null;
    widget.reading.value = null;
    return was;
  }

  void _schedule() {
    if (!_waiting || !_visible) return;
    _timer?.cancel();
    _timer = Timer(
      _now ? const Duration(milliseconds: 250) : ChoiceReader.idle,
      () {
        _waiting = false;
        if (!AppScope.read(context).audio.voiceOn) return;
        _read = true;
        _step(widget.values(), 0, ++_token);
      },
    );
  }

  void _step(List<int> values, int i, int token) {
    if (i >= values.length) {
      widget.reading.value = null;
      return;
    }
    widget.reading.value = values[i];
    final spoken = AppScope.read(context).audio.say(widget.say(values[i]));
    _timer = Timer(ChoiceReader.beat, () async {
      await spoken.timeout(const Duration(seconds: 3), onTimeout: () {});
      if (mounted && token == _token) _step(values, i + 1, token);
    });
  }

  void _touched() {
    touches++;
    final waiting = _waiting;
    if (stop()) AppScope.read(context).audio.stopVoice();
    if (waiting) {
      _waiting = true;
      _now = false;
      _schedule();
    }
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (_) => _touched(),
    child: widget.child,
  );
}
