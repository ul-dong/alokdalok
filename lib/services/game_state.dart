import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Locale;

import '../character/friend_art.dart' show FriendLook;
import '../character/nickname.dart';
import '../character/zodiac.dart';
import '../core/economy.dart';
import '../core/features.dart';
import '../data/friend_colors.dart';
import '../data/friend_decor.dart';
import '../data/item_catalog.dart';
import '../data/stages.dart';
import '../data/vehicles.dart';
import '../l10n/l10n.dart';
import '../l10n/phrases.dart';
import '../vehicle/vehicle_art.dart';
import 'audio_service.dart';
import 'backup_code.dart';
import 'child_profile.dart';
import 'entitlement.dart';
import 'eye_guard.dart';
import 'play_clock.dart';
import 'round_memo.dart';
import 'save_data.dart';
import 'storage_service.dart';

/// 놀이 종류. 이 값 하나로 단계 고르기·놀이 화면을 연다 (`games/game_entry.dart`).
enum GameKind {
  number,
  color,
  shape,
  size,
  match,
  hangul,
  sum,
  clock,
  money;

  /// [code] 언어('ko'/'en')에서 놀 수 있는 놀이. 한글 놀이는 한국어에서만 보인다
  /// (진행 기록은 그대로 남아 있어 한국어로 돌아오면 이어서 논다).
  static List<GameKind> playable(String code) => [
    for (final g in values)
      if (code == 'ko' || g != hangul) g,
  ];
}

extension GameKindInfo on GameKind {
  /// 화면에 쓰는 이름 (부모님용 보조 글자, 지금 언어)
  String get title => Phrases.current.gameTitle(this);

  /// 단계 수
  int get stageCount => switch (this) {
    GameKind.number => Stages.number.length,
    GameKind.color => Stages.color.length,
    GameKind.shape => Stages.shape.length,
    GameKind.size => Stages.size.length,
    GameKind.match => Stages.match.length,
    GameKind.hangul => Stages.hangul.length,
    GameKind.sum => Stages.sum.length,
    GameKind.clock => Stages.clock.length,
    GameKind.money => Stages.money.length,
  };

  /// 이 놀이 [stageId]단계의 한 판 문제 수: 1~3단계 3문제, 4단계부터 5문제,
  /// 짝 맞추기는 모든 단계 3판 (2027-01-02 사용자 결정)
  int questionsAt(int stageId) => this == GameKind.match
      ? Economy.matchQuestionsPerSession
      : stageId <= Economy.shortStageMax
      ? Economy.shortQuestionsPerSession
      : Economy.questionsPerSession;
}

/// 코인으로 사기 결과. [locked]: 1회 전체 해금이 있어야 살 수 있는 것 (코인으로는 열 수 없다).
enum PurchaseResult { ok, alreadyOwned, notEnoughCoins, unknownItem, locked }

/// 한 판을 끝냈을 때 받은 보상 내역
class SessionReward {
  const SessionReward({
    required this.complete,
    required this.firstPlay,
    required this.newStage,
    required this.unlockedStage,
  });

  final int complete;
  final int firstPlay;
  final int newStage;

  /// 새로 열린 단계 번호 (없으면 null)
  final int? unlockedStage;

  int get total => complete + firstPlay + newStage;
}

/// 앱 전체 상태. 화면은 이 객체만 바라보고, 저장은 이 객체가 책임진다.
class GameState extends ChangeNotifier {
  GameState({
    required this.storage,
    required this.audio,
    EyeGuard? eyeGuard,
    DateTime Function()? now,
    Entitlement? entitlement,
  }) : eye = eyeGuard ?? EyeGuard(),
       play = PlayClock(now: now),
       entitlement = entitlement ?? Entitlement() {
    // 눈 지킴이가 "쉬어 가기"로 넘어가거나 돌아오면 덮개([playBlock])가 바뀐다
    eye.addListener(_eyeChanged);
    this.entitlement.onChanged = _entitlementChanged;
  }

  /// 1회 전체 해금 (결제 기능 플래그가 꺼져 있으면 항상 전부 열림, 스토어도 건드리지 않음)
  final Entitlement entitlement;

  /// 스토어에서 해금을 받았다: 기기에 저장해서 다음 실행(오프라인 포함)에도 열려 있게 한다
  void _entitlementChanged(bool unlocked) {
    if (_d.unlocked == unlocked) return;
    _d.unlocked = unlocked;
    unawaited(_commit());
  }

  bool _eyeResting = false;
  void _eyeChanged() {
    if (eye.resting == _eyeResting) return;
    _eyeResting = eye.resting;
    notifyListeners();
  }

  final StorageService storage;
  final AudioService audio;

  /// 눈 지킴이 (화면 거리·자세)
  final EyeGuard eye;

  /// 하루 놀이 시간·눈 쉬기 시계
  final PlayClock play;

  /// 놀이 화면 밖에 두는 한 판 진행 (문제 번호·발자국·지금 문제). 화면이 다시 만들어져도
  /// 같은 문제에서 이어진다. 메모리에만 있고 아이를 바꾸거나 기록을 지우면 비운다.
  final RoundMemo rounds = RoundMemo();

  /// 창이 세로라서 "화면을 옆으로 돌려 주세요" 덮개가 화면을 가리고 있다 (앱이 채운다: `app.dart`).
  /// 놀이 화면은 이 동안 멈춤 화면을 띄우고, 가로로 돌아오면 같은 문제에서 이어 간다.
  final ValueNotifier<bool> rotatedAway = ValueNotifier(false);

  /// 놀이 멈춤 화면이 떠 있다 (멈춤 단추, 세로로 돌리기). 이 동안 같이 세기·다음 문제로 넘어가기가
  /// 기다렸다가 "계속"을 누르면 이어 간다. 놀이 화면 틀(GameFrame)이 채운다.
  final ValueNotifier<bool> gameHeld = ValueNotifier(false);

