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
    final narrow = size.width < 700;
    final gap = narrow ? 10.0 : Gaps.lg;
    // 시안3 단추 색: 놀이터 = 햇살 노랑, 내 캐릭터 = 코랄, 꾸미기 상점 = 민트
    final playground = _MenuTile(
      label: context.l10n.home_playground,
      color: _HomeColors.playground,
      layout: last == null ? _TileLayout.big : _TileLayout.small,
      glow: last == null,
      art: _PlaygroundArt(compact: last != null, overlap: last != null),
      // 놀이터가 "뭘 하고 놀까요?"로 맞아 주니 버튼 이름은 읽지 않는다
      speakLabel: false,
      onTap: () => _go(const PlaygroundScreen()),
    );
    final small = last == null ? _TileLayout.row : _TileLayout.small;
    final character = _MenuTile(
      label: context.l10n.home_character,
      color: _HomeColors.character,
      layout: small,
      art: _FaceArt(zodiac: state.zodiac),
      onTap: () => _go(const CharacterScreen()),
    );
    final shop = _MenuTile(
      label: context.l10n.home_shop,
      color: _HomeColors.shop,
      layout: small,
      art: const _ShopArt(),
      onTap: () => _go(const ShopScreen()),
    );
    // 기록이 없으면 시안3 그대로: 가운데 큰 놀이터 + 오른쪽에 내 캐릭터·꾸미기 상점 두 칸.
    // 기록이 있으면 맨 위 가장 큰 자리에 또 하기, 그 아래 줄에 나머지 세 개 (사양).
    final Widget tiles = last == null
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 13, child: playground),
              SizedBox(width: gap + 4),
              Expanded(
                flex: 10,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: character),
                    const SizedBox(height: Depth.edge + 10),
                    Expanded(child: shop),
                  ],
                ),
              ),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 3,
                child: _MenuTile(
                  label: last.title,
                  semanticLabel: context.l10n.home_replay,
                  color: Color.lerp(last.color, Colors.white, .28)!,
                  layout: _TileLayout.side,
                  icon: Icons.replay_rounded,
                  art: _ReplayArt(kind: last),
                  // 누르면 말 없이 바로 들어간다 (놀이가 문제를 읽어 준다)
                  speakLabel: false,
                  onTap: () => _replay(last),
                  onLongPress: () => state.audio.say(last.nameLine),
                ),
              ),
              const SizedBox(height: Depth.edge + 10),
              Expanded(
                flex: 2,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: playground),
                    SizedBox(width: gap),
                    Expanded(child: character),
                    SizedBox(width: gap),
                    Expanded(child: shop),
                  ],
                ),
              ),
            ],
          );
    return PopScope(
      canPop: false, // 뒤로 가기 실수로 앱이 꺼지지 않게
      child: LandscapePage(
        background: const SceneBackground(groundLevel: .8),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Column(
              children: [
                // 위 줄: 이름표(왼쪽) · 별과 코인(오른쪽). 누르지 않는 정보라 납작하게.
                SizedBox(
                  height: 58,
                  child: Row(
                    children: [
                      Flexible(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: _NamePill(
                            name: Phrases.current.nickname(state.nickname),
                            animal: state.zodiac.animalName,
                          ),
                        ),
                      ),
                      const SizedBox(width: Gaps.md),
                      FitBox(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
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
                      ),
                    ],
                  ),
                ),
                SizedBox(height: narrow ? Gaps.md : Gaps.lg),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 왼쪽: 내 캐릭터가 풀밭에 서 있다
                      SizedBox(
                        width: (size.width * (narrow ? .2 : .21)).clamp(
                          110.0,
                          250.0,
                        ),
                        child: LayoutBuilder(
                          builder: (context, c) {
                            final charSize = (c.maxHeight / 1.18)
                                .clamp(60.0, min(320.0, c.maxWidth * 1.05))
                                .toDouble();
                            return Align(
                              alignment: Alignment.bottomCenter,
                              child: PokeCharacter(
                                semanticLabel: context.l10n.home_pet,
                                child: CharacterView(
                                  equipped: state.equipped,
                                  size: charSize,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      SizedBox(width: gap),
                      Expanded(child: tiles),
                    ],
                  ),
                ),
                // 아래 풀밭 띠: 단추 두께 + 구석 톱니바퀴 자리
                const SizedBox(height: _SettingsCorner.strip),
              ],
            ),
            // 오른쪽 아래 구석의 작은 톱니바퀴: 다른 화면의 왼쪽 위
            // "집으로/뒤로" 버튼과 겹치지 않는 자리 (두 번 눌러도 부모 확인이 뜨지 않게)
            Positioned(
              right: -6,
              bottom: -10,
              child: _SettingsCorner(onTap: _openSettings),
            ),
          ],
        ),
      ),
    );
  }
}

