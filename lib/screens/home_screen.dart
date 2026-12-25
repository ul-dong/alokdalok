import 'dart:math';

import 'package:flutter/material.dart';

import '../character/character_view.dart';
import '../core/palette.dart';
import '../character/zodiac.dart';
import '../core/economy.dart';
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
import '../data/vehicles.dart';
import '../theme/sticker_paint.dart';
import '../vehicle/vehicle_painter.dart';
import '../widgets/poke_character.dart';
import '../theme/app_widgets.dart';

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

  /// 이어서 하기 칸의 발자국: 그 단계에서 하다 만 판의 푼 문제 수 (없으면 0)
  int _roundDone(GameState state, GameKind kind) =>
      state.rounds.peek(kind, state.replayStage(kind))?.done ?? 0;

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
    // 2026-12-25: 큰 칸은 모두 흰 카드. 그림 칸만 아주 연한 바탕, 강조색은 이어서 하기의 재생 단추 하나.
    final playground = _MenuTile(
      label: context.l10n.home_playground,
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
      layout: small,
      // 친구는 왼쪽에 한 번만: 내 캐릭터 칸은 옷걸이와 리본(꾸미기) 그림
      art: const _DecorArt(),
      onTap: () => _go(const CharacterScreen()),
    );
    final shop = _MenuTile(
      label: context.l10n.home_shop,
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
                child: _ContinueCard(
                  kind: last,
                  done: _roundDone(state, last),
                  total: last == GameKind.match
                      ? Economy.matchQuestionsPerSession
                      : Economy.questionsPerSession,
                  // 누르면 말 없이 바로 들어간다 (놀이가 문제를 읽어 준다)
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

/// 홈 칸의 배치
/// - [big]: 기록이 없을 때 가운데 큰 놀이터. 그림을 위에 크게, 이름은 아래.
/// - [row]: 기록이 없을 때 오른쪽 칸. 그림 왼쪽, 이름 오른쪽.
/// - [small]: 아래 줄 작은 칸. 그림 위, 이름 아래.
enum _TileLayout { big, row, small }

/// 홈의 칸: 흰 카드([AppCard]) + 아주 연한 그림 칸 + 남색 이름 (2026-12-25 디자인 정리)
class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.label,
    required this.art,
    required this.onTap,
    required this.layout,
    this.speakLabel = true,
    this.glow = false,
  });

  final String label;
  final Widget art;
  final VoidCallback onTap;
  final _TileLayout layout;

  /// 가장 먼저 누를 칸 둘레에 옅은 햇빛
  final bool glow;

  /// 누르면 [label]을 말한다 (들어간 화면이 바로 인사하면 끈다)
  final bool speakLabel;

  Widget _label(double height) => SizedBox(
    height: height,
    child: FitBox(
      child: Text(
        label,
        maxLines: 1,
        style: TextStyle(
          fontSize: height * .8,
          color: AppColors.ink,
          height: 1.1,
        ),
      ),
    ),
  );

  Widget _content(BoxConstraints c) {
    final w = c.maxWidth, h = c.maxHeight;
    switch (layout) {
      case _TileLayout.big:
        final band = (h * .2).clamp(30.0, 84.0);
        return Column(
          children: [
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(w * .05, h * .05, w * .05, 4),
                child: _ArtBox(child: art),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(12, 0, 12, h * .04),
              child: _label(band),
            ),
          ],
        );
      case _TileLayout.row:
        return Row(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(w * .04, h * .1, 0, h * .1),
              child: SizedBox(
                width: min(w * .4, h * 1.1),
                child: _ArtBox(child: art),
              ),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: w * .04),
                child: _label((h * .3).clamp(22.0, 56.0)),
              ),
            ),
          ],
        );
      case _TileLayout.small when h < 110:
        // 키가 낮은 휴대폰 칸: 그림 왼쪽, 이름 오른쪽 (그림을 크게)
        return Row(
          children: [
            Padding(
              padding: EdgeInsets.all(h * .1),
              child: SizedBox.square(
                dimension: h * .8,
                child: _ArtBox(child: art),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: _label((h * .3).clamp(18.0, 30.0)),
              ),
            ),
          ],
        );
      case _TileLayout.small:
        final band = (h * .24).clamp(22.0, 50.0);
        return Column(
          children: [
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(w * .06, h * .07, w * .06, 0),
                child: _ArtBox(child: art),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
              child: _label(band),
            ),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) => AppCard(
    onTap: onTap,
    semanticLabel: label,
    speak: speakLabel ? label : null,
    padding: EdgeInsets.zero,
    glow: glow,
    child: LayoutBuilder(builder: (_, c) => _content(c)),
  );
}

