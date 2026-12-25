import 'dart:math';

import 'package:flutter/material.dart';

import '../core/palette.dart';
import '../data/game_objects.dart';
import '../data/stages.dart';
import '../games/common/journey_trail.dart';
import '../games/common/object_art.dart';
import '../games/common/scene_game.dart';
import '../games/game_entry.dart';
import '../l10n/l10n.dart';
import '../l10n/phrases.dart';
import '../services/game_state.dart';
import '../widgets/big_lock.dart';
import '../widgets/common.dart';
import '../widgets/paged_grid.dart';
import '../widgets/season_icon.dart';
import 'unlock_screen.dart';
import '../theme/app_widgets.dart';

export '../widgets/big_lock.dart' show BigLock;

/// 단계 고르기. 카드는 화면에 맞춰 크기를 고르고, 다 안 들어가면 큰 화살표로 한 쪽씩 넘긴다
/// (옆으로 밀기 없음). 글자 없이도 고를 수 있게 카드마다 그 단계의 문제 그림과 계절 아이콘을 그리고,
/// 아래에는 깬 단계만큼 내 친구가 골인 지점으로 나아가는 길이 있다.
/// 잠긴 단계를 누르면 카드가 흔들리며 "앞 단계를 먼저 놀아 볼까요?"라고 말한다.
/// 1회 해금이 있어야 하는 단계(결제 기능이 켜졌을 때만)도 같은 자물쇠 그림만 보이고(가격·배지 없음),
/// 누르면 놀이를 시작하지 않고 부모 확인 → 부모용 결제 화면으로 간다.
class StagePicker extends StatefulWidget {
  const StagePicker({super.key, required this.game});

  final GameKind game;

  static String get lockedLine => L10n.current.stage_lockedSay;

  /// 카드 가장 좁은 폭 (좁으면 한 쪽에 카드를 덜 넣고 화살표로 넘긴다)
  static const minCardWidth = 120.0;

  /// 아래 골인 길 높이: 화면 높이의 약 17% (15~20%)
  /// 잠긴 단계 그림을 회색으로 바꾸는 필터
  static const lockedFilter = ColorFilter.matrix([
    0.33, 0.33, 0.33, 0, 20, //
    0.33, 0.33, 0.33, 0, 20, //
    0.33, 0.33, 0.33, 0, 20, //
    0, 0, 0, 1, 0, //
  ]);

  static double trailHeight(double screenHeight) =>
      (screenHeight * .17).clamp(50.0, 140.0);

  @override
  State<StagePicker> createState() => _StagePickerState();
}

class _StagePickerState extends State<StagePicker> {
  /// 단계별 흔들기 횟수 (바뀔 때마다 한 번 흔든다)
  final Map<int, int> _shakes = {};

  GameKind get game => widget.game;

  void _start(int stageId) => openGame(context, game, stageId);

  void _tap(int id, int unlocked) {
    final state = AppScope.read(context);
    if (state.stageNeedsUnlock(game, id)) {
      openUnlock(context);
    } else if (id <= unlocked) {
      _start(id);
    } else {
      _locked(id);
    }
  }

  void _locked(int id) {
    setState(() => _shakes[id] = (_shakes[id] ?? 0) + 1);
    AppScope.read(context).audio.say(StagePicker.lockedLine);
  }

  Widget _art(int id) =>
      stageArt(game, id) ??
      (game == GameKind.number
          ? _NumberStageArt(Stages.number[id - 1])
          : _ColorStageArt(Stages.color[id - 1]));

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final unlocked = state.unlockedStage(game);
    final cleared = state.clearedStages(game);
    final count = state.stageCount(game);

