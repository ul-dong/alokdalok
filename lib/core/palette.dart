import 'package:flutter/material.dart';

/// "색종이 놀이터" 색상표: 색종이를 오려 겹친 평평한 면.
/// 화면과 배경이 모두 이 값을 공유해 스타일을 통일한다. 외곽선은 쓰지 않는다.
class Palette {
  Palette._();

  // 글자·아이콘: 짙은 남보라
  static const text = Color(0xFF33305A);
  static const textSoft = Color(0xFF6A6890);

  // 판: 흰 종이, 아래로 살짝 보이는 두께, 판 안쪽 칸 바탕
  static const panel = Color(0xFFFFFFFF);
  static const panelEdge = Color(0xFFC3D6EC);
  static const inset = Color(0xFFE9F3FD);

  // 부모님 화면의 안내 표시 파랑
  static const info = Color(0xFF3F86D6);

  // 포인트 색
  static const pink = Color(0xFFF58FB0);
  static const pinkSoft = Color(0xFFFCE1E8);
  static const yellow = Color(0xFFFFD04A);
  static const yellowDeep = Color(0xFFE3AC28);
  static const yellowSoft = Color(0xFFFFF2C2);
  static const coin = Color(0xFFF2B33D);
  static const coinDeep = Color(0xFFC98A1E);
  static const mint = Color(0xFF6FCFA6);
  static const sky = Color(0xFF86C5F4);
  static const lavender = Color(0xFFC6B5E8);
  static const peach = Color(0xFFFFB98A);

  // 놀이마다 정해진 색 (이름표, 홈의 또 하기 칸)
  static const playNumber = Color(0xFFFF7A6B);
  static const playColor = Color(0xFFFFC93C);
  static const playShape = Color(0xFF4DA3FF);
  static const playSize = Color(0xFF3DBE8B);
  static const playMatch = Color(0xFF9B7BFF);
  static const playHangul = Color(0xFFF985BC);
  static const playSum = Color(0xFFFF9D42);
  static const playClock = Color(0xFF38C6DC);
  static const playMoney = Color(0xFFA8D04B);

  // 배경
  static const skyTop = Color(0xFFBFE4FB);
  static const skyBottom = Color(0xFFD3EDFC);
  static const grass = Color(0xFFA9DD8B);
  static const grassDeep = Color(0xFF8CCB70);

  // 고양이 캐릭터
  static const catFur = Color(0xFFF6B26B);
  static const catStripe = Color(0xFFE08C45);
  static const catBelly = Color(0xFFFFF4DF);
  static const catCheek = Color(0xFFF7A3B5);
  static const catEye = Color(0xFF3E2A20);
}

// ───────────────────────── 디자인 토큰 ─────────────────────────
// 화면마다 제각각이던 모서리·간격·글자 크기·그림자를 여기 한 곳에서 정한다.
// 새 화면을 만들 때는 숫자를 직접 쓰지 말고 이 값을 쓴다.

/// 모서리 반경
class Radii {
  Radii._();

  /// 작은 칩·배지 안쪽
  static const sm = 14.0;

  /// 작은 카드·이름표·입력칸
  static const md = 20.0;

  /// 보통 카드 (놀이 보기, 상점 칸)
  static const lg = 24.0;

  /// 큰 패널 (문제 카드, 메뉴 타일)
  static const xl = 30.0;
}

/// 간격 (4의 배수)
class Gaps {
  Gaps._();

  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
}

/// 글자 크기 단계 (Jua 한 가지 굵기라 크기로만 위계를 만든다)
class TextSizes {
  TextSizes._();

  /// 부모님용 작은 설명
  static const caption = 14.0;

  /// 보조 설명
  static const small = 16.0;

  /// 본문·작은 버튼
  static const body = 18.0;

  /// 버튼 글자
  static const button = 20.0;

  /// 큰 버튼·카드 이름
  static const label = 22.0;

  /// 화면 제목 (작은 화면)
  static const title = 24.0;

  /// 화면 제목·질문
  static const heading = 28.0;

  /// 코인·별 숫자
  static const number = 30.0;

  /// 축하 문구
  static const hero = 36.0;
}

/// 입체감 (눌릴 것 같은 버튼: 아래로 종이 두께)
class Depth {
  Depth._();

  /// 버튼·카드 아래 두께 (px)
  static const edge = 4.0;

  /// 작은 칩의 두께
  static const edgeSmall = 3.0;

  /// 눌렸을 때 내려가는 거리
  static const press = 3.0;

  /// 두께 색: 같은 색 계열에서 조금 진한 색
  static Color edgeOf(Color face) {
    final h = HSVColor.fromColor(face);
    return h.withValue(h.value * .86).toColor();
  }

  /// 아래로 보이는 종이 두께 하나 (번지는 그림자는 쓰지 않는다)
  static List<BoxShadow> raised(Color edgeColor, {double depth = edge}) => [
    BoxShadow(color: edgeColor, offset: Offset(0, depth)),
  ];

  /// 작은 칩·겹친 카드 안쪽의 얇은 두께
  static List<BoxShadow> flat(Color edgeColor, {double depth = edgeSmall}) => [
    BoxShadow(color: edgeColor, offset: Offset(0, depth)),
  ];
}
