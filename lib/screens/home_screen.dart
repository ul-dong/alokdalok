import 'dart:math';

import 'package:flutter/material.dart';

import '../character/character_view.dart';
import '../character/zodiac.dart';
import '../core/palette.dart';
import '../core/paper.dart';
import '../data/game_kinds.dart';
import '../games/common/scene_game.dart';
import '../games/game_entry.dart';
import '../l10n/l10n.dart';
import '../l10n/phrases.dart';
import '../services/game_state.dart';
import '../shop/shop_screen.dart';
import '../widgets/common.dart';
import '../widgets/parental_gate.dart';
import 'character_screen.dart';
import 'playground_art.dart';
import 'playground_screen.dart';
import 'settings_screen.dart';
import '../widgets/poke_character.dart';

/// 메인 화면 (가로). 왼쪽에 내 캐릭터, 오른쪽 맨 위 가장 큰 자리는 "또 하기":
/// 마지막으로 시작한 놀이를 내 캐릭터와 그 놀이 그림으로 띄우고, 누르면 말 없이 바로 그 단계
/// 놀이 화면으로 들어간다(길게 누르면 놀이 이름을 말한다). 3세는 하던 놀이를 반복하기 때문이다.
/// 그 아래 줄에 놀이터 가기 · 내 캐릭터 · 꾸미기 상점. 아직 놀이 기록이 없으면 큰 자리에
/// 놀이터 가기가 온다. 구석의 작은 톱니바퀴는 부모 확인을 거쳐 설정으로.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  static String get playgroundLabel => L10n.current.home_playground;
  static String get replayLabel => L10n.current.home_replay;
  static String get characterLabel => L10n.current.home_character;
  static String get shopLabel => L10n.current.home_shop;
  static String get settingsLabel => L10n.current.settings_title;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with ScreenMusic {
  @override
  String get musicTrack => 'home';

  static bool _greeted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppScope.read(context);
    // 아이가 바뀌어 홈이 새로 열렸으면 그 아이를 반긴다
    final hello =
        state.takeWelcome() ?? (_greeted ? null : L10n.current.home_helloSay);
    _greeted = true;
    if (hello != null) {
      Future.delayed(
        const Duration(milliseconds: 600),
        () => state.audio.say(hello),
      );
    }
  }

  /// 다른 화면으로 갔다가 돌아오면 다시 그린다 (놀이를 시작했으면 "또 하기" 자리가 바뀐다)
  Future<void> _go(Widget page) async {
    await Navigator.of(context).push(softRoute(page));
    if (mounted) setState(() {});
  }

  /// 또 하기: 단계 고르기 없이 마지막 단계 놀이 화면으로 바로 (말 없이)
  void _replay(GameKind kind) {
    final state = AppScope.read(context);
    _go(gameScreen(kind, state.replayStage(kind)));
  }

  /// 톱니바퀴: 부모 확인을 거쳐 설정으로
  Future<void> _openSettings() async {
    if (await confirmParent(context) && mounted) _go(const SettingsScreen());
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final last = state.lastGame;
    final size = MediaQuery.sizeOf(context);
    final tablet = size.height > size.width * .6;
    final tileGap = size.width < 700 ? Gaps.sm : Gaps.lg;
    final playground = _MenuTile(
      label: context.l10n.home_playground,
      color: const Color(0xFF8ED7F2),
      hill: const Color(0xFFD9F2BE),
      wide: last == null,
      // 작은 칸과 휴대폰에서는 그림 두 개만 크게
      art: _PlaygroundArt(
        compact: last != null || !tablet,
        stacked: last != null && tablet,
        overlap: last != null && !tablet,
      ),
      // 놀이터가 "뭘 하고 놀까요?"로 맞아 주니 버튼 이름은 읽지 않는다
      speakLabel: false,
      onTap: () => _go(const PlaygroundScreen()),
    );
    return PopScope(
      canPop: false, // 뒤로 가기 실수로 앱이 꺼지지 않게
      child: LandscapePage(
        background: const SceneBackground(groundLevel: .8),
        child: Row(
          children: [
            // 왼쪽: 내 캐릭터 (왼쪽 위는 다른 화면의 "집으로" 자리라 비워 둔다)
            Expanded(
              flex: 4,
              child: Column(
                children: [
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, c) {
                        final charSize = ((c.maxHeight - 60) / 1.2)
                            .clamp(60.0, min(320.0, c.maxWidth * .8))
                            .toDouble();
                        return Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            // 기기 글자가 커도 남은 높이 안에 맞춘다
                            Flexible(
                              child: _NamePill(
                                name: Phrases.current.nickname(state.nickname),
                                animal: state.zodiac.animalName,
                              ),
                            ),
                            const SizedBox(height: Gaps.sm),
                            PokeCharacter(
                              semanticLabel: context.l10n.home_pet,
                              child: CharacterView(
                                equipped: state.equipped,
                                size: charSize,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            // 오른쪽: 또 하기(큰 자리) + 놀이터 가기 · 내 캐릭터 · 꾸미기 상점
            Expanded(
              flex: 6,
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      CountBadge(
                        icon: const StarIcon(),
                        value: state.stars,
                        label: context.l10n.common_stars,
                      ),
                      const SizedBox(width: Gaps.md),
                      CountBadge(
                        icon: const CoinIcon(),
                        value: state.coins,
                        label: context.l10n.common_coins,
                      ),
                    ],
                  ),
                  const SizedBox(height: Gaps.lg),
                  // 가장 큰 자리: 또 하기 (기록이 없으면 놀이터 가기)
                  Expanded(
                    flex: 3,
                    child: SizedBox(
                      width: double.infinity,
                      child: last == null
                          ? playground
                          : _MenuTile(
                              label: last.title,
                              semanticLabel: context.l10n.home_replay,
                              color: last.color,
                              hill: last.tint,
                              wide: true,
                              icon: Icons.replay_rounded,
                              art: _ReplayArt(kind: last),
                              // 누르면 말 없이 바로 들어간다 (놀이가 문제를 읽어 준다)
                              speakLabel: false,
                              onTap: () => _replay(last),
                              onLongPress: () => state.audio.say(last.nameLine),
                            ),
                    ),
                  ),
                  const SizedBox(height: Gaps.lg),
                  Expanded(
                    flex: 2,
                    child: Row(
                      children: [
                        if (last != null) ...[
                          Expanded(child: playground),
                          SizedBox(width: tileGap),
                        ],
                        Expanded(
                          child: _MenuTile(
                            label: context.l10n.home_character,
                            color: const Color(0xFFFFB8C9),
                            hill: const Color(0xFFFFE6EC),
                            art: _FaceArt(zodiac: state.zodiac),
                            onTap: () => _go(const CharacterScreen()),
                          ),
                        ),
                        SizedBox(width: tileGap),
                        Expanded(
                          child: _MenuTile(
                            label: context.l10n.home_shop,
                            color: const Color(0xFFC8B8FF),
                            hill: const Color(0xFFEDE7FF),
                            art: const _ShopArt(),
                            onTap: () => _go(const ShopScreen()),
                          ),
                        ),
                        const SizedBox(width: Gaps.xs),
                        // 오른쪽 아래 구석의 작은 톱니바퀴: 다른 화면의 왼쪽 위
                        // "집으로/뒤로" 버튼과 겹치지 않는 자리 (두 번 눌러도 부모 확인이 뜨지 않게)
                        Align(
                          alignment: Alignment.bottomRight,
                          child: _SettingsCorner(onTap: _openSettings),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Depth.edge + 2),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 설정 톱니바퀴: 눈에 덜 띄는 작은 그림, 누르는 칸은 60px
class _SettingsCorner extends StatelessWidget {
  const _SettingsCorner({required this.onTap});
  final VoidCallback onTap;

  static const touch = 60.0;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    semanticLabel: context.l10n.settings_title,
    child: SizedBox.square(
      dimension: touch,
      child: Center(
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .55),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.settings_rounded,
            size: 26,
            color: Palette.textSoft,
          ),
        ),
      ),
    ),
  );
}

class _NamePill extends StatelessWidget {
  const _NamePill({required this.name, required this.animal});
  final String name;
  final String animal;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
    decoration: chipDecoration(),
    child: FitBox(
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: name,
              style: const TextStyle(
                fontSize: TextSizes.title,
                color: Palette.text,
              ),
            ),
            TextSpan(
              text: '  $animal',
              style: const TextStyle(
                fontSize: TextSizes.small,
                color: Palette.textSoft,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// 홈의 큰 칸: 칸 색으로 꽉 찬 색종이 장면. 뒤에 연한 언덕이 있고 그림이 그 위에 선다.
/// [wide]면 이름이 왼쪽, 그림이 오른쪽에 크게 온다.
class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.label,
    required this.color,
    required this.hill,
    required this.art,
    required this.onTap,
    this.speakLabel = true,
    this.semanticLabel,
    this.onLongPress,
    this.wide = false,
    this.icon,
  });

  final String label;
  final Color color;

  /// 그림 뒤 언덕 색
  final Color hill;
  final Widget art;
  final VoidCallback onTap;
  final bool wide;

  /// [wide]에서 이름 위에 놓는 동그란 표시
  final IconData? icon;

  /// 화면 읽기용 이름 (없으면 [label])
  final String? semanticLabel;

  /// 길게 누르기 (또 하기: 놀이 이름 듣기)
  final VoidCallback? onLongPress;

  /// 누르면 [label]을 말한다 (들어간 화면이 바로 인사하면 끈다)
  final bool speakLabel;

  Widget _label(double height) => SizedBox(
    height: height,
    child: FitBox(
      child: Text(
        label,
        maxLines: 1,
        style: TextStyle(
          fontSize: height * .78,
          color: Palette.text,
          height: 1.1,
        ),
      ),
    ),
  );

  Widget _mark(double size) => Container(
    width: size,
    height: size,
    decoration: const BoxDecoration(
      color: Colors.white,
      shape: BoxShape.circle,
    ),
    child: Icon(icon, size: size * .7, color: Palette.text),
  );

  /// 큰 칸이 납작하면(휴대폰) 이름이 왼쪽, 그림이 오른쪽
  Widget _side(BoxConstraints c) {
    final h = c.maxHeight;
    return Row(
      children: [
        // 이름은 언덕이 시작하기 전, 칸 색 면 안에만 놓는다
        Container(
          width: c.maxWidth * homeTileLabel,
          padding: EdgeInsets.only(left: h * .1, right: h * .08),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[_mark(h * .36), SizedBox(height: h * .05)],
              _label(h * .27),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: EdgeInsets.fromLTRB(h * .04, h * .1, h * .08, h * .08),
            child: FittedBox(alignment: Alignment.bottomCenter, child: art),
          ),
        ),
      ],
    );
  }

  /// 큰 칸이 높으면(태블릿) 그림을 가득 채우고 이름은 아래에
  Widget _stacked(BoxConstraints c) {
    final band = _TilePainter.bandOf(c.maxHeight) * 1.2;
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, c.maxHeight * .07, 16, 0),
            child: FittedBox(alignment: Alignment.bottomCenter, child: art),
          ),
        ),
        SizedBox(
          height: band,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                _mark(band * .72),
                const SizedBox(width: Gaps.md),
              ],
              Flexible(child: _label(band * .74)),
            ],
          ),
        ),
      ],
    );
  }

  /// 작은 칸: 아래 색 띠에 이름, 그 위에 그림이 선다
  Widget _tall(BoxConstraints c) {
    final band = _TilePainter.bandOf(c.maxHeight);
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: EdgeInsets.fromLTRB(4, c.maxHeight * .06, 4, 0),
            child: FittedBox(alignment: Alignment.bottomCenter, child: art),
          ),
        ),
        SizedBox(
          height: band,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Center(child: _label(band * .84)),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    onLongPress: onLongPress,
    semanticLabel: semanticLabel ?? label,
    speak: speakLabel ? label : null,
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(wide ? Radii.xl : Radii.lg),
        boxShadow: Depth.raised(Depth.edgeOf(color)),
      ),
      child: LayoutBuilder(
        builder: (_, c) {
          final side = wide && c.maxHeight < c.maxWidth * .45;
          return CustomPaint(
            painter: _TilePainter(
              color: color,
              hill: hill,
              ground: !wide
                  ? _TileGround.band
                  : side
                  ? _TileGround.side
                  : _TileGround.stacked,
            ),
            child: !wide
                ? _tall(c)
                : side
                ? _side(c)
                : _stacked(c),
          );
        },
      ),
    ),
  );
}