  /// 놀이가 멈춰 있으면 풀릴 때까지 기다린다 (멈춰 있지 않으면 바로 끝난다)
  Future<void> untilPlaying() {
    if (!gameHeld.value) return Future.value();
    final done = Completer<void>();
    void check() {
      if (gameHeld.value) return;
      gameHeld.removeListener(check);
      done.complete();
    }

    gameHeld.addListener(check);
    return done.future;
  }

  SaveData _d = SaveData.initial();
  bool _loaded = false;

  bool get loaded => _loaded;
  String get nickname => _d.nickname;
  bool get nicknameChosen => _d.nicknameChosen;
  Zodiac get zodiac => _d.zodiac;
  int get coins => _d.coins;
  int get stars => _d.stars;
  Set<String> get owned => Set.unmodifiable(_d.owned);
  Map<ItemSlot, String> get equipped => Map.unmodifiable(_d.equipped);
  bool get voiceOn => _d.voiceOn;
  bool get sfxOn => _d.sfxOn;
  int get sessionsPlayed => _d.sessionsPlayed;

  /// 지금 놀 수 있는 가장 높은 단계: 깬 만큼 열린 단계([progressStage])와 해금 범위([stageCap]) 중 작은 쪽.
  /// 결제가 꺼져 있으면 [progressStage]와 같다.
  int unlockedStage(GameKind g) => math.min(progressStage(g), stageCap(g));

  /// 깬 만큼 열린 단계 (해금 범위와 상관없이)
  int progressStage(GameKind g) => switch (g) {
    GameKind.number => _d.numberStageUnlocked,
    GameKind.color => _d.colorStageUnlocked,
    GameKind.shape => _d.shapeStageUnlocked,
    GameKind.size => _d.sizeStageUnlocked,
    GameKind.match => _d.matchStageUnlocked,
    _ => _d.plays[g.name]?.unlocked ?? 1,
  };
  Set<int> clearedStages(GameKind g) => Set.unmodifiable(_cleared(g));
  int stageCount(GameKind g) => g.stageCount;

  Set<int> _cleared(GameKind g) => switch (g) {
    GameKind.number => _d.numberStageCleared,
    GameKind.color => _d.colorStageCleared,
    GameKind.shape => _d.shapeStageCleared,
    GameKind.size => _d.sizeStageCleared,
    GameKind.match => _d.matchStageCleared,
    _ => _d.play(g.name).cleared,
  };

  void _setUnlocked(GameKind g, int stage) => switch (g) {
    GameKind.number => _d.numberStageUnlocked = stage,
    GameKind.color => _d.colorStageUnlocked = stage,
    GameKind.shape => _d.shapeStageUnlocked = stage,
    GameKind.size => _d.sizeStageUnlocked = stage,
    GameKind.match => _d.matchStageUnlocked = stage,
    _ => _d.play(g.name).unlocked = stage,
  };

  bool owns(String itemId) => _d.owned.contains(itemId);

  // ---------- 1회 전체 해금 (docs/MONETIZATION.md) ----------

  /// 모든 단계·아이템·탈것을 쓸 수 있는지 (결제가 꺼져 있으면 항상 true)
  bool get fullAccess => entitlement.fullAccess;

  /// 결제 없이 놀 수 있는 가장 높은 단계: 무료 범위, 그리고 결제가 처음 켜졌을 때 이미 열려 있던 단계
  int stageCap(GameKind g) {
    if (fullAccess) return g.stageCount;
    final keep = _d.keepStages?[g.name] ?? 0;
    return math.max(FreeTier.stages(g), keep).clamp(1, g.stageCount);
  }

  /// 이 단계는 1회 해금이 있어야 놀 수 있는지 (누르면 부모 확인 → 부모용 결제 화면)
  bool stageNeedsUnlock(GameKind g, int stageId) => stageId > stageCap(g);

  /// 이 아이템을 코인으로 사려면 해금이 필요한지. 이미 가진 것은 언제나 쓸 수 있다.
  bool itemLocked(String itemId) {
    if (fullAccess || _d.owned.contains(itemId)) return false;
    final item = ItemCatalog.byId(itemId);
    return item != null && !FreeTier.themes.contains(item.theme);
  }

  /// 이 탈것을 코인으로 사려면 해금이 필요한지. 이미 가진 탈것은 타기·꾸미기·색칠 모두 된다.
  bool vehicleLocked(String vehicleId) =>
      !fullAccess &&
      !_d.owned.contains(vehicleId) &&
      !FreeTier.vehicles.contains(vehicleId);

  /// 결제가 처음 켜진 실행에서 한 번: 지금 열려 있는 단계를 기억해 계속 놀 수 있게 한다
  bool _keepOpenStages() {
    if (!entitlement.enabled || _d.keepStages != null) return false;
    _d.keepStages = {for (final g in GameKind.values) g.name: progressStage(g)};
    return true;
  }

  // ---------- 또 하기 (홈의 가장 큰 자리) ----------

  /// 마지막으로 시작한 놀이 (아직 없거나, 지금 언어에 없는 놀이면 null)
  GameKind? get lastGame {
    final name = _d.lastGame;
    for (final g in GameKind.playable(L10n.code)) {
      if (g.name == name) return g;
    }
    return null;
  }

  /// 마지막으로 시작한 단계 (기록 그대로)
  int get lastStage => _d.lastStage;

  /// "또 하기"로 들어갈 단계: 마지막 단계. 혹시 잠겨 있으면 열린 단계 중 가장 높은 단계.
  int replayStage(GameKind g) {
    final open = unlockedStage(g);
    if (lastGame != g) return open;
    return _d.lastStage.clamp(1, open);
  }

