import 'package:alokdalok/character/zodiac.dart';
import 'package:alokdalok/data/vehicles.dart';
import 'package:alokdalok/vehicle/vehicle_art.dart';
import 'package:alokdalok/vehicle/vehicle_painter.dart';
import 'package:alokdalok/core/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 스티커 자리 상자 안 비율 (u, v)에 가장 가까운 놓을 수 있는 곳
PlacedSticker at(VehicleKind k, StickerKind s, int color, double u, double v) {
  final spec = VehicleArt.spec(k);
  final a = spec.stickerAreaRect;
  final p = spec.toRatio(
    spec.snap(Offset(a.left + a.width * u, a.top + a.height * v)),
  );
  return PlacedSticker(kind: s, color: color, x: p.dx, y: p.dy);
}

List<PlacedSticker> stickers(VehicleKind k) => [
  at(k, StickerKind.star, 0xFFFFCC00, .15, .5),
  at(k, StickerKind.heart, 0xFFFF4F9A, .85, .5),
  at(k, StickerKind.flower, 0xFF1E6FE0, .5, .2),
  at(k, StickerKind.paw, 0xFFE8352B, .5, .9),
];

/// 첫 줄: 기본 색·친구 없음·스티커 4장 / 둘째 줄: 다른 색 + 친구 / 셋째 줄: 또 다른 색 + 스티커 + 친구
void main() {
  testWidgets('preview', (t) async {
    t.view.physicalSize = const Size(1400, 660);
    t.view.devicePixelRatio = 1;
    Widget cell(Vehicle v, {VehiclePaint? paint, Zodiac? z, bool st = false}) =>
        Container(
          width: 200,
          height: 220,
          margin: const EdgeInsets.all(0),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0x22000000)),
          ),
          child: CustomPaint(
            painter: VehiclePainter(
              vehicle: v,
              paint: paint,
              zodiac: z,
              stickers: st ? stickers(v.kind) : const [],
            ),
          ),
        );
    await t.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: RepaintBoundary(
          child: Container(
            color: const Color(0xFFE6F4FC),
            child: Wrap(
              children: [
                for (final v in Vehicles.all) cell(v, st: true),
                for (final (i, v) in Vehicles.all.indexed)
                  cell(
                    v,
                    paint: Vehicles.paints[(i + 4) % 9],
                    z: Zodiac.values[(i * 5) % 24],
                  ),
                for (final (i, v) in Vehicles.all.indexed)
                  cell(
                    v,
                    paint: Vehicles.paints[(i + 1) % 9],
                    z: Zodiac.values[(i * 7 + 3) % 24],
                    st: true,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await expectLater(
      find.byType(RepaintBoundary).first,
      matchesGoldenFile('shots/vehicle.png'),
    );
  });
}