/// 납작한 큰 칸에서 이름 자리의 너비 = 언덕이 시작하는 자리 (칸 너비 대비)
const homeTileLabel = .4;

enum _TileGround { side, stacked, band }

/// 칸 바탕: 큰 칸은 놀이 색 위에 연한 언덕, 작은 칸은 연한 바탕 아래 색 띠
class _TilePainter extends CustomPainter {
  const _TilePainter({
    required this.color,
    required this.hill,
    required this.ground,
  });
  final Color color;
  final Color hill;
  final _TileGround ground;

  /// 작은 칸 아래 이름 띠 높이
  static double bandOf(double height) => (height * .3).clamp(28.0, 60.0);

  @override
  void paint(Canvas c, Size s) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & s,
      Radius.circular(ground == _TileGround.band ? Radii.lg : Radii.xl),
    );
    final w = s.width, h = s.height;
    c.drawRRect(r, paper(ground == _TileGround.band ? hill : color));
    c.save();
    c.clipRRect(r);
    switch (ground) {
      case _TileGround.side:
        c.drawOval(
          Rect.fromLTRB(w * homeTileLabel, h * .12, w * 1.1, h * 1.9),
          paper(hill),
        );
      case _TileGround.stacked:
        c.drawOval(
          Rect.fromLTRB(-w * .06, h * .16, w * 1.06, h * 1.5),
          paper(hill),
        );
        c.drawRect(Rect.fromLTRB(0, h - bandOf(h) * 1.2, w, h), paper(color));
      case _TileGround.band:
        c.drawRect(Rect.fromLTRB(0, h - bandOf(h), w, h), paper(color));
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_TilePainter old) =>
      old.color != color || old.hill != hill || old.ground != ground;
}

