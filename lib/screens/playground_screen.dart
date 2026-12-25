import 'dart:math';

import 'package:flutter/material.dart';

import '../character/character_view.dart';
import '../core/palette.dart';
import '../data/game_kinds.dart';
import '../l10n/l10n.dart';
import '../services/game_state.dart';
import '../widgets/common.dart';
import 'playground_art.dart';
import 'stage_picker.dart';
import '../widgets/paged_grid.dart' show PageArrow;
import '../widgets/poke_character.dart';
import '../theme/app_widgets.dart';

/// 놀이터: 목록 대신 놀이터 그림에서 놀이 내용물 그림을 눌러 놀이를 고른다.
/// 1·2·3 계단 미끄럼틀=숫자, 풍선 다발=색깔, 도형 블록=모양, 큰 공·작은 공=크기,
/// 양말 한 켤레=짝 맞추기. 그림마다 그림 이름표와 깬 단계만큼 별이 있고, 내 캐릭터도 서 있다.
/// 짧게 누르면 들어가고, 길게([LongPress.sayName]) 누르면 "숫자 놀이야!"처럼 이름만 말한다.
class PlaygroundScreen extends StatefulWidget {
  const PlaygroundScreen({super.key});

  /// 첫 쪽에 놓는 놀이 수. 나머지는 큰 화살표로 넘긴 다음 쪽에 있다.
  static const firstPage = 5;

  /// 놀이터 쪽마다 놓는 놀이 (왼쪽부터, 지금 언어에서 놀 수 있는 것만)
  static List<List<GameKind>> get pages {
    final all = GameKind.playable(L10n.code);
    return [
      all.take(firstPage).toList(),
      if (all.length > firstPage) all.skip(firstPage).toList(),
    ];
  }

  /// 세로가 넉넉한 화면(태블릿)은 놀이를 두 줄(위 3개, 아래 2개)로 크게 놓는다
  /// 한 줄 화면의 쪽 넘기기 화살표 그림 크기와 누르는 칸 크기 (터치 칸 72px 이상)
  static const arrowSize = 68.0;
  static const arrowHit = 80.0;

  /// 한 줄 화면에서 캐릭터 칸의 가장 좁은 폭 (콕 누르는 칸 60px 이상)
  static const minCharWidth = 64.0;

  static bool twoRows(Size s) => s.height >= 600 && s.height > s.width * .52;

  /// 들어오면 한 문장만 말한다. 홈의 "놀이터 가기" 버튼은 이름을 읽지 않아서
  /// 버튼 이름이 반쯤 나오다 끊겨 "놀이… 놀이터에 왔어요"처럼 겹쳐 들리지 않는다.
  static String get greeting => L10n.current.playground_greetingSay;

  @override
  State<PlaygroundScreen> createState() => _PlaygroundScreenState();
}

class _PlaygroundScreenState extends State<PlaygroundScreen> with ScreenMusic {
  @override
  String get musicTrack => 'home';

  @override
  void initState() {
    super.initState();
    final audio = AppScope.read(context).audio;
    Future.delayed(const Duration(milliseconds: 400), () {
      if (mounted) audio.say(PlaygroundScreen.greeting);
    });
  }

  int _page = 0;

  /// 쪽 넘기는 큰 화살표. 앞 쪽은 왼쪽 캐릭터 위 빈 하늘, 다음 쪽은 한 줄 화면이면 놀이 줄 오른쪽에
  /// 따로 비워 둔 칸의 가운데(놀이 그림과 겹치지 않게), 두 줄 화면이면 덜 찬 아랫줄 옆.
  /// 누르는 칸은 그림보다 넉넉한 [PlaygroundScreen.arrowHit] 정사각형이다.
  Widget _arrow({required bool forward, required bool twoRows}) {
    final arrow = PageArrow(
      forward: forward,
      size: twoRows ? 88 : PlaygroundScreen.arrowSize,
      // 그림 둘레의 빈 곳까지 누르는 칸으로 넉넉히 (아이 손가락은 가장자리를 누르기 쉽다)
      hitSize: PlaygroundScreen.arrowHit,
      speak: forward
          ? context.l10n.playground_moreSay
          : context.l10n.playground_firstSay,
      onTap: () => setState(() => _page += forward ? 1 : -1),
    );
    if (!forward) return Positioned(top: 0, left: 0, child: arrow);
    if (twoRows) return Positioned(bottom: 24, right: 0, child: arrow);
    return Positioned(top: 0, bottom: 0, right: 0, child: Center(child: arrow));
  }

  void _open(GameKind kind) {
    final state = AppScope.read(context);
    state.audio.say(kind.invite);
    Navigator.of(context).push(softRoute(StagePicker(game: kind)));
  }

  void _sayName(GameKind kind) =>
      AppScope.read(context).audio.say(kind.nameLine);

