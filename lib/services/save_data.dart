import 'dart:convert';
import 'dart:math';
import 'dart:ui' show Offset;

import '../character/nickname.dart';
import '../character/zodiac.dart';
import '../core/economy.dart';
import '../data/friend_colors.dart';
import '../data/friend_decor.dart';
import '../data/item_catalog.dart';
import '../data/stages.dart';
import '../data/vehicles.dart';
import '../vehicle/vehicle_art.dart';
import 'play_clock.dart';

/// 저장값 JSON (마이그레이션 단계가 주고받는 형식)
typedef SaveJson = Map<String, Object?>;

/// 저장값 한 단계 변환
typedef SaveStep = SaveJson Function(SaveJson json);

/// 놀이 하나의 진행: 열린 단계와 깬 단계
class PlayProgress {
  int unlocked = 1;
  final Set<int> cleared = {};

  /// 아직 논 적이 없는지 (저장하지 않아도 된다)
  bool get fresh => unlocked == 1 && cleared.isEmpty;
}

/// 기기에 저장하는 모든 진행 데이터. 저장 형식이 바뀌면 [currentVersion]을 올리고
/// [SaveData.migrate]에 변환 단계를 추가한다 (연령 모드, 프로필 기능 대비).
class SaveData {
  SaveData({
    required this.nickname,
    required this.nicknameChosen,
    this.setupDone = false,
    required this.zodiac,
    required this.coins,
    required this.owned,
    required this.equipped,
    required this.numberStageUnlocked,
    required this.colorStageUnlocked,
    required this.numberStageCleared,
    required this.colorStageCleared,
    required this.sessionsPlayed,
    required this.stars,
    required this.voiceOn,
    required this.sfxOn,
    this.musicOn = true,
    this.eyeGuardOn = true,
    this.eyeCalibration,
    this.eyeDistanceCm = SafetyRules.defaultEyeDistance,
    this.playLimitMin = SafetyRules.defaultLimit,
    this.eyeBreakMin = SafetyRules.defaultBreak,
    this.parentGateOn = true,
    this.playDay,
    this.playSeconds = 0,
    this.playBonusMin = 0,
    required this.ride,
    required this.stickers,
    required this.paints,
    required this.voiceStyle,
    this.shapeStageUnlocked = 1,
    this.sizeStageUnlocked = 1,
    this.matchStageUnlocked = 1,
    Set<int>? shapeStageCleared,
    Set<int>? sizeStageCleared,
    Set<int>? matchStageCleared,
    this.lastGame,
    this.lastStage = 1,
    this.language = 'auto',
    this.cameraNoticeSeen = false,
    this.cameraPermission = 'unknown',
    this.unlocked = false,
    this.keepStages,
    Map<String, PlayProgress>? plays,
    Set<String>? decor,
    Set<String>? decorOn,
    Set<String>? friendColors,
    Map<String, String>? friendColorOn,
  }) : plays = plays ?? {},
       decor = decor ?? {},
       decorOn = decorOn ?? {},
       friendColors = friendColors ?? {},
       friendColorOn = friendColorOn ?? {},
       shapeStageCleared = shapeStageCleared ?? {},
       sizeStageCleared = sizeStageCleared ?? {},
       matchStageCleared = matchStageCleared ?? {};

  static const int currentVersion = 17;

  String nickname;

  /// 첫 실행 닉네임 화면을 지나갔는지 (건너뛰기 포함)
  bool nicknameChosen;

  /// 이 아이의 처음 만들기(친구 고르기 → 이름 짓기 → "좋아요")를 끝냈는지 (v15부터).
  /// 이름을 비워 두고 자동 이름을 받은 아이도 끝낸 아이다. 기록 모두 지우기로 처음 화면을
  /// 다시 보더라도 아이 자체는 이미 있는 아이이므로 true 그대로 둔다 ([nicknameChosen]과 다름).
  /// 앱을 열 때 이 값이 false인 아이는, 다 만든 다른 아이가 있으면 지운다 (`StorageService.load`).
  bool setupDone;

  /// 고른 12지신 캐릭터 (v2부터)
  Zodiac zodiac;
  int coins;
  Set<String> owned;
  Map<ItemSlot, String> equipped;
  int numberStageUnlocked;
  int colorStageUnlocked;
  Set<int> numberStageCleared;
  Set<int> colorStageCleared;

  /// 모양·크기·짝 맞추기 놀이 진행 (없던 예전 저장값은 1단계부터, 버전 변경 없음)
  int shapeStageUnlocked;
  int sizeStageUnlocked;
  int matchStageUnlocked;
  Set<int> shapeStageCleared;
  Set<int> sizeStageCleared;
  Set<int> matchStageCleared;

  /// 그 뒤에 더한 놀이(한글·셈·시계·동전)의 진행 (v11부터): 놀이 이름 → 진행.
  /// 아직 놀지 않은 놀이는 없고, 1단계부터로 본다. 놀이를 더할 때는 [gameStageCounts]만 늘린다.
  final Map<String, PlayProgress> plays;

  PlayProgress play(String game) => plays.putIfAbsent(game, PlayProgress.new);
  int sessionsPlayed;

  /// 마지막으로 시작한 놀이 (`GameKind.name`, 예: 'number'). 홈의 "또 하기" 자리. v7부터.
  /// 아직 놀이를 시작한 적이 없으면 null.
  String? lastGame;

  /// 마지막으로 시작한 단계 (v7부터, [lastGame]이 없으면 1)
  int lastStage;

