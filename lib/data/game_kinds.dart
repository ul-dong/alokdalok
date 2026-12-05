import 'package:flutter/material.dart';

import '../core/palette.dart';
import '../l10n/phrases.dart';
import '../services/game_state.dart';

/// 놀이터에서 쓰는 놀이 정보: 부르는 말, 이름표 색.
/// (놀이 이름 `title`·단계 수 `stageCount`는 `services/game_state.dart`의 `GameKindInfo`)
///
/// 놀이터에서 누르는 그림은 그 놀이의 내용물(1·2·3 계단 미끄럼틀=숫자, 풍선 다발=색깔,
/// 도형 블록=모양, 큰 공·작은 공=크기, 양말 한 켤레=짝 맞추기)이고,
/// `screens/playground_art.dart`의 `PlayItemPainter`가 그린다. 아이에게는 그림 이름 대신
/// 이름표에 적힌 놀이 이름만 들려준다 (보이는 글자와 들리는 말이 같게).
extension GameKindPlayground on GameKind {
  /// 기구나 이름표를 눌렀을 때 하는 말: 놀이 이름 ("숫자 놀이!", "짝 맞추기!")
  String get invite => Phrases.current.gameInvite(this);

  /// 길게 눌렀을 때 들려주는 놀이 이름 ("숫자 놀이야!", "짝 맞추기야!").
  String get nameLine => Phrases.current.gameNameLine(this);

  /// 놀이 색 (이름표, 홈의 또 하기 칸)
  Color get color => switch (this) {
    GameKind.number => Palette.playNumber,
    GameKind.color => Palette.playColor,
    GameKind.shape => Palette.playShape,
    GameKind.size => Palette.playSize,
    GameKind.match => Palette.playMatch,
    GameKind.hangul => Palette.playHangul,
    GameKind.sum => Palette.playSum,
    GameKind.clock => Palette.playClock,
    GameKind.money => Palette.playMoney,
  };

  /// 놀이 색 그림 뒤에 까는 같은 계열의 아주 연한 색
  Color get tint => Color.lerp(color, Colors.white, .74)!;
}