  /// 놀이 화면이 열릴 때 부른다: 마지막으로 시작한 놀이와 단계를 기억한다.
  /// 놀이 화면이 만들어지는 중에 불리므로 화면을 다시 그리라고 알리지는 않는다
  /// (홈은 돌아올 때 다시 그린다). 같은 값이면 저장도 건너뛴다.
  Future<void> rememberPlay(GameKind g, int stageId) async {
    audio.focusGame(g); // 웹: 이 놀이의 녹음을 먼저 받는다
    final stage = stageId.clamp(1, g.stageCount);
    if (_d.lastGame == g.name && _d.lastStage == stage) return;
    _d.lastGame = g.name;
    _d.lastStage = stage;
    await storage.save(_d);
  }

  Future<void> load() async {
    _d = await storage.load();
    _siblings.clear();
    for (final id in storage.children) {
      if (id != storage.current) _siblings[id] = await storage.read(id);
    }
    // 결제가 꺼져 있으면 아래 두 줄은 아무 일도 하지 않는다 (스토어 연결 없음)
    entitlement.restoreCached(_d.unlocked);
    if (_keepOpenStages()) await storage.save(_d);
    _applyAudio();
    _applySafety();
    play.restore(
      day: _d.playDay,
      usedSeconds: _d.playSeconds,
      bonusMinutes: _d.playBonusMin,
    );
    eye.calibration = _d.eyeCalibration;
    // 켜 두기만 하고, 카메라는 아이 화면이 보일 때만 켠다 (EyeGuard.wanted).
    // 첫 실행 부모님 안내를 보기 전에는 켜지 않는다 (카메라 권한 창이 먼저 뜨지 않게).
    eye.enabled = _eyeEnabled;
    _loaded = true;
    notifyListeners();
    // 스토어는 뒤에서 조용히 연결한다 (오프라인이면 캐시된 해금 그대로)
    if (entitlement.enabled) {
      _lastAccess = entitlement.fullAccess;
      entitlement
        ..removeListener(_accessChanged)
        ..addListener(_accessChanged);
      unawaited(entitlement.start());
    }
  }

  bool _lastAccess = true;
  void _accessChanged() {
    if (entitlement.fullAccess == _lastAccess) return;
    _lastAccess = entitlement.fullAccess;
    notifyListeners();
  }

  Future<void> _commit() async {
    notifyListeners();
    await storage.save(_d);
  }

  void _applyAudio() {
    audio.voiceOn = _d.voiceOn;
    audio.sfxOn = _d.sfxOn;
    audio.voiceStyle = _d.voiceStyle;
    audio.musicOn = _d.musicOn;
    languageSetting.value = _d.language;
  }

  void _applySafety() {
    eye.tooCloseCm = _d.eyeDistanceCm.toDouble();
    play
      ..limitMinutes = _d.playLimitMin
      ..breakMinutes = _d.eyeBreakMin;
  }

  bool get musicOn => _d.musicOn;

  bool get eyeGuardOn => _d.eyeGuardOn;

  Future<void> setEyeGuard(bool on) async {
    _d.eyeGuardOn = on;
    eye.enabled = _eyeEnabled;
    await _commit();
  }

  /// 눈 지킴이를 실제로 켤지: 설정이 켜져 있고, 부모님 카메라 안내를 지났을 때
  bool get _eyeEnabled => _d.eyeGuardOn && _d.cameraNoticeSeen;

  // ---------- 부모님 카메라 안내 (2026-11-15) ----------

  /// 첫 실행에서 부모님 카메라 안내를 띄울지 (아직 안 봤고, 이 기기에서 눈 지킴이를 쓸 수 있을 때).
  /// 이 안내가 끝나기 전에는 눈 지킴이가 카메라를 열지 않는다.
  bool get cameraNoticeNeeded => !_d.cameraNoticeSeen && eye.supported;

  /// 안내에서 고른 카메라 권한 결과 ('unknown' / 'granted' / 'denied' / 'later')
  String get cameraPermission => _d.cameraPermission;

  /// 설정에서 눈 지킴이를 켤 때 안내를 다시 보여 줄지 (안내로 허용한 적이 없으면)
  bool get cameraNoticeBeforeEnable => _d.cameraPermission != 'granted';

  /// [허용하고 시작]을 눌렀다: 이때 처음으로 카메라 권한을 묻는다. 허용되면 true.
  /// 결과 저장은 [answerCameraNotice]가 한다 (거부 안내를 보여 준 뒤).
  Future<EyeAccess> requestCamera() => eye.requestAccess();

  /// 부모님 카메라 안내를 마쳤다. [answer]: 'granted'(허용), 'denied'(허용 안 함), 'later'(나중에).
  /// 허용이면 눈 지킴이를 켜고, 아니면 눈 지킴이만 끈다(앱은 그대로). 다시 묻지 않고,
  /// 부모님이 설정에서 켜면 안내를 다시 보여 준다.
  Future<void> answerCameraNotice(String answer) async {
    assert(const ['granted', 'denied', 'later'].contains(answer));
    _d.cameraNoticeSeen = true;
    _d.cameraPermission = answer;
    _d.eyeGuardOn = answer == 'granted';
    eye.enabled = _eyeEnabled;
    await _commit();
  }

  /// 지금 거리를 30cm 기준으로 저장. 얼굴이 안 보이면 false.
  Future<bool> calibrateEye() async {
    // 설정 화면에서는 카메라가 꺼져 있으니 잠깐 켜서 얼굴을 한 번 본다
    final v = await eye.measureAndCalibrate();
    if (v == null) return false;
    _d.eyeCalibration = v;
    await _commit();
    return true;
  }

