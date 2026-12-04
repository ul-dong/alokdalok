import 'package:flutter/material.dart';

import '../widgets/screen_fit.dart';
import 'palette.dart';

/// 주아체에 없는 글자(₩ 등 돈 단위)만 대신 그릴 시스템 글꼴
const currencyFonts = [
  'Roboto',
  'Apple SD Gothic Neo',
  'Noto Sans KR',
  'Malgun Gothic',
  'sans-serif',
];

/// 앱 전체 테마. 앱과 미리보기·테스트가 같은 모습이 되도록 한 곳에서 만든다.
ThemeData buildAppTheme() => ThemeData(
  useMaterial3: true,
  fontFamily: 'Jua',
  scaffoldBackgroundColor: Palette.skyBottom,
  // 화면 전환은 짧은 페이드 (눈이 피로한 미끄러짐·번쩍임 없이)
  pageTransitionsTheme: fadePageTransitions,
  colorScheme: ColorScheme.fromSeed(
    seedColor: Palette.pink,
    surface: Palette.panel,
    onSurface: Palette.text,
    onSurfaceVariant: Palette.textSoft,
  ),
  textTheme: const TextTheme().apply(
    bodyColor: Palette.text,
    displayColor: Palette.text,
  ),
);