  /// 놀이 종류 이름 → 단계 수 (저장값 확인용. `GameKind`는 services/game_state.dart)
  static Map<String, int> get gameStageCounts => {
    'number': Stages.number.length,
    'color': Stages.color.length,
    'shape': Stages.shape.length,
    'size': Stages.size.length,
    'match': Stages.match.length,
    'hangul': Stages.hangul.length,
    'sum': Stages.sum.length,
    'clock': Stages.clock.length,
    'money': Stages.money.length,
  };
  int stars;
  bool voiceOn;
  bool sfxOn;

  /// 배경 음악 (없던 예전 저장값은 켜짐)
  bool musicOn;

  /// 눈 보호 (앞카메라로 거리·자세 확인). 기본 켜짐 (v6부터), 부모님이 설정에서 끈다.
  bool eyeGuardOn;

  /// 30cm에서 잰 얼굴 크기 (부모님이 맞춘 기준, 없으면 기본 계산)
  double? eyeCalibration;

  /// 눈 보호 거리 (cm): 이보다 가까우면 경고 (v6부터, 부모님이 조절)
  int eyeDistanceCm;

  /// 하루 놀이 시간 (분, 0이면 제한 없음. v6부터)
  int playLimitMin;

  /// 눈 쉬기 간격 (분, v6부터)
  int eyeBreakMin;

  /// 설정 들어가기·놀이 시간 늘리기 전에 부모 확인 (v6부터, 기본 켜짐)
  bool parentGateOn;

  /// 오늘 놀이 기록: 날짜(yyyy-mm-dd), 논 시간(초), 부모님이 더 준 시간(분). v6부터.
  /// 기기마다 따로 세므로 백업에는 넣지 않는다.
  String? playDay;
  int playSeconds;
  int playBonusMin;

  /// 타고 다니는 탈것 id (없으면 걸어 다님, v3부터)
  String? ride;

  /// 탈것별로 붙인 스티커 (v3부터)
  Map<String, List<PlacedSticker>> stickers;

  /// 탈것별로 칠한 색 id (v4부터). 없으면 그 탈것의 기본 색.
  Map<String, String> paints;

  /// 목소리 종류: 'pack'(녹음 목소리, 기본값) 또는 'teacher'(기기 음성)
  String voiceStyle;

  static const voiceStyles = ['pack', 'teacher'];

  /// 앱 언어 (v8부터): 'auto'(기기·브라우저 언어를 따름), 'ko', 'en'.
  /// 새로 설치하면 'auto', 예전 저장값은 'ko'(쓰던 그대로 한국어).
  String language;

  static const languages = ['auto', 'ko', 'en'];

  /// 첫 실행 부모님 카메라 안내를 봤는지 (v9부터). 보기 전에는 눈 지킴이가 카메라를 열지 않는다.
  /// 새로 설치하면 false, 예전 저장값(v8 이하)은 true: 그때는 첫 화면에서 바로 권한 창이 떴으므로
  /// 이미 권한 창을 봤다고 보고 안내를 다시 띄우지 않는다.
  /// 기기마다 다른 값(카메라 권한)이라 백업에는 넣지 않는다.
  bool cameraNoticeSeen;

  /// 안내에서 고른 카메라 권한 결과 (v9부터): [cameraPermissions] 중 하나.
  /// 'unknown' = 안내로 묻지 않음(새 설치 전, 예전 저장값), 'granted' = 허용,
  /// 'denied' = 허용하지 않음(앞카메라 없음 포함), 'later' = [나중에].
  String cameraPermission;

  static const cameraPermissions = ['unknown', 'granted', 'denied', 'later'];

  /// 1회 전체 해금을 샀는지 (v10부터, 스토어 확인 결과를 기기에 저장한 캐시).
  /// 결제 기능이 꺼져 있으면 읽지 않는다(전부 열림). 스토어에서 복원하는 값이라 백업에는 넣지 않는다.
  bool unlocked;

  /// 결제가 처음 켜졌을 때 이미 열려 있던 단계 (v10부터): 놀이 이름 → 단계.
  /// 이 단계까지는 해금하지 않아도 계속 놀 수 있다(기존 사용자 보호). 결제가 켜진 첫 실행에서
  /// 한 번 정한다. 아직 정하지 않았으면 null. 기기를 옮겨도 지키도록 백업에 넣는다.
  Map<String, int>? keepStages;

  /// 가진 친구 전용 꾸미기 (v14부터, `FriendDecors` id: '<친구>_outfit', '<친구>_side').
  /// 놀이 코인으로만 산다. 친구를 바꿔도 그대로 가지고 있다.
  final Set<String> decor;

  /// 입은(놓은) 친구 전용 꾸미기 (v14부터). 항상 [decor] 안에 있다. 친구마다 따로 기억한다.
  final Set<String> decorOn;

  /// 산 친구 색 (v17부터, 2027-01-02): [FriendColors.key] 'pink@tiger'. 놀이 코인으로만 산다.
  /// 친구마다 색깔마다 따로 사고, 원래 색은 공짜라 저장하지 않는다.
  final Set<String> friendColors;

  /// 친구마다 칠한 색 (v17부터): 친구 이름 → 색 id. 없으면 원래 색. 항상 산 색만 들어 있다.
  final Map<String, String> friendColorOn;

  /// 이 친구에게 이 색을 칠할 수 있는지 (산 색만)
  bool ownsFriendColor(Zodiac z, String colorId) =>
      FriendColors.offered(z, colorId) &&
      friendColors.contains(FriendColors.key(z, colorId));

  /// 가진 꾸미기 아이템 / 탈것 (둘 다 [owned]에 함께 저장)
  bool ownsVehicle(String id) => owned.contains(id) && Vehicles.exists(id);