  Future<void> resetEyeCalibration() async {
    _d.eyeCalibration = null;
    eye.calibration = null;
    await _commit();
  }

  Future<void> setMusic(bool on) async {
    _d.musicOn = on;
    _applyAudio();
    await _commit();
  }

  String get voiceStyle => _d.voiceStyle;

  // ---------- 언어 ----------

  /// 언어 설정: 'auto'(기기 언어) / 'ko' / 'en'. 앱(MaterialApp)이 이 값을 듣고 다시 그린다.
  final ValueNotifier<String> languageSetting = ValueNotifier('auto');

  String get language => _d.language;

  Future<void> setLanguage(String language) async {
    if (!SaveData.languages.contains(language)) return;
    _d.language = language;
    languageSetting.value = language;
    await _commit();
  }

  /// 실제로 쓰는 언어가 정해졌을 때 (앱이 MaterialApp의 언어를 알려 준다).
  /// 화면 밖 문장(놀이 문제 등)과 목소리 언어를 맞춘다. 언어가 바뀌었으면 true.
  bool applyLocale(Locale locale) {
    final changed = L10n.use(locale);
    audio.locale = L10n.code;
    return changed;
  }

  Future<void> setVoiceStyle(String style) async {
    if (!SaveData.voiceStyles.contains(style)) return;
    _d.voiceStyle = style;
    _applyAudio();
    await _commit();
  }

  // ---------- 캐릭터 ----------

  Future<void> setZodiac(Zodiac z) async {
    if (_d.zodiac == z) return;
    _d.zodiac = z;
    await _commit();
  }

  // ---------- 닉네임 ----------

  /// 규칙에 맞으면 저장하고 true. 아니면 아무것도 바꾸지 않고 false.
  Future<bool> setNickname(String value) async {
    if (!Nickname.isValid(value)) return false;
    _d.nickname = value;
    await _finishSetup();
    return true;
  }

  /// 첫 실행 닉네임 화면을 건너뛰면 기본 닉네임을 쓴다.
  Future<void> skipNickname() => _finishSetup();

  /// 이름 짓기의 "좋아요": 아이 만들기가 끝난다. "아이 추가"로 만드는 중이던 새 아이는
  /// 여기서 처음으로 자리를 얻고 저장된다 (그전에는 메모리에만 있었다).
  Future<void> _finishSetup() async {
    _d
      ..nicknameChosen = true
      ..setupDone = true;
    final id = _draftId;
    if (id == null) return _commit();
    _draftId = null;
    final selected = storage.select(id);
    await _commit();
    await selected;
  }

  // ---------- 코인과 보상 ----------

  /// 정답 보상. 오답에는 이 함수를 부르지 않으므로 코인이 줄어드는 경우는 없다.
  Future<int> rewardCorrect({required bool firstTry}) async {
    final amount = firstTry
        ? Economy.correctFirstTry
        : Economy.correctAfterRetry;
    _d.coins = (_d.coins + amount).clamp(0, Economy.maxCoins);
    if (firstTry) _d.stars += 1;
    await _commit();
    return amount;
  }

  /// 한 판 완료 보상과 다음 단계 열기.
  Future<SessionReward> completeSession(GameKind game, int stageId) async {
    final firstPlay = _d.sessionsPlayed == 0 ? Economy.firstPlayBonus : 0;
    final cleared = _cleared(game);
    final newStage = cleared.contains(stageId) ? 0 : Economy.newStageBonus;
    cleared.add(stageId);

    int? unlocked;
    final next = stageId + 1;
    if (next <= stageCount(game) && progressStage(game) < next) {
      _setUnlocked(game, next);
      // 해금이 있어야 하는 단계면 "열렸어요"라고 하지 않는다 (진행은 기억해 둔다)
      if (!stageNeedsUnlock(game, next)) unlocked = next;
    }

    final reward = SessionReward(
      complete: Economy.sessionComplete,
      firstPlay: firstPlay,
      newStage: newStage,
      unlockedStage: unlocked,
    );
    _d.sessionsPlayed += 1;
    _d.coins = (_d.coins + reward.total).clamp(0, Economy.maxCoins);
    await _commit();
    return reward;
  }

  // ---------- 상점과 꾸미기 ----------

  bool canAfford(String itemId) {
    final item = ItemCatalog.byId(itemId);
    return item != null && _d.coins >= item.price;
  }

  /// 게임 코인으로만 산다. 현금 결제는 없다.
  Future<PurchaseResult> purchase(String itemId) async {
    final item = ItemCatalog.byId(itemId);
    // 옷 상점을 닫았다 (kWearablesOpen): 옷은 살 수 없다
    if (item == null || !kWearablesOpen) return PurchaseResult.unknownItem;
    if (_d.owned.contains(itemId)) return PurchaseResult.alreadyOwned;
    // 해금이 필요한 아이템은 코인이 많아도 살 수 없다 (코인으로 결제 상품을 사는 길은 없다)
    if (itemLocked(itemId)) return PurchaseResult.locked;
    if (_d.coins < item.price) return PurchaseResult.notEnoughCoins;
    _d.coins -= item.price;
    _d.owned.add(itemId);
    _d.equipped[item.slot] = itemId; // 사자마자 입혀 준다
    await _commit();
    return PurchaseResult.ok;
  }

  // ---------- 친구 전용 꾸미기 ----------

  /// 이 꾸미기를 가졌는지
  bool ownsDecor(FriendDecor d) => _d.decor.contains(d.id);

  /// 이 꾸미기를 입었는지(놓았는지)
  bool wearsDecor(FriendDecor d) => _d.decorOn.contains(d.id);