/// 또 하기 그림: 내 캐릭터 + 마지막 놀이의 내용물 그림
class _ReplayArt extends StatelessWidget {
  const _ReplayArt({required this.kind});
  final GameKind kind;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 262,
    height: 144,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        CharacterView(equipped: AppScope.of(context).equipped, size: 118),
        const SizedBox(width: 4),
        SizedBox.square(
          dimension: 136,
          child: CustomPaint(painter: PlayItemPainter(kind)),
        ),
      ],
    ),
  );
}

/// 놀이터 가기 그림: 놀이 그림 (1·2·3 미끄럼틀, 풍선 다발, 큰 공·작은 공)
class _PlaygroundArt extends StatelessWidget {
  const _PlaygroundArt({
    this.compact = false,
    this.stacked = false,
    this.overlap = false,
  });

  /// 자리가 좁으면 1·2·3 미끄럼틀과 풍선 다발만
  final bool compact;

  /// 휴대폰의 작은 칸: 두 그림을 조금 겹쳐 크게
  final bool overlap;

  /// 작은 칸이 세로로 길면(태블릿) 위아래로 놓아 크게
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final items = [
      for (final k in [
        GameKind.number,
        GameKind.color,
        if (!compact) GameKind.size,
      ])
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: SizedBox.square(
            dimension: 110,
            child: CustomPaint(painter: PlayItemPainter(k)),
          ),
        ),
    ];
    // 휴대폰 작은 칸: 풍선을 미끄럼틀 뒤에 살짝 겹쳐 둘 다 크게
    if (overlap) {
      return SizedBox(
        width: 158,
        height: 110,
        child: Stack(
          children: [
            Positioned(right: 0, top: -6, child: items[1]),
            Positioned(left: 0, bottom: 0, child: items[0]),
          ],
        ),
      );
    }
    return stacked
        ? Column(mainAxisSize: MainAxisSize.min, children: items)
        : Row(mainAxisSize: MainAxisSize.min, children: items);
  }
}