  Widget _ride(GameKind kind, GameState state) => Expanded(
    flex: 6,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: PlaygroundRide(
        kind: kind,
        stars: state.clearedStages(kind).length,
        onTap: () => _open(kind),
        onLongPress: () => _sayName(kind),
      ),
    ),
  );

  /// 두 줄로 놓는 화면의 한 줄 (칸 크기는 늘 세 개가 들어가는 크기, 덜 차면 가운데로)
  Widget _row(Iterable<GameKind> kinds, GameState state) {
    final side = (3 - kinds.length) * 3;
    return Expanded(
      child: Row(
        children: [
          if (side > 0) Spacer(flex: side),
          for (final kind in kinds) _ride(kind, state),
          if (side > 0) Spacer(flex: side),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final twoRows = PlaygroundScreen.twoRows(MediaQuery.sizeOf(context));
    final pages = PlaygroundScreen.pages;
    final order = pages[_page];
    final top = (order.length + 1) ~/ 2;
    return LandscapePage(
      background: LayoutBuilder(
        builder: (context, c) => CustomPaint(
          size: c.biggest,
          painter: PlaygroundBackgroundPainter(
            twoRows: PlaygroundScreen.twoRows(c.biggest),
            groundLevel: PlaygroundScreen.twoRows(c.biggest)
                ? PlaygroundBackgroundPainter.twoRowGround
                : PlaygroundBackgroundPainter.groundFor(c.biggest),
          ),
        ),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 62,
            child: Row(
              children: [
                AppIconButton(
                  icon: Icons.home_rounded,
                  label: context.l10n.common_home,
                  size: 60,
                  speakLabel: true,
                  onTap: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FitBox(
                    alignment: Alignment.centerLeft,
                    child: TitleChip(context.l10n.playground_title),
                  ),
                ),
                FitBox(
                  child: CountBadge(
                    icon: const CoinIcon(),
                    value: state.coins,
                    label: context.l10n.common_coins,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) {
                final charSize = (c.maxHeight * .62 / 1.2).clamp(
                  50.0,
                  twoRows ? 250.0 : 210.0,
                );
                // 내 캐릭터가 놀이터 입구에 서 있다
                final character = Align(
                  alignment: Alignment.bottomCenter,
                  child: PokeCharacter(
                    child: CharacterView(
                      equipped: state.equipped,
                      size: charSize,
                    ),
                  ),
                );
                // 한 줄 화면: 오른쪽 끝은 다음 쪽 화살표 칸
                final arrowCol = pages.length > 1
                    ? PlaygroundScreen.arrowHit
                    : 0.0;
                final charWidth = max(
                  PlaygroundScreen.minCharWidth,
                  (c.maxWidth - arrowCol) * 4 / 34,
                );
                final rides = Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (twoRows)
                      Expanded(flex: 4, child: character)
                    else
                      SizedBox(width: charWidth, child: character),
                    if (twoRows)
                      Expanded(
                        flex: 13,
                        child: Column(
                          children: [
                            _row(order.take(top), state),
                            const SizedBox(height: Gaps.md),
                            _row(order.skip(top), state),
                          ],
                        ),
                      )
                    else ...[
                      for (final kind in order) _ride(kind, state),
                      // 다음 쪽 화살표 자리 (모든 쪽에서 같은 폭이라 놀이 크기가 바뀌지 않는다)
                      SizedBox(width: arrowCol),
                    ],
                  ],
                );
                return Stack(
                  children: [
                    Positioned.fill(child: rides),
                    if (_page > 0) _arrow(forward: false, twoRows: twoRows),
                    if (_page < pages.length - 1)
                      _arrow(forward: true, twoRows: twoRows),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// 놀이 하나: 놀이 내용물 그림, 바로 아래 그림 이름표, 이름표 아래에 깬 단계만큼 별
class PlaygroundRide extends StatelessWidget {
  const PlaygroundRide({
    super.key,
    required this.kind,
    required this.stars,
    required this.onTap,
    this.onLongPress,
  });

  final GameKind kind;
  final int stars;
  final VoidCallback onTap;

  /// 길게 누르기: 놀이 이름 듣기
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    onLongPress: onLongPress,
    semanticLabel: kind.title,
    child: LayoutBuilder(
      builder: (context, c) {
        // 이름표는 넓은 화면에서 조금 더 크게
        final tagH = (c.maxWidth * .26).clamp(44.0, 68.0).toDouble();
        final star = tagH > 60 ? 36.0 : 24.0;
        final room = c.maxHeight - star - tagH - 12;
        final art = room.clamp(0.0, c.maxWidth);
        return Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            SizedBox(
              width: c.maxWidth,
              height: art,
              child: CustomPaint(painter: PlayItemPainter(kind)),
            ),
            const SizedBox(height: 6),
            RideNameTag(kind: kind, height: tagH),
            const SizedBox(height: 6),
            SizedBox(
              height: star,
              child: stars == 0
                  ? null
                  : FitBox(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < stars; i++) StarIcon(size: star),
                        ],
                      ),
                    ),
            ),
          ],
        );
      },
    ),
  );
}

/// 그림 이름표: 놀이를 나타내는 작은 동그라미 그림 + 놀이 이름.
/// 2026-12-25: 아홉 놀이 모두 같은 흰 알약([AppPillButton]과 같은 바탕·테두리·그림자) + 남색 글자.
/// 놀이 색은 왼쪽 작은 동그라미 그림 안에만 남긴다.
class RideNameTag extends StatelessWidget {
  const RideNameTag({super.key, required this.kind, this.height = 44});
  final GameKind kind;
  final double height;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    padding: EdgeInsets.fromLTRB(height * .12, 0, height * .3, 0),
    decoration: appBox(radius: height / 2),
    child: FitBox(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: height * .72,
            child: CustomPaint(painter: GameBadgePainter(kind, ring: true)),
          ),
          const SizedBox(width: 4),
          Text(
            kind.title,
            style: TextStyle(fontSize: height * .44, color: AppColors.ink),
          ),
        ],
      ),
    ),
  );
}