  /// 친구 [z]가 지금 입은 꾸미기 (친구마다 따로 기억한다)
  FriendLook lookOf(Zodiac z) => FriendLook(
    outfit: _d.decorOn.contains(FriendDecors.idOf(z, DecorKind.outfit)),
    side: _d.decorOn.contains(FriendDecors.idOf(z, DecorKind.side)),
    tint: colorOf(z)?.color,
  );

  /// 친구 전용 꾸미기를 놀이 코인으로만 산다 (현금 결제·뽑기 없음). 지금 친구의 것만 살 수 있다.
  /// 사면 바로 입혀 준다. 코인이 모자라면 아무것도 바꾸지 않는다.
  Future<PurchaseResult> buyDecor(FriendDecor d) async {
    if (!FriendDecors.exists(d.id) || d.zodiac != _d.zodiac) {
      return PurchaseResult.unknownItem;
    }
    if (_d.decor.contains(d.id)) return PurchaseResult.alreadyOwned;
    if (_d.coins < d.price) return PurchaseResult.notEnoughCoins;
    _d.coins -= d.price;
    _d.decor.add(d.id);
    _d.decorOn.add(d.id);
    await _commit();
    return PurchaseResult.ok;
  }

  /// 입기 / 벗기. 가진 것을 지금 친구만 입을 수 있다. 바뀌었으면 true.
  Future<bool> toggleDecor(FriendDecor d) async {
    if (d.zodiac != _d.zodiac || !_d.decor.contains(d.id)) return false;
    if (!_d.decorOn.remove(d.id)) _d.decorOn.add(d.id);
    await _commit();
    return true;
  }

  // ---------- 친구 색 바꾸기 (2027-01-02) ----------

  /// 친구 [z]에 지금 칠한 색 (null이면 원래 색). 친구마다 따로 기억한다.
  FriendColor? colorOf(Zodiac z) => FriendColors.byId(_d.friendColorOn[z.name]);

  /// 이 친구용으로 이 색을 가졌는지 (원래 색은 늘 가진 것으로 본다: [colorId] null)
  bool ownsFriendColor(Zodiac z, String? colorId) =>
      colorId == null || _d.ownsFriendColor(z, colorId);

  /// 지금 친구의 색을 놀이 코인으로만 산다 (현금 결제·뽑기 없음). 친구마다 색깔마다 따로 산다.
  /// 사면 바로 칠해 준다. 코인이 모자라면 아무것도 바꾸지 않는다.
  Future<PurchaseResult> buyFriendColor(String colorId) async {
    final z = _d.zodiac;
    if (!FriendColors.offered(z, colorId)) return PurchaseResult.unknownItem;
    if (_d.ownsFriendColor(z, colorId)) return PurchaseResult.alreadyOwned;
    if (_d.coins < FriendColors.price) return PurchaseResult.notEnoughCoins;
    _d.coins -= FriendColors.price;
    _d.friendColors.add(FriendColors.key(z, colorId));
    _d.friendColorOn[z.name] = colorId;
    await _commit();
    return PurchaseResult.ok;
  }

  /// 지금 친구에게 산 색을 칠한다 ([colorId] null이면 원래 색으로). 바뀌었으면 true.
  Future<bool> setFriendColor(String? colorId) async {
    final z = _d.zodiac;
    if (colorId == null) {
      if (_d.friendColorOn.remove(z.name) == null) return false;
    } else {
      if (!_d.ownsFriendColor(z, colorId)) return false;
      if (_d.friendColorOn[z.name] == colorId) return false;
      _d.friendColorOn[z.name] = colorId;
    }
    await _commit();
    return true;
  }

  // ---------- 탈것과 스티커 ----------

  String? get ride => _d.ride;
  bool ownsVehicle(String id) => _d.ownsVehicle(id);
  List<PlacedSticker> stickersOf(String vehicleId) =>
      List.unmodifiable(_d.stickers[vehicleId] ?? const []);

  /// 탈것도 게임 코인으로만 산다. 타는 것은 "탑승!"을 눌러야 한다 ([setRide]).
  Future<PurchaseResult> buyVehicle(String id) async {
    final v = Vehicles.byId(id);
    if (v == null) return PurchaseResult.unknownItem;
    if (_d.owned.contains(id)) return PurchaseResult.alreadyOwned;
    if (vehicleLocked(id)) return PurchaseResult.locked;
    if (_d.coins < v.price) return PurchaseResult.notEnoughCoins;
    _d.coins -= v.price;
    _d.owned.add(id);
    await _commit();
    return PurchaseResult.ok;
  }

  /// 이 탈것에 지금 칠해진 색
  VehiclePaint paintOf(String vehicleId) {
    final v = Vehicles.byId(vehicleId);
    final id = _d.paints[vehicleId];
    if (id != null) return Vehicles.paintById(id)!;
    return v == null ? Vehicles.paints.first : Vehicles.defaultPaintOf(v);
  }

  /// 이 탈것용으로 이 색을 가졌는지 (기본 색 포함)
  bool ownsPaint(String vehicleId, String paintId) =>
      _d.canPaint(vehicleId, paintId);
  bool canPaint(String vehicleId, String paintId) =>
      _d.canPaint(vehicleId, paintId);

  /// 색을 코인으로 산다. 탈것마다 색깔별로 따로 산다.
  Future<PurchaseResult> buyPaint(String vehicleId, String paintId) async {
    if (!Vehicles.paintExists(paintId) || !_d.ownsVehicle(vehicleId)) {
      return PurchaseResult.unknownItem;
    }
    if (_d.canPaint(vehicleId, paintId)) return PurchaseResult.alreadyOwned;
    if (_d.coins < Vehicles.paintPrice) return PurchaseResult.notEnoughCoins;
    _d.coins -= Vehicles.paintPrice;
    _d.owned.add(Vehicles.paintKey(vehicleId, paintId));
    await _commit();
    return PurchaseResult.ok;
  }