    return LandscapePage(
      background: const SceneBackground(groundLevel: .86),
      child: Column(
        children: [
          Row(
            children: [
              AppIconButton(
                icon: Icons.arrow_back_rounded,
                label: context.l10n.stage_toPlayground,
                size: 60,
                onTap: () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: FitBox(
                  alignment: Alignment.centerLeft,
                  child: TitleChip(game.title),
                ),
              ),
              const Spacer(),
              FitBox(
                child: CountBadge(
                  icon: const CoinIcon(),
                  value: state.coins,
                  label: context.l10n.common_coins,
                ),
              ),
            ],
          ),
          const SizedBox(height: Gaps.md),
          Expanded(
            child: PagedGrid(
              itemCount: count,
              initialIndex: unlocked - 1,
              // 카드를 넉넉히 넓게: 문제 그림이 폭에 맞춰 커진다
              minCellWidth: StagePicker.minCardWidth,
              minCellHeight: 120,
              maxCellWidth: 320,
              maxRows: 2,
              gap: Gaps.lg,
              itemBuilder: (context, i) {
                final id = i + 1;
                return ShakeOnChange(
                  trigger: _shakes[id] ?? 0,
                  child: _StageCard(
                    id: id,
                    open: id <= unlocked,
                    cleared: cleared.contains(id),
                    highlight: id == unlocked,
                    art: _art(id),
                    onTap: () => _tap(id, unlocked),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 6),
          // 단계를 깰 때마다 내 친구가 앞으로! 다 깨면 골인 지점에 도착
          // (화면 높이의 15~20%로 낮게 두어 카드 자리를 넓힌다)
          SizedBox(
            height: StagePicker.trailHeight(MediaQuery.sizeOf(context).height),
            child: JourneyTrail(
              total: count,
              done: cleared.length.clamp(0, count),
            ),
          ),
        ],
      ),
    );
  }
}

/// 단계 카드의 문제 그림: 칸에 맞춰 줄이기도 하고 키우기도 한다 (가로세로 비율은 그대로).
class StageArtBox extends StatelessWidget {
  const StageArtBox({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      FittedBox(fit: BoxFit.contain, child: child);
}

/// [trigger]가 바뀔 때마다 한 번 좌우로 흔든다 (잠긴 카드). 계속 도는 애니메이션은 아니다.
class ShakeOnChange extends StatelessWidget {
  const ShakeOnChange({super.key, required this.trigger, required this.child});

  final int trigger;
  final Widget child;

  static const duration = Duration(milliseconds: 480);

  /// 흔들림 거리 (t: 0~1)
  static double offsetAt(double t) => sin(t * pi * 6) * (1 - t) * 12;

  @override
  Widget build(BuildContext context) {
    if (trigger == 0) return child;
    return TweenAnimationBuilder<double>(
      key: ValueKey(trigger),
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      builder: (_, t, c) =>
          Transform.translate(offset: Offset(offsetAt(t), 0), child: c),
      child: child,
    );
  }
}

class _StageCard extends StatelessWidget {
  const _StageCard({
    required this.id,
    required this.open,
    required this.cleared,
    required this.highlight,
    required this.art,
    required this.onTap,
  });

  final int id;
  final bool open;
  final bool cleared;
  final bool highlight;
  final Widget art;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final season = seasonForStage(id);
    final face = open ? SeasonIcon.tintOf(season) : const Color(0xFFE6EEF8);
    return Pressable(
      onTap: onTap,
      // 꾹 누르면 몇 번째인지 ("하나", "둘")
      onLongPress: () =>
          AppScope.read(context).audio
              .say(open ? Phrases.current.count(id) : StagePicker.lockedLine),
      semanticLabel: open
          ? context.l10n.stage_card(id)
          : context.l10n.stage_cardLocked(id),
      child: Container(
        padding: const EdgeInsets.fromLTRB(Gaps.sm, Gaps.sm, Gaps.sm, Gaps.md),
        decoration: Raised.box(
          face,
          radius: Radii.xl,
          line: highlight
              ? Palette.yellowDeep
              : open
              ? null
              : const Color(0xFFA9BBD2),
          edge: open ? null : const Color(0xFFCAD7E8),
          lineWidth: highlight ? 5 : 3.5,
          extra: [
            if (highlight)
              const BoxShadow(color: Color(0x88FFE25C), spreadRadius: 6),
          ],
        ),
        child: Column(
          children: [
            FitBox(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: 170,
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: open ? Colors.white : Palette.panelEdge,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: open
                              ? SeasonIcon.colorOf(season).withValues(alpha: .6)
                              : Colors.transparent,
                          width: 3,
                        ),
                      ),
                      child: Text(
                        '$id',
                        style: TextStyle(
                          fontSize: 30,
                          color: open ? Palette.text : Palette.textSoft,
                          height: 1.1,
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (cleared) const StarIcon(size: 40),
                    const SizedBox(width: Gaps.xs),
                    // 단계마다 계절이 바뀐다 (배경과 음악도 그 계절)
                    SeasonIcon(season, size: 34, dim: !open),
                  ],
                ),
              ),
            ),
            const SizedBox(height: Gaps.xs),
            Expanded(
              // 카드가 커지면 그림도 같이 키운다 (1280 화면에서도 작아 보이지 않게)
              child: open
                  ? StageArtBox(child: art)
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        // 잠긴 단계: 그림을 회색으로 아주 흐리게, 그 위에 큰 자물쇠
                        Opacity(
                          opacity: .3,
                          child: ColorFiltered(
                            colorFilter: StagePicker.lockedFilter,
                            child: StageArtBox(child: art),
                          ),
                        ),
                        const Center(
                          child: FractionallySizedBox(
                            widthFactor: .7,
                            heightFactor: .92,
                            child: Center(child: BigLock()),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NumberStageArt extends StatelessWidget {
  const _NumberStageArt(this.stage);
  final NumberStage stage;

  @override
  Widget build(BuildContext context) {
    if (stage.scattered) return _mixed();
    final rows = stage.max > 5
        ? [5, stage.max - 5]
        : (stage.max > 3 ? [3, stage.max - 3] : [stage.max]);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final n in rows)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < n; i++)
                const ObjectIcon(ObjectKind.apple, size: 44),
            ],
          ),
      ],
    );
  }
}

extension on _NumberStageArt {
  /// 섞어서 세는 단계: 여러 사물·색이 섞인 작은 그림 + 돋보기
  Widget _mixed() {
    final kinds = stage.objects.take(max(1, stage.kindsShown)).toList();
    final colors = stage.colors.take(max(1, stage.colorsShown)).toList();
    final sample = [
      for (var i = 0; i < 6; i++)
        (
          kinds[(i * 7 ~/ 3) % kinds.length],
          colors.isEmpty ? null : colors[(i * 5 ~/ 2) % colors.length].color,
        ),
    ];
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final row in [sample.sublist(0, 3), sample.sublist(3)])
              Padding(
                padding: EdgeInsets.only(
                  left: row == sample.sublist(3) ? 26 : 0,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (k, col) in row)
                      ObjectIcon(k, color: col, size: 44),
                  ],
                ),
              ),
          ],
        ),
        const Positioned(
          right: -18,
          bottom: -10,
          child: Icon(Icons.search_rounded, size: 40, color: Palette.text),
        ),
      ],
    );
  }
}

class _ColorStageArt extends StatelessWidget {
  const _ColorStageArt(this.stage);
  final ColorStage stage;

  @override
  Widget build(BuildContext context) {
    final colors = stage.colors;
    final rows = colors.length > 3
        ? [colors.sublist(0, 3), colors.sublist(3)]
        : [colors];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in rows)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final c in row)
                ObjectIcon(ObjectKind.balloon, color: c.color, size: 52),
            ],
          ),
      ],
    );
  }
}