  /// 이 탈것에 이 색을 칠할 수 있는지 (기본 색은 공짜, 나머지는 그 탈것용으로 산 색).
  /// 예전 버전에서 산 색(모든 탈것 공용)은 그대로 쓸 수 있게 둔다.
  bool canPaint(String vehicleId, String paintId) {
    final v = Vehicles.byId(vehicleId);
    if (v == null || !Vehicles.paintExists(paintId)) return false;
    return v.defaultPaint == paintId ||
        owned.contains(Vehicles.paintKey(vehicleId, paintId)) ||
        owned.contains(paintId);
  }

  factory SaveData.initial() => SaveData(
    nickname: Nickname.fallback,
    nicknameChosen: false,
    zodiac: Zodiac.tiger,
    coins: Economy.startingCoins,
    owned: {},
    equipped: {},
    numberStageUnlocked: 1,
    colorStageUnlocked: 1,
    numberStageCleared: {},
    colorStageCleared: {},
    sessionsPlayed: 0,
    stars: 0,
    voiceOn: true,
    sfxOn: true,
    ride: null,
    stickers: {},
    paints: {},
    voiceStyle: 'pack',
  );

  Map<String, Object?> toJson() => {
    'version': currentVersion,
    'nickname': nickname,
    'nicknameChosen': nicknameChosen,
    'setupDone': setupDone,
    'zodiac': zodiac.name,
    'coins': coins,
    'owned': owned.toList()..sort(),
    'equipped': {for (final e in equipped.entries) e.key.name: e.value},
    'numberStageUnlocked': numberStageUnlocked,
    'colorStageUnlocked': colorStageUnlocked,
    'numberStageCleared': numberStageCleared.toList()..sort(),
    'colorStageCleared': colorStageCleared.toList()..sort(),
    'shapeStageUnlocked': shapeStageUnlocked,
    'sizeStageUnlocked': sizeStageUnlocked,
    'matchStageUnlocked': matchStageUnlocked,
    'shapeStageCleared': shapeStageCleared.toList()..sort(),
    'sizeStageCleared': sizeStageCleared.toList()..sort(),
    'matchStageCleared': matchStageCleared.toList()..sort(),
    'plays': {
      for (final e in plays.entries)
        if (!e.value.fresh)
          e.key: {
            'unlocked': e.value.unlocked,
            'cleared': e.value.cleared.toList()..sort(),
          },
    },
    'sessionsPlayed': sessionsPlayed,
    if (lastGame != null) 'lastGame': lastGame,
    if (lastGame != null) 'lastStage': lastStage,
    'stars': stars,
    'voiceOn': voiceOn,
    'sfxOn': sfxOn,
    'musicOn': musicOn,
    'eyeGuardOn': eyeGuardOn,
    if (eyeCalibration != null) 'eyeCalibration': eyeCalibration,
    'eyeDistanceCm': eyeDistanceCm,
    'playLimitMin': playLimitMin,
    'eyeBreakMin': eyeBreakMin,
    'parentGateOn': parentGateOn,
    if (playDay != null) 'playDay': playDay,
    'playSeconds': playSeconds,
    'playBonusMin': playBonusMin,
    'ride': ride,
    'stickers': {
      for (final e in stickers.entries)
        e.key: [for (final st in e.value) st.toJson()],
    },
    'paints': paints,
    'voiceStyle': voiceStyle,
    'language': language,
    'cameraNoticeSeen': cameraNoticeSeen,
    'cameraPermission': cameraPermission,
    'unlocked': unlocked,
    if (keepStages != null) 'keepStages': keepStages,
    'decor': decor.toList()..sort(),
    'decorOn': decorOn.toList()..sort(),
    'friendColors': friendColors.toList()..sort(),
    'friendColorOn': friendColorOn,
  };

  String encode() => jsonEncode(toJson());

  /// 저장 문자열을 읽는다. 비어 있거나 깨져 있으면 기본값을 돌려준다.
  /// 일부 항목만 손상된 경우 그 항목만 기본값으로 바꾸고 나머지는 살린다.
  static SaveData decode(String? raw) {
    if (raw == null || raw.isEmpty) return SaveData.initial();
    Object? parsed;
    try {
      parsed = jsonDecode(raw);
    } catch (_) {
      return SaveData.initial();
    }
    if (parsed is! Map) return SaveData.initial();
    return fromJson(migrate(Map<String, Object?>.from(parsed)));
  }

  /// 예전 버전 저장값을 최신 형식으로 바꾼다.
  ///
  /// 1) [steps]: 저장 버전마다 한 번씩 도는 변환. `steps[n]`은 버전 n 저장값을 n+1로 바꾼다.
  ///    저장 형식이 바뀌면 [currentVersion]을 올리고 여기에 한 단계를 더한다.
  /// 2) [repairs]: 버전과 상관없이 읽을 때마다 도는 정리 단계. 여러 번 돌아도 결과가
  ///    같아야 한다(멱등). 예: 없어진 탈것의 스티커·색을 새 탈것으로 옮기기.
  ///    새 정리 단계는 [repairs] 목록 끝에 함수 하나를 더하면 된다.
  static SaveJson migrate(SaveJson json) {
    var version = _int(json['version'], 0, 0, 1 << 30);
    while (version < currentVersion) {
      json = steps[version](json);
      version++;
      json = {...json, 'version': version};
    }
    for (final repair in repairs) {
      json = repair({...json});
    }
    return json;
  }

  /// 버전 올림 단계. 인덱스 n = 버전 n → n+1. 길이는 항상 [currentVersion].
  static const List<SaveStep> steps = [
    _v0to1,
    _v1to2,
    _v2to3,
    _v3to4,
    _v4to5,
    _v5to6,
    _v6to7,
    _v7to8,
    _v8to9,
    _v9to10,
    _v10to11,
    _v11to12,
    _v12to13,
    _v13to14,
    _v14to15,
    _v15to16,
    _v16to17,
  ];

  /// 매번 도는 정리 단계 (버전과 무관, 멱등)
  static const List<SaveStep> repairs = [_moveRetiredVehicles];

