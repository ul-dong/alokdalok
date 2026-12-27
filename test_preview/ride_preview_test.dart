import 'package:alokdalok/character/zodiac.dart';
import 'package:alokdalok/data/vehicles.dart';
import 'package:alokdalok/vehicle/vehicle_painter.dart';
import 'package:alokdalok/core/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 24친구 × 탈것 7종 (정면으로 앉기). 원형 시트 design_mock/vehicles/gemini/v3/ride_all24_a.png 와 비교용.
/// shots/ride_all24_a.png : 12지신 12 × 7, shots/ride_all24_b.png : 공룡 12 × 7.
/// 칸 위·아래의 작은 빨간 눈금 = 칸 가운데 (탈것 자리 가운데가 여기에 와야 한다).
/// shots/ride_big_<탈것>.png : 호랑이·티라노를 크게.
const _order = [
  VehicleKind.balloon,
  VehicleKind.train,
  VehicleKind.car,
  VehicleKind.motorcycle,
  VehicleKind.firetruck,
  VehicleKind.rocket,
  VehicleKind.airplane,
];

class _Sky extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & s,
      const Radius.circular(14),
    );
    c.drawRRect(
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF7CC6F7), Color(0xFFD4F0FF)],
        ).createShader(Offset.zero & s),
    );
    c.drawRect(
      Rect.fromLTWH(0, s.height - 16, s.width, 16),
      Paint()..color = const Color(0xFF8FDC74),
    );
    final tick = Paint()
      ..color = const Color(0xCCE62828)
      ..strokeWidth = 2;
    c.drawLine(Offset(s.width / 2, 0), Offset(s.width / 2, 8), tick);
    c.drawLine(
      Offset(s.width / 2, s.height - 8),
      Offset(s.width / 2, s.height),
      tick,
    );
  }

  @override
  bool shouldRepaint(_Sky old) => false;
}

Widget _card(Vehicle v, Zodiac z, double w, double h) => Padding(
  padding: const EdgeInsets.all(3),
  child: CustomPaint(
    painter: _Sky(),
    child: SizedBox(
      width: w,
      height: h,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
        child: CustomPaint(
          painter: VehiclePainter(vehicle: v, stickers: const [], zodiac: z),
        ),
      ),
    ),
  ),
);

void main() {
  for (final (name, friends) in [
    ('a', Zodiac.values.sublist(0, 12)),
    ('b', Zodiac.values.sublist(12)),
  ]) {
    testWidgets('ride all24 $name', (t) async {
      const w = 170.0, h = 170.0;
      t.view.physicalSize = const Size(7 * (w + 6), 12 * (h + 6));
      t.view.devicePixelRatio = 1;
      final vs = [
        for (final k in _order) Vehicles.all.firstWhere((v) => v.kind == k),
      ];
      await t.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: RepaintBoundary(
            child: Container(
              color: const Color(0xFFEEF6FD),
              child: Column(
                children: [
                  for (final z in friends)
                    Row(children: [for (final v in vs) _card(v, z, w, h)]),
                ],
              ),
            ),
          ),
        ),
      );
      await expectLater(
        find.byType(RepaintBoundary).first,
        matchesGoldenFile('shots/ride_all24_$name.png'),
      );
    });
  }

  // 크게 보기: 호랑이, 티라노를 600 x 400으로
  for (final v in Vehicles.all) {
    testWidgets('ride big ${v.id}', (t) async {
      t.view.physicalSize = const Size(1212, 412);
      t.view.devicePixelRatio = 1;
      await t.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: RepaintBoundary(
            child: Container(
              color: const Color(0xFFEEF6FD),
              child: Row(
                children: [
                  for (final z in [Zodiac.tiger, Zodiac.trex])
                    _card(v, z, 600, 400),
                ],
              ),
            ),
          ),
        ),
      );
      await expectLater(
        find.byType(RepaintBoundary).first,
        matchesGoldenFile('shots/ride_big_${v.id}.png'),
      );
    });
  }
}
