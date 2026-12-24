import 'package:flutter/material.dart';

/// 시안3 색상표 (2026-12-23 부모님 결정): 맑은 파란 하늘 + 원색에 가까운 밝은 파스텔.
/// 누르는 것은 모두 [Raised] 단추 말투(두꺼운 테두리 + 아래 두께), 누르지 않는 정보는 납작하게.
/// 화면과 배경이 모두 이 값을 공유해 스타일을 통일한다.
class Palette {
  Palette._();

  // 글자·아이콘: 짙은 남색 (시안3 ink)
  static const text = Color(0xFF2F3A66);
  static const textSoft = Color(0xFF62709A);

  // 판: 흰 판, 아래로 보이는 얇은 두께(맑은 하늘색), 판 안쪽 칸 바탕
  static const panel = Color(0xFFFFFFFF);
  static const panelEdge = Color(0xFFB5D3F0);
  static const inset = Color(0xFFEAF5FF);

  /// 누르지 않는 흰 판·이름표의 얇은 테두리 (시안3 woodL)
  static const panelLine = Color(0xFF8EBBE6);

  // 부모님 화면의 안내 표시 파랑
  static const info = Color(0xFF3D8BFF);

  // 포인트 색 (시안3: 토마토·머스터드·청록·코발트)
  static const pink = Color(0xFFFF8FA0);
  static const pinkSoft = Color(0xFFFFE3E8);
  static const yellow = Color(0xFFFFD02E);
  static const yellowDeep = Color(0xFFE39A00);
  static const yellowSoft = Color(0xFFFFF4C2);
  static const coin = Color(0xFFFFC629);
  static const coinDeep = Color(0xFFD98F00);
  static const mint = Color(0xFF5EDBB4);
  static const sky = Color(0xFF7CC4FF);
  static const lavender = Color(0xFFC3B2FF);
  static const peach = Color(0xFFFFB27A);

  // 놀이마다 정해진 색 (이름표, 홈의 또 하기 칸)
  static const playNumber = Color(0xFFFF6F61);
  static const playColor = Color(0xFFFFC629);
  static const playShape = Color(0xFF3D8BFF);
  static const playSize = Color(0xFF2DC28F);
  static const playMatch = Color(0xFF9B7BFF);
  static const playHangul = Color(0xFFFF7FBA);
  static const playSum = Color(0xFFFF9A2E);
  static const playClock = Color(0xFF22C3D5);
  static const playMoney = Color(0xFF9BD13B);

  // 배경: 맑은 파란 하늘 (위 진하게 → 아래 연하게), 밝은 풀밭
  static const skyTop = Color(0xFF5DB8F5);
  static const skyMid = Color(0xFF8FD0FA);
  static const skyBottom = Color(0xFFCFEFFF);
  static const grass = Color(0xFF8FDE78);
  static const grassDeep = Color(0xFF6FCF57);

  /// 화면 전체에 까는 파란 하늘 그라데이션
  static const skyGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [skyTop, skyMid, skyBottom],
    stops: [0, .45, 1],
  );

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

/// 입체감 (눌릴 것 같은 버튼: 아래로 두께)
class Depth {
  Depth._();

  /// 버튼·카드 아래 두께 (px). 시안3: 누르는 곳이 분명하게 두껍게.
  static const edge = 7.0;

  /// 작은 칩의 두께
  static const edgeSmall = 3.0;

  /// 눌렸을 때 내려가는 거리 (= 두께에서 1px 남김: 아래 두께가 줄어들며 가라앉는다)
  static const press = edge - 1;

  /// 그림의 진한 면(색종이 두께): 같은 색 계열에서 조금 진한 색
  static Color edgeOf(Color face) {
    final h = HSVColor.fromColor(face);
    return h.withValue(h.value * .86).toColor();
  }

  /// 아래로 보이는 두께 하나 (번지는 그림자는 쓰지 않는다)
  static List<BoxShadow> raised(Color edgeColor, {double depth = edge}) => [
    BoxShadow(color: edgeColor, offset: Offset(0, depth)),
  ];

  /// 작은 칩·겹친 카드 안쪽의 얇은 두께
  static List<BoxShadow> flat(Color edgeColor, {double depth = edgeSmall}) => [
    BoxShadow(color: edgeColor, offset: Offset(0, depth)),
  ];
}

/// 시안3 "볼록 단추" 말투: 밝은 윗면 + 진한 테두리 + 아래 두께(테두리로 감싼 중간 색).
/// 아이가 누르는 것은 모두 이 모양을 쓴다. 눌리면 [Pressable]이 윗면을 두께만큼 내려 보낸다.
class Raised {
  Raised._();

  /// 단추 테두리 두께
  static const line = 3.0;

  /// 단추 아래 두께 색: 윗면보다 진하고 맑은 같은 색 계열 (시안3 edge, 예: #FF9E91 → #F2604F)
  static Color edgeOf(Color face) {
    final h = HSVColor.fromColor(face);
    return h
        .withSaturation((h.saturation * 1.5 + .05).clamp(0.0, 1.0))
        .withValue(h.value * .9)
        .toColor();
  }

  /// 테두리 색: 윗면보다 훨씬 진한 같은 색 계열 (시안3 line, 예: #FF9E91 → #C63C2E)
  static Color lineOf(Color face) {
    final h = HSVColor.fromColor(face);
    return h
        .withSaturation((h.saturation * 1.7 + .1).clamp(0.0, 1.0))
        .withValue(h.value * .72)
        .toColor();
  }

  /// 노란 단추(다시 듣기·쪽 넘기기·주사위)의 테두리 (시안3 #C07F00)
  static const yellowLine = Color(0xFFC07F00);

  /// 흰 단추의 테두리·두께 (맑은 하늘색)
  static const whiteLine = Color(0xFF7FB0E0);
  static const whiteEdge = Color(0xFFCFE3F7);

  /// 아래 두께 그림자: 테두리 색 한 겹 + 그 안쪽 두께 색 한 겹
  static List<BoxShadow> shadows(
    Color edge,
    Color line, {
    double depth = Depth.edge,
    double lineWidth = Raised.line,
  }) => [
    BoxShadow(color: line, offset: Offset(0, depth)),
    BoxShadow(color: edge, offset: Offset(0, depth), spreadRadius: -lineWidth),
  ];

  /// 볼록 단추 바탕. [face]가 흰색이면 하늘색 테두리를 쓴다.
  static BoxDecoration box(
    Color face, {
    double radius = Radii.lg,
    BoxShape shape = BoxShape.rectangle,
    double depth = Depth.edge,
    double lineWidth = Raised.line,
    Color? edge,
    Color? line,
    List<BoxShadow> extra = const [],
  }) {
    final white = face == Colors.white || face == Palette.panel;
    final l = line ?? (white ? whiteLine : lineOf(face));
    final e = edge ?? (white ? whiteEdge : edgeOf(face));
    return BoxDecoration(
      color: face,
      shape: shape,
      borderRadius: shape == BoxShape.circle
          ? null
          : BorderRadius.circular(radius),
      border: Border.all(color: l, width: lineWidth),
      boxShadow: [...extra, ...shadows(e, l, depth: depth, lineWidth: lineWidth)],
    );
  }

  /// 누르지 않는 정보(이름표·코인 판): 흰 판 + 얇은 하늘색 테두리, 두께는 아주 얇게
  static BoxDecoration info({double radius = 100, Color color = Palette.panel}) =>
      BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Palette.panelLine, width: 2.5),
        boxShadow: const [
          BoxShadow(color: Color(0x332C4E78), offset: Offset(0, 3)),
        ],
      );
}