  // 버전 0: 버전 번호가 없던 초기 개발 형식. 필드 구조는 1과 같다.
  static SaveJson _v0to1(SaveJson json) => {...json};

  // 버전 1: 고양이 캐릭터 시절. 12지신이 생기면서 가장 닮은 호랑이로 옮기고,
  // 동물을 직접 고를 수 있도록 첫 화면(닉네임·동물 고르기)을 한 번 더 보여 준다.
  static SaveJson _v1to2(SaveJson json) => {
    ...json,
    'zodiac': Zodiac.tiger.name,
    'nicknameChosen': false,
  };

  // 버전 2: 옷이 6가지 테마(로봇·공주·소방관·경찰·군인·원시인)로 바뀌면서 없어진 아이템은
  // 산 값만큼 코인으로 돌려준다. 계속 있는 아이템(로봇 슈트, 왕관 등)은 그대로 가진다.
  static SaveJson _v2to3(SaveJson json) {
    final owned = json['owned'];
    var refund = 0;
    if (owned is List) {
      for (final id in owned.whereType<String>()) {
        refund += ItemCatalog.retired[id] ?? 0;
      }
    }
    final coins = json['coins'];
    final out = {...json};
    if (refund > 0 && coins is int) out['coins'] = coins + refund;
    return out;
  }

  // 버전 3: 색깔별 탈것(빨간 자동차, 파란 자동차…)이 "종류별 한 대 + 색칠"로 바뀌었다.
  // 예전 탈것은 같은 종류의 새 탈것과 그 색으로 바꾸고, 같은 종류를 두 대 샀다면
  // 두 번째 탈것 값에서 색칠 값을 뺀 만큼 코인으로 돌려준다. 스티커는 합친다(최대 12장).
  // 높게 올린 '아이 목소리'가 무섭게 들려서 톤을 바꿨다. 모두 기본 목소리로 돌린다.
  static SaveJson _v3to4(SaveJson json) => {
    ..._migrateVehicles(json),
    'voiceStyle': 'teacher',
  };

  // 버전 4: 무료 음성 모델로 녹음한 목소리가 생겼다. 모두 녹음 목소리로 바꾼다.
  static SaveJson _v4to5(SaveJson json) => {...json, 'voiceStyle': 'pack'};

  // 버전 5: 아이 안전 설정이 생겼다. 눈 보호·놀이 시간·부모 확인은 모두 기본 켜짐이라
  // 예전에 기본값(꺼짐)으로 두었던 눈 보호도 켠다. 새 설정은 기본값으로 채운다.
  static SaveJson _v5to6(SaveJson json) => {
    ...json,
    'eyeGuardOn': true,
    'eyeDistanceCm': SafetyRules.defaultEyeDistance,
    'playLimitMin': SafetyRules.defaultLimit,
    'eyeBreakMin': SafetyRules.defaultBreak,
    'parentGateOn': true,
  };

  // 버전 6: 홈에 "또 하기"가 생겨 마지막으로 시작한 놀이·단계를 저장한다.
  // 예전 저장값에는 그 기록이 없으므로 비워 둔다(홈 큰 자리에는 놀이터 가기가 온다).
  static SaveJson _v6to7(SaveJson json) => {...json}
    ..remove('lastGame')
    ..remove('lastStage');

  // 버전 7: 언어 선택(자동/한국어/English)이 생겼다. 이미 쓰던 사람은 기기 언어가 영어여도
  // 갑자기 바뀌지 않게 한국어로 둔다. 새로 설치하면 'auto'(기기 언어를 따름).
  static SaveJson _v7to8(SaveJson json) => {...json, 'language': 'ko'};

  // 버전 8: 첫 실행 부모님 카메라 안내가 생겼다(2026-11-15). 예전 앱은 첫 화면에서 바로 카메라
  // 권한 창을 띄웠으므로 이미 쓰던 사람은 권한 창을 본 것으로 보고 안내를 다시 띄우지 않는다
  // (눈 지킴이 설정과 OS 권한은 그대로). 권한 결과는 안내로 묻지 않았으니 'unknown'.
  static SaveJson _v8to9(SaveJson json) => {
    ...json,
    'cameraNoticeSeen': true,
    'cameraPermission': 'unknown',
  };

  // 버전 9: 1회 전체 해금 결제(기능 플래그, 기본 꺼짐)가 생겼다(2026-11-15). 예전 저장값에는 산 기록이
  // 없으므로 꺼짐. 기존 사용자 보호 단계(keepStages)는 결제가 처음 켜지는 실행에서 정하므로
  // 여기서는 비워 둔다(그때까지 더 깬 단계도 지킬 수 있게).
  static SaveJson _v9to10(SaveJson json) =>
      {...json, 'unlocked': false}..remove('keepStages');

  // 버전 10: 한글·셈·시계·동전 놀이가 생겼다(2026-12). 예전 놀이의 진행은 그대로 두고,
  // 새 놀이는 기록 없이 1단계부터.
  static SaveJson _v10to11(SaveJson json) => {...json, 'plays': {}};

  // 버전 11: 친구 그림이 이미지 에셋으로 바뀌고 옷 상점을 닫았다(2026-12-24). 친구는 옷을 입지 않는다.
  // 가진 옷(모자·옷·신발·장식)은 산 값만큼 코인으로 돌려주고, 가진 옷과 입은 옷을 모두 비운다.
  // 탈것·색·스티커는 그대로. (예전에 없어진 옷 id는 v2→3에서 이미 돌려주었으니 값 없이 지운다.)
  // 기기 공통 값(DeviceSettings)처럼 owned·coins가 없는 저장값은 건드리지 않는다.
  static SaveJson _v11to12(SaveJson json) {
    final out = {...json};
    final owned = json['owned'];
    if (owned is List) {
      var refund = 0;
      final keep = <Object?>[];
      for (final id in owned) {
        if (id is String && ItemCatalog.exists(id)) {
          refund += ItemCatalog.byId(id)!.price;
        } else if (!(id is String && ItemCatalog.retired.containsKey(id))) {
          keep.add(id);
        }
      }
      out['owned'] = keep;
      final coins = json['coins'];
      if (refund > 0 && coins is int) out['coins'] = coins + refund;
    }
    if (json.containsKey('equipped')) out['equipped'] = <String, Object?>{};
    return out;
  }

