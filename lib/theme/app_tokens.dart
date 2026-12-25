import 'package:flutter/material.dart';

/// 디자인 토큰 (2026-12-25 사용자 결정: 디자인 일관성 정리).
/// 화면은 색·모서리·그림자·테두리·글자 크기를 숫자로 직접 쓰지 않고 여기 값만 쓴다.
/// 공통 위젯([AppIconButton], [AppCard], [AppPillButton], [SpeechBubble], [QuestionCard],
/// [ProgressTrack])은 `app_widgets.dart`에 있다.
///
/// 규칙
/// - 바탕은 하늘·눈·풀 세 색. 놀이별 색은 아이콘 그림 안에서만 쓰고 버튼·카드 바탕에는 쓰지 않는다.
/// - 누르는 것은 흰 바탕(또는 가장 중요한 하나만 강조색) + 테두리 1종 + 아래로 단색 그림자 1종.
/// - 그림(놀이 아이콘·물건)은 친구 그림과 같은 갈색 외곽선 + 한 방향 음영 한 단계 + 하이라이트 한 점.
abstract final class AppColors {
  // 바탕 3색
  static const sky = Color(0xFF8FD0FA);
  static const snow = Color(0xFFF2F8FF);
  static const grass = Color(0xFF8FDE78);

  /// 글자·아이콘 (진한 남색 하나)
  static const ink = Color(0xFF2F3A66);

  /// 흐린 글자 (보조 설명). 같은 남색을 옅게.
  static const inkSoft = Color(0xFF62709A);

  /// 강조색 하나 (주요 버튼: 이어서 하기 재생, 다시 듣기, 쪽 넘기기, 상점 가기)
  static const accent = Color(0xFFFFD02E);

  /// 강조색 버튼의 테두리·그림자 (강조색의 진한 면)
  static const accentLine = Color(0xFFC88A00);

  /// 카드·버튼 바탕
  static const card = Color(0xFFFFFFFF);

  /// 카드·버튼 테두리와 그림자 (한 색)
  static const cardLine = Color(0xFF94BCE6);

  /// 카드 안 그림 칸의 아주 연한 바탕
  static const artTint = Color(0xFFEEF6FF);

  /// 그림 외곽선: 친구 그림(assets/chars)의 선 색 (호랑이 그림에서 뽑은 따뜻한 갈색)
  static const outline = Color(0xFF5A2A16);
}

/// 모서리 반경 2단계
abstract final class AppRadius {
  /// 작은 칩·이름표·가격표
  static const chip = 16.0;

  /// 큰 카드·보기 칸·말풍선
  static const card = 28.0;
}

/// 테두리 1종
abstract final class AppBorder {
  static const width = 3.0;
  static const side = BorderSide(color: AppColors.cardLine, width: width);
}

/// 그림자 1종: 아래로 5px 단색 (번지는 그림자 없음)
abstract final class AppShadow {
  static const depth = 5.0;

  static List<BoxShadow> of(Color color) => [
    BoxShadow(color: color, offset: const Offset(0, depth)),
  ];

  static const card = [
    BoxShadow(color: AppColors.cardLine, offset: Offset(0, depth)),
  ];
}

/// 글자 크기 4단계. 아이가 보는 화면에서는 [caption]도 18px 이상.
abstract final class AppText {
  static const title = 28.0;
  static const button = 22.0;
  static const body = 20.0;
  static const caption = 18.0;

  /// 부모님 화면 전용 작은 설명 (아이 화면에는 쓰지 않는다)
  static const parentCaption = 14.0;
}

/// 그림(CustomPainter) 규칙: 갈색 외곽선 + 한 방향(오른쪽 아래) 음영 한 단계 + 하이라이트 한 점
abstract final class AppArt {
  static const outline = AppColors.outline;

  /// 100칸 좌표 그림의 외곽선 두께 (100칸이 약 110px일 때 친구 그림 선과 같은 굵기)
  static const outlineWidth = 2.6;

  /// 음영: 같은 색을 이만큼 어둡게
  static const shade = .16;

  /// 음영이 들어오는 방향 (오른쪽 아래에서 안쪽으로 비친 만큼)
  static const shadeOffset = Offset(-4, -5);

  /// 하이라이트 점 색
  static const highlight = Color(0xD9FFFFFF);

  /// 음영 색
  static Color shadeOf(Color c) =>
      Color.lerp(c, const Color(0xFF3A1A0A), shade)!;
}
