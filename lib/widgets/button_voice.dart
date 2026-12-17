import '../l10n/l10n.dart';

/// 글자를 못 읽는 아이를 위한 버튼 이름: 꾹 누르면([LongPress.sayName]) 이 말을 한다.
///
/// 아이 화면의 버튼 이름표(semanticLabel)로 찾는다. 그림만으로 뜻이 분명하거나(화살표),
/// 부모님만 쓰는 버튼, 누르면 바로 답이 되는 놀이 보기는 넣지 않는다.
/// 되도록 이미 있는 녹음을 다시 쓴다.
abstract final class ButtonVoice {
  static Map<String, String>? _map;
  static AppLocalizations? _for;

  /// [label] 버튼을 꾹 눌렀을 때 할 말 (없으면 null)
  static String? of(String? label) {
    if (label == null) return null;
    final l = L10n.current;
    if (!identical(l, _for)) {
      _for = l;
      _map = _build(l);
    }
    return _map![label];
  }

  /// 새로 녹음한 버튼 이름 (그대로 말한다)
  static List<String> names(AppLocalizations l) => [
    l.home_replay,
    l.game_nextStage,
    l.game_pause,
    l.game_resume,
    l.common_yes,
    l.common_no,
    l.shop_putOn,
    l.shop_takeOff,
    l.shop_vehicles,
    l.character_getOff,
    l.character_decorate,
    l.garage_stickers,
    l.garage_paints,
    l.garage_paint,
    l.garage_eraser,
    l.nickname_ok,
    l.nickname_dice,
  ];

  static Map<String, String> _build(AppLocalizations l) => {
    for (final n in names(l)) n: n,
    l.common_home: l.common_home,
    l.common_back: l.common_back,
    l.stage_toPlayground: l.common_back,
    l.home_playground: l.playground_greetingSay,
    l.home_character: l.home_character,
    l.home_shop: l.home_shop,
    l.character_goShop: l.home_shop,
    l.character_ride: l.character_goSay,
    l.character_rideButton: l.character_goSay,
    l.character_decorateRide: l.character_decorate,
    l.character_resetOutfit: l.shop_takeOff,
    l.character_changeFriend: l.zodiac_askSay,
    l.settings_changeNickname: l.nickname_askSay,
    l.zodiac_choose: l.nickname_ok,
    l.shop_lockedHint: l.gate_callParentSay,
  };
}