  // 버전 12: 탈것 그림이 이미지 에셋(정면 그림)으로 바뀌었다(2026-12-24). 스티커 자리(0~1 비율)의 기준이
  // 예전 그림 칸(300 x 200)에서 새 탈것 그림 크기로 바뀐다. 예전 차체 상자([_oldStickerBox]) 안의
  // 상대 위치를 새 스티커 자리 상자로 옮기고, 붙일 수 없는 곳이면 가장 가까운 칸으로 옮긴다.
  // 없어진 탈것(자전거·킥보드)의 스티커는 옮겨 갈 탈것(기차·열기구) 기준으로 옮긴다.
  // 탱크 스티커는 탱크 그림(v13~v15, [_tankArt]) 기준으로 옮겨 두고, v16 단계에서 소방차 그림으로 다시 옮긴다.
  static SaveJson _v12to13(SaveJson json) {
    final stickers = json['stickers'];
    if (stickers is! Map) return json;
    final out = <Object?, Object?>{};
    for (final e in stickers.entries) {
      final key = e.key;
      final id = key is String
          ? (Vehicles.retired[key]?.$1 ?? Vehicles.renamed[key]?.$1 ?? key)
          : null;
      final v = id == null ? null : Vehicles.byId(id);
      final list = e.value;
      if (v == null || list is! List) {
        out[key] = list;
        continue;
      }
      out[key] = [
        for (final j in list)
          key == 'tank' ? _oldToTankSticker(j) : movedSticker(v.kind, j),
      ];
    }
    return {...json, 'stickers': out};
  }

  // 버전 13: 친구 전용 꾸미기(꾸민 모습·곁 소품)가 생겼다(2026-12-24). 예전 저장값은 가진 것도 입은 것도 없다.
  // 기기 공통 값(DeviceSettings)처럼 owned가 없는 저장값에는 넣지 않는다.
  static SaveJson _v13to14(SaveJson json) => json.containsKey('owned')
      ? {...json, 'decor': <Object?>[], 'decorOn': <Object?>[]}
      : json;

  // 버전 14: 아이 만들기를 끝냈는지(setupDone)를 따로 저장한다(2026-12-25). 예전에는 "아이 추가"를 누르는 순간
  // 빈 아이가 저장돼서, 친구 고르기에서 그만두면 덜 만든 아이가 남았다. 이름 짓기를 지났거나(nicknameChosen)
  // 기본 이름이 아닌 이름이 있으면(이름과 친구가 있는 아이) 다 만든 아이로 본다. 덜 만든 아이는 기본 이름
  // ('꼬마친구')에 nicknameChosen=false다. 기기 공통 값(DeviceSettings)처럼 owned가 없는 저장값에는 넣지 않는다.
  static SaveJson _v14to15(SaveJson json) {
    if (!json.containsKey('owned')) return json;
    final name = json['nickname'];
    final done =
        json['nicknameChosen'] == true ||
        (name is String &&
            name.isNotEmpty &&
            name != Nickname.fallback &&
            json['zodiac'] is String);
    return {...json, 'setupDone': done};
  }

  // 버전 15: 탱크를 소방차로 바꿨다(2026-12-27, [Vehicles.renamed]). 탱크를 산 아이는 소방차를 가진다:
  // 타는 탈것, 탱크용으로 산 색('paint_x@tank' → 'paint_x@firetruck'), 칠한 색, 붙인 스티커를 그대로 옮기고,
  // 탱크의 처음 색(초록, 공짜)은 소방차의 처음 색(빨강)과 달라서 소방차용 초록을 선물한다.
  // 기기 공통 값(DeviceSettings)처럼 탈것 항목이 없는 저장값은 그대로다.
  // 탱크 스티커(탱크 그림 기준 비율)는 탱크 그림의 스티커 자리 안 상대 위치를 소방차 그림의 스티커 자리로 옮긴다
  // (2026-12-27 네모난 소방차 그림). 붙일 수 없는 곳이면 가장 가까운 칸으로.
  static SaveJson _v15to16(SaveJson json) {
    final stickers = json['stickers'];
    if (stickers is Map && stickers['tank'] is List) {
      json = {
        ...json,
        'stickers': {
          ...stickers,
          'tank': [
            for (final j in stickers['tank'] as List) tankToFiretruckSticker(j),
          ],
        },
      };
    }
    return _moveVehicles(json, Vehicles.renamed);
  }

  // 버전 16: 친구 색 바꾸기가 생겼다(2027-01-02). 예전 저장값은 산 색도 칠한 색도 없다(모두 원래 색).
  // 기기 공통 값(DeviceSettings)처럼 owned가 없는 저장값에는 넣지 않는다.
  static SaveJson _v16to17(SaveJson json) => json.containsKey('owned')
      ? {
          ...json,
          'friendColors': <Object?>[],
          'friendColorOn': <String, Object?>{},
        }
      : json;

  /// 탱크 그림(폭, 높이)과 그 그림에서 스티커 가운데를 놓을 수 있던 상자 (왼, 위, 오른, 아래).
  /// 탱크가 소방차로 바뀌기 전(저장 v13~v15) 탱크 스티커 비율의 기준
  static const (double, double, (double, double, double, double)) _tankArt = (
    463,
    434,
    (27, 115, 437, 325),
  );