/// 내 캐릭터 그림: 이름 띠 뒤에서 얼굴을 내민 내 친구 (작은 칸에서도 얼굴이 크게)
class _FaceArt extends StatelessWidget {
  const _FaceArt({required this.zodiac});
  final Zodiac zodiac;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: Align(
      alignment: Alignment.topCenter,
      heightFactor: .66,
      child: CharacterView(
        zodiac: zodiac,
        equipped: AppScope.of(context).equipped,
        size: 90,
      ),
    ),
  );
}

class _ShopArt extends StatelessWidget {
  const _ShopArt();

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 120,
    height: 100,
    child: CustomPaint(painter: ShopStallPainter()),
  );
}

/// 꾸미기 상점 그림: 줄무늬 차양 아래 걸린 원피스와 티셔츠
class ShopStallPainter extends CustomPainter {
  const ShopStallPainter();

  @override
  void paint(Canvas c, Size s) {
    final u = min(s.width / 120, s.height / 100);
    c.save();
    c.translate((s.width - 120 * u) / 2, (s.height - 100 * u) / 2);
    c.scale(u);
    const red = Color(0xFFF4594B);

    // 가게 몸통과 옷걸이 봉
    c.drawRRect(
      RRect.fromLTRBR(12, 20, 108, 100, const Radius.circular(8)),
      paper(Colors.white),
    );
    c.drawRRect(
      RRect.fromLTRBR(12, 43, 108, 47, const Radius.circular(2)),
      paper(Palette.panelEdge),
    );
    // 원피스
    cutPaper(
      c,
      Path()
        ..moveTo(33, 46)
        ..lineTo(45, 46)
        ..lineTo(55, 90)
        ..lineTo(23, 90)
        ..close(),
      const Color(0xFF8A63F0),
    );
    // 티셔츠
    cutPaper(
      c,
      Path()
        ..moveTo(70, 46)
        ..lineTo(88, 46)
        ..lineTo(101, 57)
        ..lineTo(94, 66)
        ..lineTo(91, 63)
        ..lineTo(91, 88)
        ..lineTo(67, 88)
        ..lineTo(67, 63)
        ..lineTo(64, 66)
        ..lineTo(57, 57)
        ..close(),
      const Color(0xFF3A8FEF),
    );
    // 차양: 빨강·흰 줄무늬가 번갈아 내려온다
    const n = 7, w = 112 / n;
    for (var i = 0; i < n; i++) {
      c.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(4 + i * w, 4, w, 32),
          topLeft: Radius.circular(i == 0 ? 8 : 0),
          topRight: Radius.circular(i == n - 1 ? 8 : 0),
          bottomLeft: const Radius.circular(w / 2),
          bottomRight: const Radius.circular(w / 2),
        ),
        paper(i.isEven ? red : const Color(0xFFFFE3DD)),
      );
    }
    c.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