  /// 탈것 색칠하기. 가진 탈것에, 칠할 수 있는 색만. 칠했으면 true.
  Future<bool> setPaint(String vehicleId, String paintId) async {
    if (!_d.ownsVehicle(vehicleId) || !_d.canPaint(vehicleId, paintId)) {
      return false;
    }
    _d.paints[vehicleId] = paintId;
    await _commit();
    return true;
  }

  /// 탈것에 타기 / 내리기 (null이면 걸어 다님)
  Future<void> setRide(String? id) async {
    if (id != null && !_d.ownsVehicle(id)) return;
    _d.ride = id;
    await _commit();
  }

  /// 스티커 붙이기. 가진 탈것에만, 최대 [Vehicles.maxStickers]장. 붙였으면 true.
  Future<bool> addSticker(String vehicleId, PlacedSticker sticker) async {
    if (!_d.ownsVehicle(vehicleId)) return false;
    final list = _d.stickers.putIfAbsent(vehicleId, () => []);
    if (list.length >= Vehicles.maxStickers) return false;
    list.add(sticker);
    await _commit();
    return true;
  }

  /// 탈것 꾸미기에서 [sticker] 자리를 눌렀을 때 ([StickerRules.tap]):
  /// 같은 모양 스티커 위면 떼고, 겹치면 덮어쓰고, 빈 곳이면 붙인다.
  Future<StickerTap> tapSticker(String vehicleId, PlacedSticker sticker) async {
    final v = Vehicles.byId(vehicleId);
    if (v == null || !_d.ownsVehicle(vehicleId)) return StickerTap.outside;
    final (list, result) = StickerRules.tap(
      _d.stickers[vehicleId] ?? const [],
      sticker,
      VehicleArt.spec(v.kind),
    );
    if (result == StickerTap.outside || result == StickerTap.full) {
      return result;
    }
    if (list.isEmpty) {
      _d.stickers.remove(vehicleId);
    } else {
      _d.stickers[vehicleId] = list;
    }
    await _commit();
    return result;
  }

  Future<void> removeSticker(String vehicleId, int index) async {
    final list = _d.stickers[vehicleId];
    if (list == null || index < 0 || index >= list.length) return;
    list.removeAt(index);
    await _commit();
  }

  Future<void> clearStickers(String vehicleId) async {
    if (_d.stickers.remove(vehicleId) != null) await _commit();
  }

  /// 가지고 있는 아이템만 장착할 수 있다. 같은 부위의 아이템은 바뀐다.
  Future<bool> equip(String itemId) async {
    final item = ItemCatalog.byId(itemId);
    if (!kWearablesOpen || item == null || !_d.owned.contains(itemId)) {
      return false;
    }
    _d.equipped[item.slot] = itemId;
    await _commit();
    return true;
  }

  Future<void> unequip(ItemSlot slot) async {
    if (_d.equipped.remove(slot) != null) await _commit();
  }

  /// 장착 중이면 벗고, 아니면 입는다.
  Future<void> toggleEquip(String itemId) async {
    final item = ItemCatalog.byId(itemId);
    if (item == null) return;
    if (_d.equipped[item.slot] == itemId) {
      await unequip(item.slot);
    } else {
      await equip(itemId);
    }
  }

  /// 기본 모습으로 (아이템은 그대로 보유)
  Future<void> resetOutfit() async {
    _d.equipped.clear();
    await _commit();
  }

  // ---------- 설정 ----------

  Future<void> setVoice(bool on) async {
    _d.voiceOn = on;
    _applyAudio();
    if (!on) await audio.stopVoice();
    await _commit();
  }

  Future<void> setSfx(bool on) async {
    _d.sfxOn = on;
    _applyAudio();
    await _commit();
  }

  // ---------- 아이 안전 (부모님 설정) ----------

  int get eyeDistanceCm => _d.eyeDistanceCm;
  int get playLimitMin => _d.playLimitMin;
  int get eyeBreakMin => _d.eyeBreakMin;
  bool get parentGateOn => _d.parentGateOn;

  /// 눈 보호 거리 (cm). 선택지에 없는 값은 무시.
  Future<void> setEyeDistance(int cm) async {
    if (!SafetyRules.eyeDistanceChoices.contains(cm)) return;
    _d.eyeDistanceCm = cm;
    _applySafety();
    await _commit();
  }

  /// 하루 놀이 시간 (분, 0 = 제한 없음). 선택지에 없는 값은 무시.
  Future<void> setPlayLimit(int minutes) async {
    if (!SafetyRules.limitChoices.contains(minutes)) return;
    _d.playLimitMin = minutes;
    _applySafety();
    await _commit();
  }

  /// 눈 쉬기 간격 (분). 선택지에 없는 값은 무시.
  Future<void> setEyeBreak(int minutes) async {
    if (!SafetyRules.breakChoices.contains(minutes)) return;
    _d.eyeBreakMin = minutes;
    _applySafety();
    await _commit();
  }

  Future<void> setParentGate(bool on) async {
    _d.parentGateOn = on;
    await _commit();
  }

  /// 지금 놀이를 막고 있는 것 (놀이 시간 끝 / 눈 쉬기 / 눈 지킴이 쉬어 가기)
  PlayBlock get playBlock {
    final b = play.block;
    if (b != PlayBlock.none) return b;
    return eye.resting ? PlayBlock.eyeRest : PlayBlock.none;
  }

  /// "쉬어 가기" 화면을 눌렀다: 다시 놀고 카메라를 다시 켠다
  void wakeFromEyeRest() => eye.wake();

  int _savedPlaySeconds = 0;