/// 카드 안의 그림 칸: 아주 연한 바탕의 둥근 칸, 그림은 칸 안에 맞춰 아래에 붙인다
class _ArtBox extends StatelessWidget {
  const _ArtBox({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.artTint,
      borderRadius: BorderRadius.circular(AppRadius.chip),
    ),
    child: Padding(
      padding: const EdgeInsets.all(6),
      child: FittedBox(child: child),
    ),
  );
}

/// 이어서 하기 칸에서 왼쪽 이름 자리의 너비 (칸 너비 대비)
const homeTileLabel = .4;

/// 이어서 하기: 흰 카드. 왼쪽에 강조색 ▶ 재생 단추(그림)·놀이 이름·발자국 진행(n/5),
/// 오른쪽에 그 놀이의 그림. 누르면 말 없이 그 단계 놀이로 바로 들어간다.
class _ContinueCard extends StatelessWidget {
  const _ContinueCard({
    required this.kind,
    required this.done,
    required this.total,
    required this.onTap,
    required this.onLongPress,
  });

  final GameKind kind;
  final int done;
  final int total;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  /// 재생 단추 (테스트용)
  static const playKey = ValueKey('homeContinuePlay');

  @override
  Widget build(BuildContext context) => AppCard(
    onTap: onTap,
    onLongPress: onLongPress,
    semanticLabel: context.l10n.home_replay,
    padding: EdgeInsets.zero,
    child: LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth, h = c.maxHeight;
        // 키가 낮은 휴대폰 칸: 재생 단추를 이름 왼쪽에 (위아래로 쌓으면 다 작아진다)
        final short = h < 160;
        final play = (short ? h * .52 : h * .34).clamp(30.0, 96.0).toDouble();
        final paw = (h * (short ? .14 : .12)).clamp(14.0, 34.0).toDouble();
        final titleH = h * (short ? .26 : .2);
        final playButton = Container(
          key: playKey,
          width: play,
          height: play,
          decoration: appBox(color: AppColors.accent, shape: BoxShape.circle),
          child: Icon(
            Icons.play_arrow_rounded,
            size: play * .7,
            color: AppColors.ink,
          ),
        );
        final name = Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: titleH,
              child: FitBox(
                child: Text(
                  kind.title,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: titleH * .8,
                    color: AppColors.ink,
                    height: 1.1,
                  ),
                ),
              ),
            ),
            SizedBox(height: h * .03),
            _paws(context, paw),
          ],
        );
        return Row(
          children: [
            Container(
              width: w * homeTileLabel,
              padding: EdgeInsets.only(left: h * .08, right: h * .06),
              child: short
                  ? Row(
                      children: [
                        playButton,
                        SizedBox(width: h * .06),
                        Expanded(child: name),
                      ],
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        playButton,
                        SizedBox(height: h * .05),
                        name,
                      ],
                    ),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(0, h * .08, h * .08, h * .08),
                child: _ArtBox(
                  child: SizedBox.square(
                    dimension: 140,
                    child: CustomPaint(painter: PlayItemPainter(kind)),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );

  /// 발자국 진행 (하다 만 판에서 푼 문제 수만큼 놀이 색 발자국)
  Widget _paws(BuildContext context, double paw) => Semantics(
    label: context.l10n.common_progress(total, done),
    child: FitBox(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < total; i++)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: paw * .08),
              child: PawIcon(size: paw, filled: i < done, color: kind.color),
            ),
        ],
      ),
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

