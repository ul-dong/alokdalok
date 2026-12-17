import 'dart:math';

import 'package:flutter/material.dart';

import '../character/animal_painter.dart';
import '../character/character_view.dart';
import '../character/zodiac.dart';
import '../core/palette.dart';
import '../games/common/scene_game.dart';
import '../l10n/l10n.dart';
import '../services/audio_service.dart';
import '../widgets/common.dart';
import '../widgets/paged_grid.dart' show GridRows;
import 'nickname_screen.dart';

/// 친구 고르기 (12지신 / 공룡 탭). 첫 실행이면 고른 뒤 이름 짓기로, 아니면 바로 돌아간다.
class ZodiacPickerScreen extends StatefulWidget {
  const ZodiacPickerScreen({super.key, this.onboarding = false});

  final bool onboarding;

  /// 고른 친구 이름표 (테스트용)
  static const namePlateKey = ValueKey('friend-name-plate');

  @override
  State<ZodiacPickerScreen> createState() => _ZodiacPickerScreenState();
}

class _ZodiacPickerScreenState extends State<ZodiacPickerScreen> {
  late Zodiac selected = AppScope.read(context).zodiac;
  late FriendGroup group = selected.group;
  int cheer = 0;

  @override
  void initState() {
    super.initState();
    if (widget.onboarding) {
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          AppScope.read(context).audio.say(L10n.current.zodiac_askSay);
        }
      });
    }
  }

  void _pick(Zodiac z) {
    setState(() {
      selected = z;
      cheer++;
    });
    AppScope.read(context).audio.say(z.hello);
  }

  Future<void> _done() async {
    final state = AppScope.read(context);
    await state.setZodiac(selected);
    state.audio.play(Sfx.buy);
    if (!mounted) return;
    if (widget.onboarding) {
      Navigator.of(context)
          .push(softRoute(const NicknameScreen(onboarding: true)));
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return LandscapePage(
      background: const SceneBackground(groundLevel: .8),
      child: Row(
        children: [
          // 왼쪽: 고른 친구 크게 + 큰 이름표
          Expanded(
            flex: 3,
            child: Column(
              children: [
                Row(
                  children: [
                    if (!widget.onboarding)
                      RoundIconButton(
                        icon: Icons.arrow_back_rounded,
                        label: context.l10n.common_back,
                        size: 60,
                        onTap: () => Navigator.of(context).pop(),
                      ),
                    const Spacer(),
                  ],
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, c) => Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        _NamePlate(text: selected.animalName),
                        const SizedBox(height: 6),
                        CharacterView(
                          zodiac: selected,
                          equipped: state.equipped,
                          cheer: cheer,
                          size: ((c.maxHeight - 76) / 1.2).clamp(60.0, 300.0),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                PillButton(
                  width: double.infinity,
                  height: 64,
                  color: Palette.pink,
                  edge: const Color(0xFFD9799A),
                  sound: null,
                  onTap: _done,
                  semanticLabel: widget.onboarding
                      ? context.l10n.zodiac_choose
                      : context.l10n.settings_change,
                  child: FitBox(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.check_rounded,
                          color: Colors.white,
                          size: 34,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          widget.onboarding
                              ? context.l10n.zodiac_choose
                              : context.l10n.zodiac_change,
                          style: const TextStyle(
                            fontSize: TextSizes.title,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          // 오른쪽: 한 쪽에 6마리씩 크게, 양옆 큰 화살표와 쪽 점으로 넘긴다
          Expanded(
            flex: 7,
            child: CreamCard(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
              child: Column(
                children: [
                  // 12지신 / 공룡 탭
                  SizedBox(
                    height: 60,
                    child: Row(
                      children: [
                        for (final (g, label) in [
                          (FriendGroup.zodiac, context.l10n.zodiac_groupZodiac),
                          (FriendGroup.dino, context.l10n.zodiac_groupDino),
                        ]) ...[
                          if (g == FriendGroup.dino) const SizedBox(width: 8),
                          Expanded(
                            child: PillButton(
                              height: 60,
                              color: group == g ? Palette.pink : Palette.inset,
                              edge: group == g
                                  ? const Color(0xFFD9799A)
                                  : Palette.panelEdge,
                              semanticLabel: label,
                              onTap: () => setState(() => group = g),
                              child: FitBox(
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    // 글자를 못 읽어도 알 수 있게 대표 얼굴을 함께
                                    FriendFace(ZodiacInfo.of(g).first),
                                    const SizedBox(width: 6),
                                    Text(
                                      label,
                                      style: TextStyle(
                                        fontSize: TextSizes.title,
                                        color: group == g
                                            ? Colors.white
                                            : Palette.text,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: FriendPager(
                      key: ValueKey(group),
                      friends: ZodiacInfo.of(group),
                      selected: selected,
                      onPick: _pick,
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

/// 친구 고르기 판: 한 쪽에 [perPage]마리(3×2)를 온몸이 보이게 크게 보여 주고,
/// 양옆의 큰 화살표와 아래 쪽 점으로 넘긴다 (밀어서 넘기지 않는다).
/// 처음에는 지금 고른 친구가 있는 쪽을 연다.
class FriendPager extends StatefulWidget {
  const FriendPager({
    super.key,
    required this.friends,
    required this.selected,
    required this.onPick,
  });

  final List<Zodiac> friends;
  final Zodiac selected;
  final ValueChanged<Zodiac> onPick;

  static const cols = 3;
  static const rows = 2;
  static const perPage = cols * rows;

  /// 칸의 세로÷가로 한계: 온몸 그림([ZodiacTile.body])보다 조금 길쭉한 데까지
  static const maxTall = 1.3;

  /// 3×2 칸 하나의 크기: 칸 높이는 판 높이를 다 쓰고, 가로는 판 너비를 다 쓰되
  /// 세로보다 넓지 않게, 세로는 가로의 [maxTall]배를 넘지 않게.
  static Size cellSize(Size space, {double gap = 6}) {
    var w = ((space.width - gap * (cols - 1)) / cols).floorToDouble();
    var h = ((space.height - gap * (rows - 1)) / rows).floorToDouble();
    if (w > h) w = h;
    if (h > w * maxTall) h = (w * maxTall).floorToDouble();
    return Size(max(0, w), max(0, h));
  }

  /// 양옆 화살표 크기 (손가락이 닿기 쉬운 세로로 긴 단추)
  static const arrowSize = Size(56, 88);

  @override
  State<FriendPager> createState() => _FriendPagerState();
}

class _FriendPagerState extends State<FriendPager> {
  late int page =
      max(0, widget.friends.indexOf(widget.selected)) ~/ FriendPager.perPage;

  int get pages => (widget.friends.length / FriendPager.perPage).ceil();

  void _go(int to) {
    setState(() => page = to.clamp(0, pages - 1));
  }

  @override
  Widget build(BuildContext context) {
    // 좁은 휴대폰에서는 사이를 좁혀 칸을 72 이상으로
    final gap = MediaQuery.sizeOf(context).width < 700 ? 4.0 : 6.0;
    final first = page * FriendPager.perPage;
    final last = min(widget.friends.length, first + FriendPager.perPage);
    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              _TallArrow(
                forward: false,
                enabled: page > 0,
                onTap: () => _go(page - 1),
              ),
              SizedBox(width: gap),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, c) {
                    // 3×2 칸을 화면 높이에 맞춰 가능한 한 크게 (위아래 빈자리 없이).
                    // 온몸이 들어가는 세로로 조금 긴 칸까지 허용하고, 옆으로 넓지는 않게.
                    final cell = FriendPager.cellSize(c.biggest, gap: gap);
                    return Center(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: GridRows(
                          key: ValueKey(page),
                          first: first,
                          last: last,
                          cols: FriendPager.cols,
                          cellWidth: cell.width,
                          cellHeight: cell.height,
                          gap: gap,
                          itemBuilder: (i) {
                            final z = widget.friends[i];
                            return ZodiacTile(
                              zodiac: z,
                              selected: z == widget.selected,
                              onTap: () => widget.onPick(z),
                            );
                          },
                        ),
                      ),
                    );
                  },
                ),
              ),
              SizedBox(width: gap),
              _TallArrow(
                forward: true,
                enabled: page < pages - 1,
                onTap: () => _go(page + 1),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        PageDots(count: pages, current: page),
      ],
    );
  }
}

/// 몇 번째 쪽인지 보여 주는 점 (지금 쪽은 길고 진하게)
class PageDots extends StatelessWidget {
  const PageDots({super.key, required this.count, required this.current});
  final int count;
  final int current;

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.common_page(current + 1, count),
    child: SizedBox(
      height: 14,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 5),
              width: i == current ? 30 : 14,
              height: 14,
              decoration: BoxDecoration(
                color: i == current ? Palette.pink : Palette.panelEdge,
                borderRadius: BorderRadius.circular(7),
              ),
            ),
        ],
      ),
    ),
  );
}

/// 세로로 긴 큰 화살표 (52×88). 더 넘길 쪽이 없으면 흐려진다.
class _TallArrow extends StatelessWidget {
  const _TallArrow({
    required this.forward,
    required this.enabled,
    required this.onTap,
  });

  final bool forward;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    duration: const Duration(milliseconds: 200),
    opacity: enabled ? 1 : .3,
    child: Pressable(
      onTap: onTap,
      enabled: enabled,
      semanticLabel: forward
          ? context.l10n.common_nextPage
          : context.l10n.common_prevPage,
      child: Container(
        width: FriendPager.arrowSize.width,
        height: FriendPager.arrowSize.height,
        decoration: BoxDecoration(
          color: Palette.yellow,
          borderRadius: BorderRadius.circular(Radii.lg),
          boxShadow: const [
            BoxShadow(color: Palette.yellowDeep, offset: Offset(0, 5)),
          ],
        ),
        child: Icon(
          forward ? Icons.arrow_forward_rounded : Icons.arrow_back_rounded,
          size: 38,
          color: Palette.text,
        ),
      ),
    ),
  );
}

class _NamePlate extends StatelessWidget {
  const _NamePlate({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    key: ZodiacPickerScreen.namePlateKey,
    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 6),
    decoration: BoxDecoration(
      color: Palette.panel,
      borderRadius: BorderRadius.circular(Radii.lg),
      boxShadow: const [
        BoxShadow(color: Palette.panelEdge, offset: Offset(0, 4)),
      ],
    ),
    // 칸 안에는 이름을 쓰지 않으니, 고른 친구 이름을 여기에 크게 쓴다
    child: FitBox(
      child: Text(
        text,
        maxLines: 1,
        style: const TextStyle(
          fontSize: TextSizes.hero,
          color: Palette.text,
          height: 1.15,
        ),
      ),
    ),
  );
}

/// 탭에 붙이는 작은 친구 얼굴
class FriendFace extends StatelessWidget {
  const FriendFace(this.zodiac, {super.key, this.size = 38});
  final Zodiac zodiac;
  final double size;

  @override
  Widget build(BuildContext context) {
    const face = ZodiacTile.face;
    final k = size / face.height;
    return SizedBox(
      width: face.width * k,
      height: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * .3),
        child: CustomPaint(painter: _FacePainter(zodiac, k)),
      ),
    );
  }
}

class _FacePainter extends CustomPainter {
  const _FacePainter(this.zodiac, this.scale);
  final Zodiac zodiac;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(scale);
    canvas.translate(-ZodiacTile.face.left, -ZodiacTile.face.top);
    AnimalPainter(
      zodiac: zodiac,
      items: const {},
    ).paint(canvas, AnimalPainter.design);
  }

  @override
  bool shouldRepaint(_FacePainter old) =>
      old.zodiac != zodiac || old.scale != scale;
}

/// 동물 한 칸: 이름 글씨 없이 온몸을 크게 (이름은 누르면 말해 주고 왼쪽 이름표에 크게 쓴다)
class ZodiacTile extends StatelessWidget {
  const ZodiacTile({
    super.key,
    required this.zodiac,
    required this.selected,
    required this.onTap,
  });

  final Zodiac zodiac;
  final bool selected;
  final VoidCallback onTap;

  /// 탭에 붙이는 작은 얼굴 영역 (200 x 240 좌표계): 귀·뿔부터 턱 아래까지
  static const face = Rect.fromLTWH(6, -2, 188, 168);

  /// 칸에 보여 줄 온몸 영역 (200 x 240 좌표계). 24마리 모두의 귀·뿔·볏(위로 -14),
  /// 날개·꼬리(옆으로 2~213), 발과 그림자(아래 249)가 들어가는 가장 작은 상자에 여유를 조금.
  /// (예전에는 얼굴 영역만 잘라서 가슴께에서 몸이 잘려 보였다: 테스터 보고 2026-12)
  static const body = Rect.fromLTRB(-16, -18, 216, 252);

  /// 온몸 그림 상자 (테스트에서 칸 안에 다 들어가는지 본다)
  static const bodyKey = ValueKey('zodiac-tile-body');

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    semanticLabel: zodiac.animalName,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: selected ? Palette.yellowSoft : Colors.white,
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(
          color: selected ? Palette.yellow : Palette.panelEdge,
          width: selected ? 5 : 3,
        ),
      ),
      padding: const EdgeInsets.all(5),
      // 머리끝(귀·뿔)부터 발끝·꼬리까지 온몸이 칸 안에 들어가게 [body] 영역을 통째로 맞춘다
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          key: bodyKey,
          width: body.width,
          height: body.height,
          child: OverflowBox(
            minWidth: 200,
            maxWidth: 200,
            minHeight: 240,
            maxHeight: 240,
            alignment: Alignment.topLeft,
            child: Transform.translate(
              offset: -body.topLeft,
              child: SizedBox(
                width: 200,
                height: 240,
                child: CustomPaint(
                  painter: AnimalPainter(zodiac: zodiac, items: const {}),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