  /// 1초마다 부른다 (덮개 위젯). 막는 상태가 바뀌면 화면에 알리고,
  /// 논 시간은 30초마다 저장한다.
  void tickPlay() {
    final changed = play.tick();
    _syncPlay(force: changed);
    if (changed) notifyListeners();
  }

  /// 앱이 뒤로 갔다 / 돌아왔다
  void pausePlay() {
    play.pause();
    _syncPlay(force: true);
  }

  void resumePlay() {
    if (play.resume()) notifyListeners();
    _syncPlay();
  }

  /// 부모 확인 뒤 15분 더 놀기
  Future<void> extendPlay() async {
    play.extend();
    _syncPlay(force: true);
    notifyListeners();
  }

  /// 오늘 논 기록을 저장값에 옮기고, 많이 바뀌었으면(또는 [force]) 저장한다.
  /// 화면 전체를 다시 그리지 않도록 알리지 않고 저장만 한다.
  void _syncPlay({bool force = false}) {
    final secs = play.used.inSeconds;
    final changed =
        _d.playDay != play.day || _d.playBonusMin != play.bonusMinutes;
    _d
      ..playDay = play.day
      ..playSeconds = secs
      ..playBonusMin = play.bonusMinutes;
    if (force || changed || (secs - _savedPlaySeconds).abs() >= 30) {
      _savedPlaySeconds = secs;
      unawaited(storage.save(_d));
    }
  }

  // ---------- 아이 프로필 (형제자매) ----------

  /// 지금 놀지 않는 아이들의 기록 (저장 자리 → 기록)
  final Map<int, SaveData> _siblings = {};

  /// 이 기기의 아이들 (보여 주는 순서). 프로필을 쓰지 않으면 한 명.
  List<ChildProfile> get children => [
    for (final id in storage.children) _profile(id, _siblings[id] ?? _d),
  ];

  ChildProfile _profile(int id, SaveData d) => ChildProfile(
    id,
    d,
    timeUp: id == storage.current
        ? play.limitReached
        : _d.playLimitMin > 0 &&
              d.playDay == PlayClock.dayKey(play.now) &&
              d.playSeconds >= (_d.playLimitMin + d.playBonusMin) * 60,
  );

  /// 지금 아이의 자리 (새 아이를 만드는 중이면 그 아이가 받을 자리)
  int get currentChild => _draftId ?? storage.current;

  /// "아이 추가"로 만드는 중인 새 아이의 자리. "좋아요"를 누를 때까지는 저장하지 않는다.
  int? _draftId;

  /// "아이 추가"로 새 아이를 만드는 중인지 (친구 고르기에 ← 그만두기 단추가 생긴다)
  bool get addingChild => _draftId != null;

  /// 아이가 둘 이상인지 (한 명뿐인 집에서는 아이 바꾸기를 보여 주지 않는다)
  bool get hasSiblings => storage.children.length > 1;

  bool get canAddChild => _draftId == null && storage.freeSlot != null;

  /// 화면을 모두 닫기 / 다시 열기 (앱이 채운다: `app.dart`). 앞 아이의 놀이 화면과 타이머가
  /// 모두 사라진 뒤에 기록을 바꿔야 늦은 보상이 다음 아이에게 가지 않는다.
  Future<void> Function()? closeScreens;
  VoidCallback? openScreens;

  bool _switching = false;
  bool _welcome = false;

  /// 아이가 막 바뀌었으면 홈에서 할 인사 (한 번만). 이름이 녹음에 있으면 이름으로,
  /// 없으면 그 아이의 캐릭터가 인사한다 (모두 녹음된 말).
  String? takeWelcome() {
    if (!_welcome) return null;
    _welcome = false;
    final name = Phrases.current.nickname(_d.nickname);
    return Phrases.current.randomNames.contains(name)
        ? L10n.current.nickname_greetSay(name)
        : '${L10n.current.poke_helloSay} ${_d.zodiac.hello}';
  }

  /// 다른 아이로 바꾼다. 부모 확인 뒤에만 부른다. 바꿨으면 true.
  Future<bool> switchChild(int id) async {
    final next = _siblings[id];
    return next != null && await _openChild(id, next);
  }

  /// 새 아이를 만들고 그 아이로 바꾼다 (첫 실행처럼 친구 고르기부터). 자리가 없으면 false.
  /// 새 아이는 이름 짓기에서 "좋아요"를 누를 때 처음 저장된다. 그전에 [cancelAddChild]로
  /// 그만두면 아무것도 남지 않고 앞 아이가 그대로 지금 아이다.
  Future<bool> addChild() async {
    final id = storage.freeSlot;
    if (id == null || _draftId != null) return false;
    return _openChild(id, SaveData.initial(), draft: true);
  }

  /// "아이 추가"를 그만둔다: 저장하지 않은 새 아이를 버리고 앞 아이로 돌아간다.
  /// 친구 고르기 화면 하나만 떠 있을 때 부르므로 화면을 닫지 않는다.
  bool cancelAddChild() {
    if (_draftId == null) return false;
    final back = _siblings.remove(storage.current);
    if (back == null) return false;
    _draftId = null;
    storage.endDraft();
    _d = DeviceSettings.apply(DeviceSettings.of(_d), back);
    play.handOver(
      day: _d.playDay,
      usedSeconds: _d.playSeconds,
      bonusMinutes: _d.playBonusMin,
    );
    _savedPlaySeconds = play.used.inSeconds;
    rounds.clear();
    unawaited(audio.stopVoice());
    notifyListeners();
    return true;
  }

