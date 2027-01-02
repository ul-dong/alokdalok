import 'dart:ui' show Color;

import '../character/zodiac.dart';
import '../data/friend_colors.dart';
import '../data/item_catalog.dart';
import 'save_data.dart';

/// 아이 고르기 화면이 보여 주는 아이 한 명 (기록 전체는 [SaveData])
class ChildProfile {
  ChildProfile(this.id, SaveData d, {required this.timeUp})
    : nickname = d.nickname,
      zodiac = d.zodiac,
      tint = FriendColors.byId(d.friendColorOn[d.zodiac.name])?.color,
      equipped = Map.unmodifiable(d.equipped);

  /// 저장 자리 (1부터 [maxChildren]까지). 첫째 자리는 프로필이 없던 때의 저장 자리와 같다.
  final int id;
  final String nickname;
  final Zodiac zodiac;

  /// 친구에게 칠한 색 (친구 색 바꾸기, null이면 원래 색)
  final Color? tint;
  final Map<ItemSlot, String> equipped;

  /// 오늘 놀이 시간을 다 썼는지
  final bool timeUp;

  /// 한 기기에 둘 수 있는 아이 수
  static const maxChildren = 3;
}

/// 아이가 바뀌어도 그대로인 기기 공통 값.
///
/// [SaveData]는 그대로 한 아이의 저장값이고, 그 안의 [keys]만 기기 공통으로 다룬다.
/// 여기 없는 항목(앞으로 새로 생기는 항목도)은 모두 아이마다 따로다.
abstract final class DeviceSettings {
  static const keys = {
    // 언어와 소리
    'language',
    'voiceOn',
    'voiceStyle',
    'sfxOn',
    'musicOn',
    // 눈 지킴이와 카메라 안내(동의)
    'eyeGuardOn',
    'eyeCalibration',
    'eyeDistanceCm',
    'cameraNoticeSeen',
    'cameraPermission',
    // 하루 놀이 시간 제한 값과 눈 쉬기 간격 (오늘 논 시간은 아이마다)
    'playLimitMin',
    'eyeBreakMin',
    // 부모 확인, 전체 놀이 열기
    'parentGateOn',
    'unlocked',
  };

  /// [d]에서 기기 공통 값만 꺼낸다
  static SaveJson of(SaveData d) => {
    'version': SaveData.currentVersion,
    for (final e in d.toJson().entries)
      if (keys.contains(e.key)) e.key: e.value,
  };

  /// [child]의 기록에 [device]의 기기 공통 값을 씌운다
  static SaveData apply(SaveJson device, SaveData child) => SaveData.fromJson({
    ...child.toJson()..removeWhere((k, _) => keys.contains(k)),
    for (final e in SaveData.migrate(device).entries)
      if (keys.contains(e.key)) e.key: e.value,
  });
}
