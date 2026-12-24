// 자동 생성: tool/make_char_assets.py decor — 손으로 고치지 말고 스크립트를 다시 돌린다.
// ignore_for_file: lines_longer_than_80_chars

import 'dart:ui';

import 'zodiac.dart';

/// 친구마다 꾸미기 그림 자리. 모두 맨몸 그림(`assets/chars/<id>.webp`, 높이 768) px 좌표.
class FriendDecorSpec {
  const FriendDecorSpec({
    required this.bareWidth,
    required this.outfit,
    required this.side,
  });

  /// 맨몸 그림 폭 (px, 높이는 768)
  final double bareWidth;

  /// 꾸민 모습 그림(`<id>_outfit.webp`, 여백 포함)을 그리는 자리
  final Rect outfit;

  /// 곁 소품 그림(`assets/items/<id>_side.webp`)을 그리는 자리 (발 왼쪽 땅 위)
  final Rect side;
}

const Map<Zodiac, FriendDecorSpec> friendDecorSpecs = {
  Zodiac.rat: FriendDecorSpec(
    bareWidth: 661,
    outfit: Rect.fromLTWH(0.0, 2.0, 661.0, 766.0),
    side: Rect.fromLTWH(-65.2, 517.4, 249.2, 237.1),
  ),
  Zodiac.ox: FriendDecorSpec(
    bareWidth: 652,
    outfit: Rect.fromLTWH(-3.1, -1.0, 658.0, 769.0),
    side: Rect.fromLTWH(-7.0, 517.1, 203.0, 236.6),
  ),
  Zodiac.tiger: FriendDecorSpec(
    bareWidth: 509,
    outfit: Rect.fromLTWH(-3.1, -112.0, 516.0, 880.0),
    side: Rect.fromLTWH(-80.3, 517.1, 202.3, 236.6),
  ),
  Zodiac.rabbit: FriendDecorSpec(
    bareWidth: 405,
    outfit: Rect.fromLTWH(0.0, -1.0, 406.0, 769.0),
    side: Rect.fromLTWH(-72.8, 517.6, 177.0, 236.8),
  ),
  Zodiac.dragon: FriendDecorSpec(
    bareWidth: 641,
    outfit: Rect.fromLTWH(0.0, 0.0, 641.0, 768.0),
    side: Rect.fromLTWH(-53.0, 517.1, 220.9, 236.6),
  ),
  Zodiac.snake: FriendDecorSpec(
    bareWidth: 634,
    outfit: Rect.fromLTWH(0.0, -35.0, 637.0, 803.0),
    side: Rect.fromLTWH(-128.2, 516.5, 212.0, 236.3),
  ),
  Zodiac.horse: FriendDecorSpec(
    bareWidth: 705,
    outfit: Rect.fromLTWH(0.0, -25.0, 705.0, 793.0),
    side: Rect.fromLTWH(-10.1, 517.1, 202.2, 236.6),
  ),
  Zodiac.sheep: FriendDecorSpec(
    bareWidth: 660,
    outfit: Rect.fromLTWH(0.0, 1.0, 660.0, 767.0),
    side: Rect.fromLTWH(2.8, 517.1, 234.6, 236.6),
  ),
  Zodiac.monkey: FriendDecorSpec(
    bareWidth: 650,
    outfit: Rect.fromLTWH(0.0, -77.0, 650.0, 845.0),
    side: Rect.fromLTWH(-54.4, 516.8, 244.6, 236.8),
  ),
  Zodiac.rooster: FriendDecorSpec(
    bareWidth: 543,
    outfit: Rect.fromLTWH(0.0, -8.0, 543.0, 776.0),
    side: Rect.fromLTWH(-117.6, 517.1, 184.2, 236.6),
  ),
  Zodiac.dog: FriendDecorSpec(
    bareWidth: 661,
    outfit: Rect.fromLTWH(0.0, -105.0, 661.0, 873.0),
    side: Rect.fromLTWH(-19.2, 517.1, 237.5, 236.6),
  ),
  Zodiac.pig: FriendDecorSpec(
    bareWidth: 556,
    outfit: Rect.fromLTWH(0.0, -24.0, 553.0, 792.0),
    side: Rect.fromLTWH(-3.9, 517.1, 185.9, 236.6),
  ),
  Zodiac.trex: FriendDecorSpec(
    bareWidth: 789,
    outfit: Rect.fromLTWH(0.0, -115.0, 789.0, 883.0),
    side: Rect.fromLTWH(-38.8, 517.6, 236.8, 236.8),
  ),
  Zodiac.triceratops: FriendDecorSpec(
    bareWidth: 738,
    outfit: Rect.fromLTWH(-3.1, 0.0, 745.0, 768.0),
    side: Rect.fromLTWH(-98.8, 517.1, 287.8, 236.6),
  ),
  Zodiac.stegosaurus: FriendDecorSpec(
    bareWidth: 1178,
    outfit: Rect.fromLTWH(0.0, 3.0, 1178.0, 765.0),
    side: Rect.fromLTWH(477.4, 526.5, 118.4, 236.0),
  ),
  Zodiac.brachiosaurus: FriendDecorSpec(
    bareWidth: 741,
    outfit: Rect.fromLTWH(0.0, -92.0, 741.0, 860.0),
    side: Rect.fromLTWH(-36.7, 517.1, 216.4, 236.6),
  ),
  Zodiac.ankylosaurus: FriendDecorSpec(
    bareWidth: 1380,
    outfit: Rect.fromLTWH(3.3, 4.0, 1373.0, 764.0),
    side: Rect.fromLTWH(692.8, 526.9, 222.2, 235.7),
  ),
  Zodiac.pteranodon: FriendDecorSpec(
    bareWidth: 802,
    outfit: Rect.fromLTWH(-3.1, 3.0, 806.0, 765.0),
    side: Rect.fromLTWH(-194.8, 517.9, 260.0, 236.6),
  ),
  Zodiac.parasaurolophus: FriendDecorSpec(
    bareWidth: 721,
    outfit: Rect.fromLTWH(3.1, 2.0, 718.0, 766.0),
    side: Rect.fromLTWH(-112.5, 516.8, 266.5, 236.1),
  ),
  Zodiac.pachycephalosaurus: FriendDecorSpec(
    bareWidth: 716,
    outfit: Rect.fromLTWH(0.0, -61.0, 716.0, 829.0),
    side: Rect.fromLTWH(7.5, 517.6, 196.8, 236.8),
  ),
  Zodiac.velociraptor: FriendDecorSpec(
    bareWidth: 862,
    outfit: Rect.fromLTWH(-3.2, -7.0, 870.0, 775.0),
    side: Rect.fromLTWH(-88.5, 517.1, 303.8, 236.6),
  ),
  Zodiac.spinosaurus: FriendDecorSpec(
    bareWidth: 927,
    outfit: Rect.fromLTWH(0.0, -97.0, 922.0, 865.0),
    side: Rect.fromLTWH(-34.6, 517.1, 298.9, 236.6),
  ),
  Zodiac.iguanodon: FriendDecorSpec(
    bareWidth: 782,
    outfit: Rect.fromLTWH(-3.1, -2.0, 786.0, 770.0),
    side: Rect.fromLTWH(-14.0, 516.3, 235.3, 237.3),
  ),
  Zodiac.dilophosaurus: FriendDecorSpec(
    bareWidth: 785,
    outfit: Rect.fromLTWH(0.0, -78.0, 785.0, 846.0),
    side: Rect.fromLTWH(18.5, 517.9, 231.0, 238.1),
  ),
};
