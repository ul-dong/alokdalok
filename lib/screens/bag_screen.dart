import 'package:flutter/material.dart';

import '../core/palette.dart';
import '../data/vehicles.dart';
import '../games/common/scene_game.dart';
import '../l10n/l10n.dart';
import '../vehicle/vehicle_painter.dart';
import '../widgets/common.dart';
import '../theme/app_widgets.dart';

/// 내 가방 (가로): 왼쪽에 모은 코인·별, 오른쪽에 가진 탈것.
/// (옷은 옷 상점과 함께 닫아서 보이지 않는다: `kWearablesOpen`)
class BagScreen extends StatelessWidget {
  const BagScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final mine = Vehicles.all.where((v) => state.ownsVehicle(v.id)).toList();
    return LandscapePage(
      background: const SceneBackground(groundLevel: .92),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Column(
              children: [
                Row(
                  children: [
                    AppIconButton(
                      icon: Icons.home_rounded,
                      label: context.l10n.common_home,
                      size: 60,
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FitBox(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          context.l10n.bag_title,
                          style: const TextStyle(
                            fontSize: TextSizes.heading,
                            color: Palette.text,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: _Stat(
                    icon: const CoinIcon(size: 52),
                    value: state.coins,
                    label: context.l10n.common_coins,
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: _Stat(
                    icon: const StarIcon(size: 50),
                    value: state.stars,
                    label: context.l10n.common_stars,
                  ),
                ),
                const SizedBox(height: 6),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            flex: 7,
            child: AppCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.backpack_rounded,
                        color: Palette.pink,
                        size: 28,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${mine.length} / ${Vehicles.all.length}',
                        style: const TextStyle(
                          fontSize: TextSizes.label,
                          color: Palette.text,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: mine.isEmpty
                        ? Center(
                            child: Text(
                              context.l10n.bag_empty,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: TextSizes.label,
                                color: Palette.textSoft,
                              ),
                            ),
                          )
                        : GridView.builder(
                            gridDelegate:
                                const SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: 104,
                                  mainAxisSpacing: 10,
                                  crossAxisSpacing: 10,
                                ),
                            itemCount: mine.length,
                            itemBuilder: (_, i) => Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              padding: const EdgeInsets.all(4),
                              child: CustomPaint(
                                size: Size.infinite,
                                painter: VehiclePainter(
                                  vehicle: mine[i],
                                  paint: state.paintOf(mine[i].id),
                                  stickers: state.stickersOf(mine[i].id),
                                ),
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.value, required this.label});
  final Widget icon;
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$label $value',
    child: AppCard(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      child: Center(
        child: FitBox(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              icon,
              const SizedBox(width: 10),
              Text(
                '$value',
                style: const TextStyle(fontSize: 40, color: Palette.text),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