  /// 스티커 한 장(JSON)의 [box] 안 상대 위치 (0~1), 그림 크기 [w] x [h] 기준. 모양이 이상하면 null
  static (double, double)? _uvIn(
    Object? j,
    (double, double, double, double) box,
    double w,
    double h,
  ) {
    if (j is! Map) return null;
    final x = j['x'], y = j['y'];
    if (x is! num || y is! num) return null;
    final (l, t, r, b) = box;
    return (
      ((x * w - l) / (r - l)).clamp(0.0, 1.0),
      ((y * h - t) / (b - t)).clamp(0.0, 1.0),
    );
  }

  /// 스티커 한 장을 [kind] 그림의 스티커 자리 상자 안 상대 위치 [uv]로 (붙일 수 있는 가장 가까운 곳)
  static Map<Object?, Object?> _intoArea(
    VehicleKind kind,
    Map<Object?, Object?> j,
    (double, double) uv,
  ) {
    final (u, w) = uv;
    final spec = VehicleArt.spec(kind);
    final area = spec.stickerAreaRect;
    final p = spec.snap(
      Offset(area.left + u * area.width, area.top + w * area.height),
    );
    final q = spec.toRatio(p);
    return {...j, 'x': q.dx.clamp(0.0, 1.0), 'y': q.dy.clamp(0.0, 1.0)};
  }

  /// 예전 그림(300 x 200 칸)의 탱크 스티커 → 탱크 그림 기준 비율 (v12 → 13)
  static Object? _oldToTankSticker(Object? j) {
    final uv = _uvIn(j, _oldStickerBox[VehicleKind.firetruck]!, 300, 200);
    if (uv == null) return j;
    final (tw, th, (l, t, r, b)) = _tankArt;
    final (u, w) = uv;
    return {
      ...j as Map,
      'x': (l + u * (r - l)) / tw,
      'y': (t + w * (b - t)) / th,
    };
  }

  /// 탱크 그림 기준 스티커 → 소방차 그림의 스티커 자리 (v15 → 16)
  static Object? tankToFiretruckSticker(Object? j) {
    final (tw, th, box) = _tankArt;
    final uv = _uvIn(j, box, tw, th);
    return uv == null ? j : _intoArea(VehicleKind.firetruck, j as Map, uv);
  }

  /// 예전 그림(300 x 200 칸)에서 스티커를 붙일 수 있던 차체 상자 (왼, 위, 오른, 아래)
  static const Map<VehicleKind, (double, double, double, double)>
  _oldStickerBox = {
    VehicleKind.car: (28, 98, 278, 162),
    VehicleKind.rocket: (44, 74, 290, 162),
    VehicleKind.firetruck: (34, 76, 272, 144),
    VehicleKind.motorcycle: (92, 96, 224, 150),
    VehicleKind.train: (30, 92, 264, 150),
    VehicleKind.balloon: (66, 0, 234, 88),
    VehicleKind.airplane: (28, 40, 276, 150),
  };

  /// 예전 스티커 한 장(JSON)을 새 그림 기준 자리로. 모양이 이상한 값은 그대로 둔다 (읽을 때 버려진다).
  static Object? movedSticker(VehicleKind kind, Object? j) {
    final uv = _uvIn(j, _oldStickerBox[kind]!, 300, 200);
    return uv == null ? j : _intoArea(kind, j as Map, uv);
  }

  /// 없어진 탈것을 [Vehicles.retired]의 새 탈것으로 옮긴다 (매번 도는 정리 단계).
  static SaveJson _moveRetiredVehicles(SaveJson json) =>
      _moveVehicles(json, Vehicles.retired);

  /// 탈것을 [moves]의 새 탈것으로 옮긴다: 가진 탈것, 타는 탈것,
  /// 붙인 스티커(새 탈것에 이미 있으면 합침), 칠한 색, 그 탈것용으로 산 색('paint_x@bicycle').
  /// 예전 탈것의 처음 색(공짜)이 새 탈것의 처음 색과 다르면, 예전 탈것을 가졌거나 그 색을
  /// 칠해 두었을 때 새 탈것용으로 그 색을 선물한다 (가졌던 색을 잃지 않게).
  static SaveJson _moveVehicles(
    SaveJson json,
    Map<String, (String to, String freePaint)> moves,
  ) {
    String? moved(Object? id) => id is String ? moves[id]?.$1 : null;
    // 예전 탈것의 공짜 색이 새 탈것에서는 공짜가 아니면 그 색 이름('paint_green@firetruck')
    String? giftKey(String from) {
      final (to, free) = moves[from]!;
      final target = Vehicles.byId(to);
      if (target == null || target.defaultPaint == free) return null;
      return Vehicles.paintKey(to, free);
    }

    // 'paint_red@bicycle' → 'paint_red@train'
    String? movedPaintKey(String key) {
      final i = key.indexOf('@');
      if (i <= 0) return null;
      final to = moved(key.substring(i + 1));
      return to == null ? null : Vehicles.paintKey(to, key.substring(0, i));
    }

    final out = {...json};
    var changed = false;

    final owned = json['owned'];
    final newOwned = <Object?>[];
    if (owned is List) {
      for (final id in owned) {
        final to = moved(id) ?? (id is String ? movedPaintKey(id) : null);
        if (to != null) changed = true;
        final v = to ?? id;
        if (!newOwned.contains(v)) newOwned.add(v);
        final gift = moved(id) == null ? null : giftKey(id as String);
        if (gift != null && !newOwned.contains(gift)) newOwned.add(gift);
      }
    }

    final paints = json['paints'];
    if (paints is Map) {
      final newPaints = <Object?, Object?>{};
      // 새 탈것에 이미 칠한 색이 있으면 그 색을 둔다
      for (final e in paints.entries) {
        if (moved(e.key) == null) newPaints[e.key] = e.value;
      }
      for (final e in paints.entries) {
        final to = moved(e.key);
        if (to == null) continue;
        changed = true;
        final paint = e.value;
        newPaints.putIfAbsent(to, () => paint);
        final gift = giftKey(e.key as String);
        if (paint == moves[e.key]!.$2 && gift != null && owned is List) {
          if (!newOwned.contains(gift)) newOwned.add(gift);
        }
      }
      out['paints'] = newPaints;
    }
    if (owned is List) out['owned'] = newOwned;

    final ride = moved(json['ride']);
    if (ride != null) {
      out['ride'] = ride;
      changed = true;
    }

    final stickers = json['stickers'];
    if (stickers is Map && stickers.keys.any((k) => moved(k) != null)) {
      final merged = <Object?, Object?>{};
      for (final e in stickers.entries) {
        if (moved(e.key) == null) merged[e.key] = e.value;
      }
      for (final e in stickers.entries) {
        final to = moved(e.key);
        if (to == null || e.value is! List) continue;
        final have = merged[to];
        merged[to] = [if (have is List) ...have, ...(e.value as List)];
      }
      out['stickers'] = merged;
      changed = true;
    }
    return changed ? out : json;
  }

