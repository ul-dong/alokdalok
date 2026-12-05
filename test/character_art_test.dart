import 'dart:ui' as ui;

import 'package:alokdalok/character/animal_painter.dart';
import 'package:alokdalok/character/zodiac.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 캐릭터 그림체 (2026-12): 한 덩어리 외곽선·머리 음영·목·귀뿌리
void main() {
  test('테두리는 그 부위 색을 진하게 한 색 (검정이 아니다)', () {
    for (final z in Zodiac.values) {
      final fur = z.look.fur;
      final edge = AnimalPainter.edgeOf(fur);
      expect(edge.computeLuminance(), lessThan(fur.computeLuminance()));
      expect(edge.computeLuminance(), greaterThan(.03), reason: z.name);
    }
  });

  test('목은 머리 아래에 숨고 어깨 폭을 넘지 않는다', () {
    final b = AnimalPainter.neckPath.getBounds();
    final head = AnimalPainter.headPath().getBounds();
    expect(b.left, greaterThanOrEqualTo(head.left));
    expect(b.right, lessThanOrEqualTo(head.right));
    expect(b.top, lessThan(head.bottom));
    expect(b.bottom, lessThan(AnimalPainter.torso.top + 20));
  });

  test('24마리 모두 정면·옆·걷기·탈것 모습으로 그려진다', () {
    for (final z in Zodiac.values) {
      for (final (sideways, walking, legs) in const [
        (false, false, true),
        (true, false, true),
        (true, true, true),
        (true, false, false),
      ]) {
        for (final mood in CharMood.values) {
          final rec = ui.PictureRecorder();
          AnimalPainter(
            zodiac: z,
            items: const {},
            mood: mood,
            sideways: sideways,
            walking: walking,
            drawLegs: legs,
            drawArms: legs,
            phase: .5,
          ).paint(Canvas(rec), AnimalPainter.design);
          rec.endRecording().dispose();
        }
      }
    }
  });
}