/// 내 캐릭터 그림: 옷걸이에 걸린 리본 (꾸미기). 친구는 홈 왼쪽에 한 번만 나온다.
class _DecorArt extends StatelessWidget {
  const _DecorArt();

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 120,
    height: 100,
    child: CustomPaint(painter: HangerPainter(ribbon: true)),
  );
}

/// 꾸미기 상점 그림: 상점 안의 빨간 자동차 그림(탈것 그림 파일) 그대로
class _ShopArt extends StatelessWidget {
  const _ShopArt();

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 150,
    height: 100,
    child: CustomPaint(
      painter: VehiclePainter(
        vehicle: Vehicles.byId('car')!,
        stickers: const [],
        fit: true,
      ),
    ),
  );
}

/// 옷걸이 그림 (스티커 그림체). [ribbon]이면 분홍 리본이 걸려 있고, 아니면 빈 옷걸이.
/// 홈 "내 캐릭터" 칸과 내 캐릭터의 빈 화면(아직 산 것이 없을 때)에 쓴다. 120×100 칸 좌표.
class HangerPainter extends CustomPainter {
  const HangerPainter({this.ribbon = false});
  final bool ribbon;

  static const _wood = Color(0xFFE8A867);
  static const _hook = Color(0xFFB8C4D6);
  static const _pink = Color(0xFFFF8FB1);

  @override
  void paint(Canvas c, Size s) {
    final u = min(s.width / 120, s.height / 100);
    c.save();
    c.translate((s.width - 120 * u) / 2, (s.height - 100 * u) / 2);
    c.scale(u);
    // 고리
    stickerBand(
      c,
      Path()
        ..moveTo(60, 30)
        ..lineTo(60, 22)
        ..cubicTo(60, 16, 70, 15, 70, 9)
        ..cubicTo(70, 3, 60, 1, 56, 6),
      _hook,
      3.4,
      outline: artLine(c, AppArt.outlineWidth),
    );
    // 나무 옷걸이 (세모 어깨 + 아래 막대)
    final bar = Path()
      ..moveTo(60, 26)
      ..quadraticBezierTo(62, 26, 64, 27.5)
      ..lineTo(110, 56)
      ..quadraticBezierTo(116, 60, 110, 62)
      ..lineTo(10, 62)
      ..quadraticBezierTo(4, 60, 10, 56)
      ..lineTo(56, 27.5)
      ..quadraticBezierTo(58, 26, 60, 26)
      ..close();
    final hole = Path()
      ..moveTo(60, 35)
      ..lineTo(98, 55)
      ..lineTo(22, 55)
      ..close();
    stickerShape(c, Path.combine(PathOperation.difference, bar, hole), _wood);
    if (ribbon) {
      // 리본: 고리 두 장 + 늘어진 끈 두 가닥 + 가운데 매듭
      for (final dx in [-1.0, 1.0]) {
        stickerShape(
          c,
          Path()
            ..moveTo(60, 68)
            ..lineTo(60 + 8 * dx, 92)
            ..lineTo(60 + 15 * dx, 89)
            ..close(),
          Depth.edgeOf(_pink),
          highlight: false,
        );
        stickerShape(
          c,
          Path()
            ..moveTo(60, 68)
            ..cubicTo(60 + 12 * dx, 52, 60 + 30 * dx, 58, 60 + 26 * dx, 70)
            ..cubicTo(60 + 24 * dx, 80, 60 + 10 * dx, 76, 60, 68)
            ..close(),
          _pink,
        );
      }
      stickerShape(
        c,
        Path()..addOval(
          Rect.fromCenter(center: const Offset(60, 68), width: 13, height: 12),
        ),
        Depth.edgeOf(_pink),
        highlight: false,
      );
    }
    c.restore();
  }

  @override
  bool shouldRepaint(HangerPainter old) => old.ribbon != ribbon;
}