  static SaveJson _migrateVehicles(SaveJson json) {
    final out = {...json};
    final owned = json['owned'];
    if (owned is! List) return out;
    final newOwned = <Object?>[];
    final paints = <String, String>{};
    var refund = 0;
    // 지금 타고 있던 탈것의 색이 그 종류의 색이 되도록 먼저 처리한다
    final oldRide = json['ride'];
    final ids = owned.whereType<String>().toList()
      ..sort((a, b) => a == oldRide ? -1 : (b == oldRide ? 1 : 0));
    for (final id in ids) {
      final m = Vehicles.legacy[id];
      if (m == null) {
        newOwned.add(id);
        continue;
      }
      final (vehicle, paint, price) = m;
      final v = Vehicles.byId(vehicle)!;
      final isDefault = paint == v.defaultPaint;
      if (!isDefault) newOwned.add(paint);
      if (newOwned.contains(vehicle)) {
        // 같은 종류 두 번째 탈것: 색칠로 바뀐 만큼을 뺀 나머지를 돌려준다
        refund += max(0, price - (isDefault ? 0 : Vehicles.paintPrice));
      } else {
        newOwned.add(vehicle);
        paints[vehicle] = paint;
      }
    }
    out['owned'] = newOwned;
    out['paints'] = paints;
    if (oldRide is String && Vehicles.legacy.containsKey(oldRide)) {
      out['ride'] = Vehicles.legacy[oldRide]!.$1;
    }
    final stickers = json['stickers'];
    if (stickers is Map) {
      final merged = <String, List<Object?>>{};
      for (final e in stickers.entries) {
        final key = e.key;
        final to = key is String ? (Vehicles.legacy[key]?.$1 ?? key) : key;
        if (to is! String || e.value is! List) continue;
        merged.putIfAbsent(to, () => []).addAll(e.value as List);
      }
      out['stickers'] = merged;
    }
    final coins = json['coins'];
    if (refund > 0 && coins is int) out['coins'] = coins + refund;
    return out;
  }

