import '../../data/pic_kinds.dart';
import 'korean_phrases.dart';

/// 한글 놀이의 글자: 낱자가 아니라 소리 나는 글자와 그 글자로 시작하는 그림.
/// 한국어에서만 하는 놀이라 문장도 여기서 만든다 (모두 녹음이 있다).
enum HangulLetter {
  ga('가', '가방', PicKind.bag),
  na('나', '나비', PicKind.butterfly),
  da('다', '다람쥐', PicKind.squirrel),
  ra('라', '라면', PicKind.noodles),
  ma('마', '마이크', PicKind.mic),
  ba('바', '바나나', PicKind.banana),
  sa('사', '사과', PicKind.apple),
  a('아', '아이스크림', PicKind.iceCream),
  ja('자', '자동차', PicKind.car),

  /// "차"로 시작하는 쉬운 그림 낱말이 없어서 같은 글자 찾기에만 나온다
  cha('차', null, null),
  ka('카', '카메라', PicKind.camera),
  ta('타', '타이어', PicKind.tire),
  pa('파', '파인애플', PicKind.pineapple),
  ha('하', '하트', PicKind.heart);

  const HangulLetter(this.text, this.word, this.pic);

  final String text;
  final String? word;
  final PicKind? pic;

  /// 가!
  String get say => '$text!';

  /// 가방!
  String get sayWord => '$word!';

  /// 가방 할 때 가! (한 글자만 말하면 뭉개지기 쉬워 낱말과 함께 말한다)
  String get asIn => '${word ?? '기차'} 할 때 $text!';

  /// 글자만 들려도 또렷한지 (아니면 보기를 하나씩 읽는 첫 글자 찾기에 내지 않는다)
  bool get clearAlone => this != ba && this != ha && this != cha;

  /// 가방 할 때 가를 찾아볼까요?
  String get findHeard => '$word 할 때 $text를 찾아볼까요?';

  /// 가방은 무슨 글자로 시작할까요?
  String get askFirst => '${KoreanPhrases.topic(word!)} 무슨 글자로 시작할까요?';

  static const findSame = '똑같은 글자를 찾아볼까요?';
  static const findSameAgain = '똑같은 글자를 다시 찾아볼까요?';

  /// 문제 글에는 답 글자를 쓰지 않는다 (글자를 맞춰 보고 고르지 않게)
  static const titleHeard = '들은 글자를 찾아볼까요?';
  static const titleFirst = '무슨 글자로 시작할까요?';
  static const findAgain = '다시 찾아볼까요?';
  static const praise = '정말 잘했어요!';

  /// 놀이터·홈 그림에 쓰는 글자
  static const sampler = [ga, na, da];

  /// 녹음할 문장 전부
  static List<String> voiceLines() => [
    findSame,
    findSameAgain,
    for (final l in values) ...[
      l.say,
      l.asIn,
      if (l.word != null) ...[l.sayWord, l.findHeard, l.askFirst],
    ],
  ];
}
