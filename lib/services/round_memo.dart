import 'package:flutter/foundation.dart';

/// 한 판의 진행 (몇 문제째인지, 발자국·코인·별, 지금 문제와 그 문제에서 틀린 보기).
///
/// 놀이 화면 밖([RoundMemo])에 두어서, 화면이 다시 만들어져도(세로로 돌렸다 오기, 집에 갔다가
/// "이어 하기") 같은 문제·같은 발자국에서 이어진다. 기기에 저장하지는 않는다 (앱을 끄면 사라진다).
class RoundSnapshot {
  RoundSnapshot({
    required this.done,
    required this.coins,
    required this.stars,
    required this.round,
    this.solved = false,
  });

  /// 푼 문제 수 (= 발자국 수)
  final int done;

  /// 이번 판에서 받은 코인 / 한 번에 맞힌 문제 수 (결과 화면에 쓴다)
  final int coins;
  final int stars;

  /// 지금 문제 (놀이마다 다른 문제 객체: NumberRound, PickRound …). 틀린 보기도 함께 남는다.
  final Object round;

  /// 지금 문제를 이미 맞혀서 다음 문제로 넘어가던 중 (돌아오면 다음 문제부터)
  final bool solved;
}

/// 놀이·단계별 한 판 진행 기억 (메모리에만). 아이를 바꾸거나 기록을 지우면 모두 비운다.
class RoundMemo {
  final _rounds = <String, RoundSnapshot>{};

  static String _key(Object kind, int stage) => '$kind/$stage';

  /// 진행을 남긴다 (판을 시작할 때, 문제를 맞힐 때, 새 문제로 넘어갈 때)
  void save(Object kind, int stage, RoundSnapshot snapshot) =>
      _rounds[_key(kind, stage)] = snapshot;

  /// 이어 할 진행 (없으면 null)
  RoundSnapshot? peek(Object kind, int stage) => _rounds[_key(kind, stage)];

  /// 판을 끝냈다: 다음에는 처음부터
  void finish(Object kind, int stage) => _rounds.remove(_key(kind, stage));

  void clear() => _rounds.clear();

  @visibleForTesting
  int get length => _rounds.length;
}