  Future<bool> _openChild(int id, SaveData next, {bool draft = false}) async {
    if (_switching || _draftId != null) return false;
    _switching = true;
    try {
      await closeScreens?.call();
      rounds.clear();
      // 앞 아이의 저장이 끝나야 넘어간다 (저장하지 못하면 바꾸지 않는다)
      play.tick();
      _syncPlay();
      if (!await storage.save(_d)) return false;

      // 여기부터 자리를 바꿀 때까지는 기다림 없이 한 번에 한다
      _syncPlay(force: true);
      _siblings
        ..[storage.current] = _d
        ..remove(id);
      _d = DeviceSettings.apply(DeviceSettings.of(_d), next);
      // 새 아이: 자리와 순서는 "좋아요" 때 정한다. 그때까지 저장은 모두 건너뛴다.
      if (draft) {
        _draftId = id;
        storage.startDraft();
      }
      final selected = draft ? Future<void>.value() : storage.select(id);
      play.handOver(
        day: _d.playDay,
        usedSeconds: _d.playSeconds,
        bonusMinutes: _d.playBonusMin,
      );
      _savedPlaySeconds = play.used.inSeconds;
      _keepOpenStages();
      _welcome = _d.nicknameChosen;
      eye.wake();
      unawaited(audio.stopVoice());
      await _commit();
      await selected;
      return true;
    } finally {
      _switching = false;
      openScreens?.call();
    }
  }

  /// 아이 한 명의 기록을 지운다 (되돌릴 수 없다). 마지막 한 명은 지우지 않는다.
  /// 지금 아이를 지우면 먼저 남는 아이로 바꾼다.
  Future<bool> deleteChild(int id) async {
    if (!hasSiblings ||
        _switching ||
        _draftId != null ||
        !storage.children.contains(id)) {
      return false;
    }
    if (id == currentChild) {
      final stay = storage.children.firstWhere((c) => c != id);
      if (!await switchChild(stay)) return false;
    }
    _siblings.remove(id);
    final done = storage.delete(id);
    notifyListeners();
    await done;
    return true;
  }

  // ---------- 백업 ----------

  /// 다른 기기로 옮기는 'ALOK1-' 백업 글자
  String exportBackup() => BackupCode.encode(_d);

  /// 백업 글자로 복구한다. 잘못된 글자면 아무것도 바꾸지 않고 이유를 돌려준다.
  Future<BackupError?> restoreBackup(String text) async {
    final r = BackupCode.decode(text);
    var data = r.data;
    if (data == null) return r.error;
    // 새 아이를 만드는 중에는 복구하지 않는다 (설정 화면이 열리지 않아 실제로는 오지 않는다).
    // 복구는 늘 지금 아이의 기록만 바꾸고 새 자리는 만들지 않는다.
    if (_draftId != null) return BackupError.unfinished;
    // 아이가 둘 이상이면 지금 아이의 기록만 바꾸고, 함께 쓰는 설정은 이 기기 것을 지킨다
    if (hasSiblings) data = DeviceSettings.apply(DeviceSettings.of(_d), data);
    // 이 기기에만 맞는 값(카메라 보정, 오늘 논 시간)은 지금 기기 것을 그대로 쓴다
    data
      ..eyeCalibration = _d.eyeCalibration
      ..playDay = _d.playDay
      ..playSeconds = _d.playSeconds
      ..playBonusMin = _d.playBonusMin
      // 카메라 안내·권한은 이 기기 것. 눈 지킴이 켜짐도 이 기기의 권한을 따라야
      // 안내 없이 권한 창이 뜨지 않으므로 이 기기 값을 그대로 쓴다.
      ..cameraNoticeSeen = _d.cameraNoticeSeen
      ..cameraPermission = _d.cameraPermission
      ..eyeGuardOn = _d.eyeGuardOn
      // 결제 해금은 이 기기(스토어 계정) 것. 지켜 주는 단계는 둘 중 더 높은 쪽.
      ..unlocked = _d.unlocked
      ..keepStages = _mergeKeep(_d.keepStages, data.keepStages)
      // 지금 아이는 이미 있는 아이다: 덜 만든 아이의 백업(예전 형식 포함)을 받아도 덜 만든 아이가 되어
      // 다음에 켤 때 지워지지 않게 한다 (이름을 고르지 않은 백업이면 친구 고르기부터 다시 한다)
      ..setupDone = data.setupDone || _d.setupDone;
    _d = data;
    rounds.clear();
    _applyAudio();
    _applySafety();
    _applyEyeRunning();
    await _commit();
    return null;
  }

  /// 저장값의 눈 보호 켜짐/꺼짐을 눈 지킴이에 알린다 (카메라는 필요할 때만 켜진다)
  void _applyEyeRunning() {
    eye.calibration = _d.eyeCalibration;
    eye.enabled = _eyeEnabled;
  }

  static Map<String, int>? _mergeKeep(
    Map<String, int>? a,
    Map<String, int>? b,
  ) {
    if (a == null || b == null) return a ?? b;
    return {
      for (final k in {...a.keys, ...b.keys}) k: math.max(a[k] ?? 1, b[k] ?? 1),
    };
  }

  /// 부모용: 지금 아이의 기록 모두 지우기 (산 해금과 지켜 주는 단계는 기록이 아니라 그대로 둔다).
  /// 아이가 한 명이면 설정도 처음으로 돌리고, 둘 이상이면 함께 쓰는 설정은 그대로 둔다.
  Future<void> resetAll() async {
    final fresh = SaveData.initial()
      ..unlocked = _d.unlocked
      ..keepStages = _d.keepStages
      // 기록만 지운다: 아이는 그대로 있는 아이라 다음에 켤 때 덜 만든 아이로 지워지지 않는다
      ..setupDone = _d.setupDone;
    _d = hasSiblings
        ? DeviceSettings.apply(DeviceSettings.of(_d), fresh)
        : fresh;
    rounds.clear();
    _applyAudio();
    _applySafety();
    _applyEyeRunning();
    await _commit();
    await storage.forgetBackup();
  }
}