  static SaveData fromJson(Map<String, Object?> json) {
    final d = SaveData.initial();
    final maxNumber = Stages.number.length;
    final maxColor = Stages.color.length;

    d.nickname = Nickname.sanitize(json['nickname']);
    d.zodiac = ZodiacInfo.parse(json['zodiac']);
    d.nicknameChosen = json['nicknameChosen'] is bool
        ? json['nicknameChosen'] as bool
        : d.nicknameChosen;
    // 이름 짓기를 지난 아이는 늘 다 만든 아이다 (예전 형식으로 만든 테스트·백업 값도)
    d.setupDone = json['setupDone'] == true || d.nicknameChosen;
    d.coins = _int(json['coins'], d.coins, 0, Economy.maxCoins);

    final owned = json['owned'];
    if (owned is List) {
      d.owned = owned
          .whereType<String>()
          .where(
            (id) =>
                ItemCatalog.exists(id) ||
                Vehicles.exists(id) ||
                Vehicles.paintExists(id) ||
                Vehicles.paintKeyValid(id),
          )
          .toSet();
    }

    final equipped = json['equipped'];
    if (equipped is Map) {
      for (final slot in ItemSlot.values) {
        final id = equipped[slot.name];
        final item = id is String ? ItemCatalog.byId(id) : null;
        // 존재하고, 가지고 있고, 부위가 맞는 아이템만 장착 상태로 복구
        if (item != null && item.slot == slot && d.owned.contains(item.id)) {
          d.equipped[slot] = item.id;
        }
      }
    }

    d.numberStageUnlocked = _int(json['numberStageUnlocked'], 1, 1, maxNumber);
    d.colorStageUnlocked = _int(json['colorStageUnlocked'], 1, 1, maxColor);
    d.numberStageCleared = _intSet(json['numberStageCleared'], 1, maxNumber);
    d.colorStageCleared = _intSet(json['colorStageCleared'], 1, maxColor);
    final maxShape = Stages.shape.length;
    final maxSize = Stages.size.length;
    final maxMatch = Stages.match.length;
    d.shapeStageUnlocked = _int(json['shapeStageUnlocked'], 1, 1, maxShape);
    d.sizeStageUnlocked = _int(json['sizeStageUnlocked'], 1, 1, maxSize);
    d.matchStageUnlocked = _int(json['matchStageUnlocked'], 1, 1, maxMatch);
    d.shapeStageCleared = _intSet(json['shapeStageCleared'], 1, maxShape);
    d.sizeStageCleared = _intSet(json['sizeStageCleared'], 1, maxSize);
    d.matchStageCleared = _intSet(json['matchStageCleared'], 1, maxMatch);
    final plays = json['plays'];
    if (plays is Map) {
      for (final name in gameStageCounts.keys) {
        final p = plays[name];
        final max = gameStageCounts[name]!;
        if (p is! Map) continue;
        d.plays[name] = PlayProgress()
          ..unlocked = _int(p['unlocked'], 1, 1, max)
          ..cleared.addAll(_intSet(p['cleared'], 1, max));
      }
    }
    d.sessionsPlayed = _int(json['sessionsPlayed'], 0, 0, 1 << 30);
    final last = json['lastGame'];
    final lastMax = last is String ? gameStageCounts[last] : null;
    if (lastMax != null) {
      d.lastGame = last as String;
      d.lastStage = _int(json['lastStage'], 1, 1, lastMax);
    }
    d.stars = _int(json['stars'], 0, 0, 1 << 30);
    d.voiceOn = json['voiceOn'] is bool ? json['voiceOn'] as bool : true;
    d.sfxOn = json['sfxOn'] is bool ? json['sfxOn'] as bool : true;
    d.musicOn = json['musicOn'] is bool ? json['musicOn'] as bool : true;
    d.eyeGuardOn = json['eyeGuardOn'] is bool
        ? json['eyeGuardOn'] as bool
        : true;
    final cal = json['eyeCalibration'];
    d.eyeCalibration = cal is num && cal > 0 && cal < 1 ? cal.toDouble() : null;
    d.eyeDistanceCm = _choice(
      json['eyeDistanceCm'],
      SafetyRules.eyeDistanceChoices,
      SafetyRules.defaultEyeDistance,
    );
    d.playLimitMin = _choice(
      json['playLimitMin'],
      SafetyRules.limitChoices,
      SafetyRules.defaultLimit,
    );
    d.eyeBreakMin = _choice(
      json['eyeBreakMin'],
      SafetyRules.breakChoices,
      SafetyRules.defaultBreak,
    );
    d.parentGateOn = json['parentGateOn'] is bool
        ? json['parentGateOn'] as bool
        : true;
    final day = json['playDay'];
    d.playDay = day is String && _dayPattern.hasMatch(day) ? day : null;
    d.playSeconds = d.playDay == null
        ? 0
        : _int(json['playSeconds'], 0, 0, 24 * 60 * 60);
    d.playBonusMin = d.playDay == null
        ? 0
        : _int(json['playBonusMin'], 0, 0, 24 * 60);
    final ride = json['ride'];
    d.ride = ride is String && d.ownsVehicle(ride) ? ride : null;
    final stickers = json['stickers'];
    if (stickers is Map) {
      for (final e in stickers.entries) {
        final id = e.key;
        if (id is! String || !d.ownsVehicle(id) || e.value is! List) continue;
        final list = (e.value as List)
            .map(PlacedSticker.fromJson)
            .whereType<PlacedSticker>()
            .take(Vehicles.maxStickers)
            .toList();
        if (list.isNotEmpty) d.stickers[id] = list;
      }
    }
    final paints = json['paints'];
    if (paints is Map) {
      for (final e in paints.entries) {
        final id = e.key, paint = e.value;
        if (id is String &&
            paint is String &&
            d.ownsVehicle(id) &&
            d.canPaint(id, paint)) {
          d.paints[id] = paint;
        }
      }
    }
    final vs = json['voiceStyle'];
    d.voiceStyle = vs is String && voiceStyles.contains(vs) ? vs : 'pack';
    final lang = json['language'];
    d.language = lang is String && languages.contains(lang) ? lang : 'auto';
    d.cameraNoticeSeen = json['cameraNoticeSeen'] == true;
    final cam = json['cameraPermission'];
    d.cameraPermission = cam is String && cameraPermissions.contains(cam)
        ? cam
        : 'unknown';
    d.unlocked = json['unlocked'] == true;
    final decor = json['decor'];
    if (decor is List) {
      d.decor.addAll(decor.whereType<String>().where(FriendDecors.exists));
    }
    final decorOn = json['decorOn'];
    if (decorOn is List) {
      d.decorOn.addAll(decorOn.whereType<String>().where(d.decor.contains));
    }
    final colors = json['friendColors'];
    if (colors is List) {
      d.friendColors.addAll(
        colors.whereType<String>().where(FriendColors.keyValid),
      );
    }
    final colorOn = json['friendColorOn'];
    if (colorOn is Map) {
      for (final e in colorOn.entries) {
        final z = Zodiac.values.where((z) => z.name == e.key);
        final c = e.value;
        if (z.isNotEmpty && c is String && d.ownsFriendColor(z.first, c)) {
          d.friendColorOn[z.first.name] = c;
        }
      }
    }
    final keep = json['keepStages'];
    if (keep is Map) {
      d.keepStages = {
        for (final e in keep.entries)
          if (e.key is String && gameStageCounts.containsKey(e.key))
            e.key as String: _int(e.value, 1, 1, gameStageCounts[e.key]!),
      };
    }
    return d;
  }

  static int _int(Object? v, int fallback, int min, int max) {
    if (v is int && v >= min && v <= max) return v;
    return fallback;
  }

  static int _choice(Object? v, List<int> choices, int fallback) =>
      v is int && choices.contains(v) ? v : fallback;

  static final _dayPattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  static Set<int> _intSet(Object? v, int min, int max) {
    if (v is! List) return {};
    return v.whereType<int>().where((x) => x >= min && x <= max).toSet();
  }
}
