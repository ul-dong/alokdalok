import 'dart:ui';

import '../character/zodiac.dart';
import 'vehicles.dart';

/// 친구 색 바꾸기 (2027-01-02 사용자 결정): 친구의 몸 털·피부만 다른 색으로 칠한다.
/// 눈, 볼, 선, 입, 코, 흰 배, 뿔, 날개 같은 다른 색은 그대로다 (칠하기 층 `assets/chars/*_body.webp`,
/// `tool/make_char_paint.py`). 탈것 색칠처럼 놀이 코인으로만 산다: 친구마다 색깔마다 [FriendColors.price]코인,
/// 원래 색은 공짜. 현금 결제·뽑기 없음.
class FriendColor {
  const FriendColor._(this.id, this.color, this.paintId);

  /// 저장 id ('pink', 'mint' …)
  final String id;

  /// 칠하는 색
  final Color color;

  /// 이름을 빌려 쓰는 탈것 색 (말하기는 탈것 색칠 녹음을 그대로 쓴다: "분홍색으로 칠했어요!")
  final String paintId;

  VehiclePaint get paint => Vehicles.paintById(paintId)!;

  /// 지금 언어 색 이름 ("분홍색" / "Pink")
  String get name => paint.name;

  @override
  String toString() => 'FriendColor($id)';
}

abstract final class FriendColors {
  /// 색 하나 값 (코인, 친구마다 따로 산다). 탈것 색칠과 같다.
  static const int price = Vehicles.paintPrice;

  // 앱 색상표의 파스텔 여섯 색 (시안 '친구_색바꾸기' 그대로). 이름은 가까운 탈것 색 이름.
  static const pink = FriendColor._('pink', Color(0xFFFF8FA0), 'paint_pink');
  static const yellow = FriendColor._(
    'yellow',
    Color(0xFFFFD84D),
    'paint_yellow',
  );
  static const mint = FriendColor._('mint', Color(0xFF5EDBB4), 'paint_green');
  static const sky = FriendColor._('sky', Color(0xFF7CC4FF), 'paint_blue');
  static const purple = FriendColor._(
    'purple',
    Color(0xFFC3B2FF),
    'paint_purple',
  );
  static const peach = FriendColor._(
    'peach',
    Color(0xFFFFB27A),
    'paint_orange',
  );

  static const List<FriendColor> all = [pink, yellow, mint, sky, purple, peach];

  /// 친구마다 고를 수 있는 색. 친구 몸·배·뿔·볏 색과 비슷한 색은 뺐다
  /// (`tool/make_char_paint.py` 의 PICK 과 같게 둔다). 흰 토끼는 온몸이 한 색이 되어 세 가지만,
  /// 프테라노돈·파라사우롤로푸스·딜로포사우루스는 비슷한 색이 많아 세 가지만.
  static const Map<Zodiac, List<FriendColor>> choices = {
    Zodiac.rat: [yellow, mint, sky, purple],
    Zodiac.ox: [pink, mint, sky, purple],
    Zodiac.tiger: [pink, mint, sky, purple],
    Zodiac.rabbit: [yellow, sky, purple],
    Zodiac.dragon: [pink, sky, purple, peach],
    Zodiac.snake: [pink, mint, sky, peach],
    Zodiac.horse: [pink, mint, sky, purple],
    Zodiac.sheep: [pink, mint, sky, purple],
    Zodiac.monkey: [pink, mint, sky, purple],
    Zodiac.rooster: [pink, mint, sky, purple],
    Zodiac.dog: [pink, mint, sky, purple],
    Zodiac.pig: [yellow, mint, sky, purple],
    Zodiac.trex: [pink, sky, purple, peach],
    Zodiac.triceratops: [pink, mint, purple, peach],
    Zodiac.stegosaurus: [yellow, mint, sky, peach],
    Zodiac.brachiosaurus: [pink, mint, sky, purple],
    Zodiac.ankylosaurus: [pink, sky, purple, peach],
    Zodiac.pteranodon: [mint, sky, purple],
    Zodiac.parasaurolophus: [pink, yellow, mint],
    Zodiac.pachycephalosaurus: [pink, mint, sky, purple],
    Zodiac.velociraptor: [pink, mint, sky, purple],
    Zodiac.spinosaurus: [pink, yellow, sky, purple],
    Zodiac.iguanodon: [pink, sky, purple, peach],
    Zodiac.dilophosaurus: [mint, sky, purple],
  };

  /// '원래' 동그라미에 칠하는 친구 본래 몸 색 (그림의 몸 색 가운데 값)
  static const Map<Zodiac, Color> originals = {
    Zodiac.rat: Color(0xFFC4C3CE),
    Zodiac.ox: Color(0xFFF2B25F),
    Zodiac.tiger: Color(0xFFFEA737),
    Zodiac.rabbit: Color(0xFFFEFDFB),
    Zodiac.dragon: Color(0xFF4FC8DF),
    Zodiac.snake: Color(0xFFB88FF0),
    Zodiac.horse: Color(0xFFE38858),
    Zodiac.sheep: Color(0xFFFEF4DA),
    Zodiac.monkey: Color(0xFFC98958),
    Zodiac.rooster: Color(0xFFFFD339),
    Zodiac.dog: Color(0xFFF3C076),
    Zodiac.pig: Color(0xFFFED8DE),
    Zodiac.trex: Color(0xFF5EC95E),
    Zodiac.triceratops: Color(0xFF73C2FD),
    Zodiac.stegosaurus: Color(0xFFB79CF0),
    Zodiac.brachiosaurus: Color(0xFFFED44E),
    Zodiac.ankylosaurus: Color(0xFF8BCAAB),
    Zodiac.pteranodon: Color(0xFFFD8A7F),
    Zodiac.parasaurolophus: Color(0xFF8F9CFD),
    Zodiac.pachycephalosaurus: Color(0xFFE7B876),
    Zodiac.velociraptor: Color(0xFFFE7944),
    Zodiac.spinosaurus: Color(0xFF32C5B6),
    Zodiac.iguanodon: Color(0xFFB6DA5A),
    Zodiac.dilophosaurus: Color(0xFFF480B3),
  };

  static List<FriendColor> forFriend(Zodiac z) => choices[z] ?? const [];

  static FriendColor? byId(Object? id) {
    for (final c in all) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// 이 친구가 고를 수 있는 색인지
  static bool offered(Zodiac z, String colorId) =>
      forFriend(z).any((c) => c.id == colorId);

  /// 산 색을 저장하는 이름: 'pink@tiger'
  static String key(Zodiac z, String colorId) => '$colorId@${z.name}';

  /// 저장 이름이 지금 있는 친구·색인지
  static bool keyValid(Object? key) {
    if (key is! String) return false;
    final i = key.indexOf('@');
    if (i <= 0) return false;
    final z = Zodiac.values.where((z) => z.name == key.substring(i + 1));
    return z.isNotEmpty && offered(z.first, key.substring(0, i));
  }
}