/// 홈 단추 색 (시안3)
abstract final class _HomeColors {
  static const playground = Color(0xFFFFDD4A);
  static const character = Color(0xFFFF9E91);
  static const shop = Color(0xFF7FE3C6);
}

/// 설정 톱니바퀴: 눈에 덜 띄는 작은 그림, 누르는 칸은 60px
class _SettingsCorner extends StatelessWidget {
  const _SettingsCorner({required this.onTap});
  final VoidCallback onTap;

  static const touch = 60.0;

  /// 홈 아래 풀밭 띠 높이 (톱니바퀴가 단추와 겹치지 않게)
  static const strip = 44.0;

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

/// 홈 단추의 배치
/// - [big]: 시안3 가운데 큰 단추. 그림을 위에 크게, 이름은 아래.
/// - [row]: 시안3 오른쪽 단추. 그림 왼쪽, 이름 오른쪽.
/// - [side]: 또 하기 (넓고 납작한 칸). 이름 왼쪽, 그림 오른쪽.
/// - [small]: 아래 줄 작은 칸. 그림 위, 이름 아래.
enum _TileLayout { big, row, side, small }

/// 홈의 단추: 시안3 볼록 단추(밝은 윗면 + 진한 테두리 + 아래 두께 + 윗면 반사광)
class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.label,
    required this.color,
    required this.art,
    required this.onTap,
    required this.layout,
    this.speakLabel = true,
    this.semanticLabel,
    this.onLongPress,
    this.icon,
    this.glow = false,
  });

  final String label;
  final Color color;
  final Widget art;
  final VoidCallback onTap;
  final _TileLayout layout;

  /// [side]에서 이름 위에 놓는 동그란 표시
  final IconData? icon;

  /// 가장 먼저 누를 단추 둘레에 옅은 햇빛 (시안3)
  final bool glow;

  /// 화면 읽기용 이름 (없으면 [label])
  final String? semanticLabel;

  /// 길게 누르기 (또 하기: 놀이 이름 듣기)
  final VoidCallback? onLongPress;

  /// 누르면 [label]을 말한다 (들어간 화면이 바로 인사하면 끈다)
  final bool speakLabel;

  double get _radius => layout == _TileLayout.small ? Radii.lg : 26;

  Widget _label(double height) => SizedBox(
    height: height,
    child: FitBox(
      child: Text(
        label,
        maxLines: 1,
        style: TextStyle(
          fontSize: height * .8,
          color: Palette.text,
          height: 1.1,
        ),
      ),
    ),
  );

  Widget _mark(double size) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: Colors.white,
      shape: BoxShape.circle,
      border: Border.all(color: Raised.lineOf(color), width: 2.5),
    ),
    child: Icon(icon, size: size * .66, color: Palette.text),
  );

  Widget _fit(Widget art, {Alignment align = Alignment.bottomCenter}) =>
      FittedBox(alignment: align, child: art);

  Widget _content(BoxConstraints c) {
    final w = c.maxWidth, h = c.maxHeight;
    switch (layout) {
      case _TileLayout.big:
        final band = (h * .2).clamp(30.0, 84.0);
        return Column(
          children: [
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(w * .08, h * .1, w * .08, 4),
                child: _fit(art, align: Alignment.center),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(12, 0, 12, h * .06),
              child: _label(band),
            ),
          ],
        );
      case _TileLayout.row:
        return Row(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(w * .05, h * .1, 0, h * .08),
              child: SizedBox(width: min(w * .36, h * 1.1), child: _fit(art)),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: w * .05),
                child: _label((h * .3).clamp(22.0, 56.0)),
              ),
            ),
          ],
        );
      case _TileLayout.side:
        return Row(
          children: [
            Container(
              width: w * homeTileLabel,
              padding: EdgeInsets.only(left: h * .1, right: h * .08),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    _mark(h * .34),
                    SizedBox(height: h * .05),
                  ],
                  _label(h * .26),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(h * .04, h * .1, h * .08, h * .08),
                child: _fit(art),
              ),
            ),
          ],
        );
      case _TileLayout.small:
        final band = (h * .3).clamp(26.0, 58.0);
        return Column(
          children: [
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(6, h * .1, 6, 0),
                child: _fit(art),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 2, 8, 6),
              child: _label(band * .8),
            ),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    onLongPress: onLongPress,
    semanticLabel: semanticLabel ?? label,
    speak: speakLabel ? label : null,
    child: DecoratedBox(
      decoration: Raised.box(
        color,
        radius: _radius,
        lineWidth: 3.5,
        extra: [
          if (glow)
            const BoxShadow(
              color: Color(0xAAFFF7A8),
              blurRadius: 18,
              spreadRadius: 6,
            ),
        ],
      ),
      child: CustomPaint(
        painter: _ShinePainter(radius: _radius),
        child: LayoutBuilder(builder: (_, c) => _content(c)),
      ),
    ),
  );
}

