import 'dart:math';
import 'dart:ui';

/// 칠하기 층을 [color]로 칠하는 색 행렬 (탈것 색칠, 친구 색 바꾸기). 층의 R = A/2, G = (B+1)/2 일 때
/// 결과 = A * color + B * max(color) (밝기·채도 비율을 지켜 그늘·반짝임이 남는다).
/// 층은 `tool/make_vehicle_assets.py`, `tool/make_char_paint.py`가 만든다.
List<double> paintMatrix(Color color) {
  final r = color.r, g = color.g, b = color.b;
  final tv = max(r, max(g, b));
  return [
    2 * r, 2 * tv, 0, 0, -255 * tv, //
    2 * g, 2 * tv, 0, 0, -255 * tv, //
    2 * b, 2 * tv, 0, 0, -255 * tv, //
    0, 0, 0, 1, 0, //
  ];
}
