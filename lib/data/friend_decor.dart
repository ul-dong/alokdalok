import '../character/zodiac.dart';
import '../l10n/phrases.dart';

/// 친구 전용 꾸미기의 두 가지 (2026-12-24 사용자 결정)
enum DecorKind {
  /// 꾸민 모습: 머리·목 소품을 한 친구 그림 한 장 (`assets/chars/<id>_outfit.webp`)
  outfit,

  /// 곁 소품: 친구 발 옆 땅 위에 놓는 물건 (`assets/items/<id>_side.webp`)
  side,
}

/// 친구 전용 꾸미기 하나. 그 친구만 쓸 수 있고, 놀이로 모은 코인으로만 산다.
class FriendDecor {
  const FriendDecor._(this.zodiac, this.kind, this.nameKo);

  final Zodiac zodiac;
  final DecorKind kind;

  /// 한국어 이름 ("꾸민 모습", "치즈" …)
  final String nameKo;

  /// 저장 id: '<친구>_outfit', '<친구>_side'
  String get id => FriendDecors.idOf(zodiac, kind);

  int get price => switch (kind) {
    DecorKind.outfit => FriendDecors.outfitPrice,
    DecorKind.side => FriendDecors.sidePrice,
  };

  /// 지금 언어 이름 (말하기·화면 읽기)
  String get name => Phrases.current.decorName(this);
}

abstract final class FriendDecors {
  /// 꾸민 모습 값 (코인)
  static const int outfitPrice = 60;

  /// 곁 소품 값 (코인)
  static const int sidePrice = 40;

  static const String outfitNameKo = '꾸민 모습';

  /// 곁 소품 이름 (한국어). [Zodiac] 순서.
  static const Map<Zodiac, String> sideNamesKo = {
    Zodiac.rat: '치즈',
    Zodiac.ox: '클로버',
    Zodiac.tiger: '복주머니',
    Zodiac.rabbit: '당근',
    Zodiac.dragon: '여의주',
    Zodiac.snake: '버섯',
    Zodiac.horse: '사과',
    Zodiac.sheep: '털실',
    Zodiac.monkey: '바나나',
    Zodiac.rooster: '마이크',
    Zodiac.dog: '뼈다귀',
    Zodiac.pig: '딸기',
    Zodiac.trex: '쿠키',
    Zodiac.triceratops: '물뿌리개',
    Zodiac.stegosaurus: '화분',
    Zodiac.brachiosaurus: '가방',
    Zodiac.pteranodon: '종이비행기',
    Zodiac.parasaurolophus: '나팔',
    Zodiac.spinosaurus: '물고기',
    Zodiac.iguanodon: '축구공',
    Zodiac.dilophosaurus: '우산',
    Zodiac.velociraptor: '운동화',
    Zodiac.pachycephalosaurus: '블록',
    Zodiac.ankylosaurus: '북',
  };

  static String idOf(Zodiac z, DecorKind k) => '${z.name}_${k.name}';

  static FriendDecor of(Zodiac z, DecorKind k) => FriendDecor._(
    z,
    k,
    k == DecorKind.outfit ? outfitNameKo : sideNamesKo[z]!,
  );

  /// 이 친구의 꾸미기 두 가지 (꾸민 모습, 곁 소품)
  static List<FriendDecor> forFriend(Zodiac z) => [
    for (final k in DecorKind.values) of(z, k),
  ];

  /// 모든 친구의 꾸미기 (48가지)
  static List<FriendDecor> get all => [
    for (final z in Zodiac.values) ...forFriend(z),
  ];

  /// 저장 id로 찾기 (없으면 null)
  static FriendDecor? byId(Object? id) {
    if (id is! String) return null;
    final i = id.lastIndexOf('_');
    if (i <= 0) return null;
    final z = Zodiac.values.where((z) => z.name == id.substring(0, i));
    final k = DecorKind.values.where((k) => k.name == id.substring(i + 1));
    if (z.isEmpty || k.isEmpty) return null;
    return of(z.first, k.first);
  }

  static bool exists(Object? id) => byId(id) != null;
}