/// 또 하기 칸에서 이름 자리의 너비 (칸 너비 대비)
const homeTileLabel = .4;

/// 볼록 단추 윗면 반사광: 위쪽에 흰 줄 하나 (시안3)
class _ShinePainter extends CustomPainter {
  const _ShinePainter({required this.radius});
  final double radius;

  @override
  void paint(Canvas c, Size s) {
    final inset = radius * .9;
    if (s.width <= inset * 2) return;
    c.drawLine(
      Offset(inset, 9),
      Offset(s.width - inset, 9),
      Paint()
        ..color = Colors.white.withValues(alpha: .55)
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_ShinePainter old) => old.radius != radius;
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
  const _PlaygroundArt({this.compact = false, this.overlap = false});

  /// 자리가 좁으면 1·2·3 미끄럼틀과 풍선 다발만
  final bool compact;

  /// 휴대폰의 작은 칸: 두 그림을 조금 겹쳐 크게
  final bool overlap;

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
    return Row(mainAxisSize: MainAxisSize.min, children: items);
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
    child: CustomPaint(painter: VehicleShopPainter()),
  );
}

/// 꾸미기 상점 그림: 줄무늬 차양 아래 진열대에 놓인 빨간 자동차 (상점은 이제 탈것을 판다)
class VehicleShopPainter extends CustomPainter {
  const VehicleShopPainter();

  static const _red = Color(0xFFFF5E57);
  static const _redLine = Color(0xFFD63A33);
  static const _ink = Color(0xFF2F3A66);

  @override
  void paint(Canvas c, Size s) {
    final u = min(s.width / 120, s.height / 100);
    c.save();
    c.translate((s.width - 120 * u) / 2, (s.height - 100 * u) / 2);
    c.scale(u);
    Paint line(Color col, double w) => Paint()
      ..color = col
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    void shape(Path p, Color fill, Color stroke, [double w = 2.4]) {
      c.drawPath(p, paper(fill));
      c.drawPath(p, line(stroke, w));
    }

    // 가게 몸통 (흰 벽) + 기둥
    shape(
      Path()
        ..addRRect(RRect.fromLTRBR(12, 26, 108, 96, const Radius.circular(8))),
      Colors.white,
      const Color(0xFF5C9BDB),
    );
    // 진열대 (밝은 나무)
    shape(
      Path()
        ..addRRect(RRect.fromLTRBR(6, 80, 114, 97, const Radius.circular(5))),
      const Color(0xFFFFC98A),
      const Color(0xFFD98A3A),
    );
    // 자동차: 몸통 + 지붕 + 창 + 바퀴
    final body = Path()
      ..addRRect(RRect.fromLTRBR(24, 56, 96, 76, const Radius.circular(9)));
    final cab = Path()
      ..moveTo(38, 57)
      ..lineTo(46, 40)
      ..quadraticBezierTo(48, 37, 52, 37)
      ..lineTo(70, 37)
      ..quadraticBezierTo(74, 37, 76, 40)
      ..lineTo(84, 57)
      ..close();
    shape(cab, _red, _redLine);
    shape(body, _red, _redLine);
    for (final (l, r) in [(45.0, 59.0), (63.0, 77.0)]) {
      shape(
        Path()
          ..addRRect(RRect.fromLTRBR(l, 42, r, 55, const Radius.circular(3))),
        const Color(0xFFBFE6FF),
        const Color(0xFF5C9BDB),
        1.8,
      );
    }
    c.drawCircle(const Offset(92, 63), 3, paper(const Color(0xFFFFE25C)));
    for (final x in [40.0, 80.0]) {
      c.drawCircle(Offset(x, 78), 9, paper(_ink));
      c.drawCircle(Offset(x, 78), 3.6, paper(const Color(0xFFDDEBF9)));
    }
    // 차양: 빨강·흰 줄무늬가 번갈아 내려온다
    const n = 7, w = 112 / n;
    for (var i = 0; i < n; i++) {
      final stripe = RRect.fromRectAndCorners(
        Rect.fromLTWH(4 + i * w, 4, w, 28),
        topLeft: Radius.circular(i == 0 ? 8 : 0),
        topRight: Radius.circular(i == n - 1 ? 8 : 0),
        bottomLeft: const Radius.circular(w / 2),
        bottomRight: const Radius.circular(w / 2),
      );
      c.drawRRect(stripe, paper(i.isEven ? _red : Colors.white));
    }
    c.drawRRect(
      RRect.fromLTRBR(4, 4, 116, 32, const Radius.circular(8)),
      line(_redLine, 2.2),
    );
    c.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
