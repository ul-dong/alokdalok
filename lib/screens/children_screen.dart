import 'dart:math';

import 'package:flutter/material.dart';

import '../character/animal_painter.dart';
import '../character/character_view.dart';
import '../core/palette.dart';
import '../l10n/l10n.dart';
import '../l10n/phrases.dart';
import '../services/child_profile.dart';
import '../services/eye_guard.dart';
import '../widgets/common.dart';
import '../widgets/eye_guard_overlay.dart';
import '../widgets/parental_gate.dart';
import '../widgets/play_guard_overlay.dart';

/// 설정에서 아이 바꾸기·추가·지우기 화면을 연다. 설정에 들어올 때 부모 확인을 했으면 그대로,
/// 부모 확인을 꺼 두었으면 여기서 묻는다 (아이가 바꾸기로 놀이 시간 제한을 피하지 못하게).
Future<void> openChildren(BuildContext context) async {
  if (!AppScope.read(context).parentGateOn &&
      !await confirmParent(context, force: true)) {
    return;
  }
  if (!context.mounted) return;
  await Navigator.of(context).push(softRoute(const ChildrenScreen()));
}

/// 부모님용: 놀 아이 고르기, 아이 추가와 지우기
class ChildrenScreen extends StatelessWidget {
  const ChildrenScreen({super.key});

  static const addKey = ValueKey('child-add');
  static Key deleteKey(int id) => ValueKey('child-delete-$id');

  Future<void> _delete(BuildContext context, ChildProfile child) async {
    final state = AppScope.read(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => DeleteChildDialog(child: child),
    );
    if (ok ?? false) await state.deleteChild(child.id);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final l = context.l10n;
    return EyeWatch(
      kind: EyeScreen.parent,
      child: LandscapePage(
        background: const ColoredBox(color: Palette.skyBottom),
        child: ChildPicker(
          onBack: () => Navigator.of(context).pop(),
          note: l.children_note,
          onPick: (c) => c.id == state.currentChild
              ? Navigator.of(context).popUntil((r) => r.isFirst)
              : state.switchChild(c.id),
          onAdd: state.canAddChild ? state.addChild : null,
          onDelete: state.hasSiblings ? (c) => _delete(context, c) : null,
        ),
      ),
    );
  }
}

/// 큰 캐릭터 얼굴과 닉네임으로 놀 아이를 고르는 판 (최대 3칸, 넘기지 않고 한 화면에).
/// 설정의 관리 화면과 "오늘은 여기까지!" 덮개가 함께 쓴다.
class ChildPicker extends StatelessWidget {
  const ChildPicker({
    super.key,
    required this.onBack,
    required this.onPick,
    this.note,
    this.onAdd,
    this.onDelete,
  });

  final VoidCallback onBack;
  final ValueChanged<ChildProfile> onPick;

  /// 제목 아래 부모님용 설명
  final String? note;
  final VoidCallback? onAdd;
  final ValueChanged<ChildProfile>? onDelete;

  static Key childKey(int id) => ValueKey('child-$id');

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final l = context.l10n;
    const gap = Gaps.lg;
    return Column(
      children: [
        Row(
          children: [
            RoundIconButton(
              icon: Icons.arrow_back_rounded,
              label: l.common_back,
              size: 60,
              onTap: onBack,
            ),
            const SizedBox(width: Gaps.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FitBox(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      l.children_title,
                      style: const TextStyle(
                        fontSize: TextSizes.heading,
                        color: Palette.text,
                        height: 1.15,
                      ),
                    ),
                  ),
                  if (note != null)
                    Text(
                      note!,
                      maxLines: 2,
                      style: const TextStyle(
                        fontSize: TextSizes.caption,
                        color: Palette.textSoft,
                        height: 1.2,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: Gaps.md),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, c) in state.children.indexed) ...[
                if (i > 0) const SizedBox(width: gap),
                Flexible(
                  child: _Slot(
                    below: onDelete == null
                        ? null
                        : _DeleteButton(
                            key: ChildrenScreen.deleteKey(c.id),
                            label: l.children_delete(
                              Phrases.current.nickname(c.nickname),
                            ),
                            onTap: () => onDelete!(c),
                          ),
                    child: _ChildCard(
                      key: childKey(c.id),
                      child: c,
                      selected: c.id == state.currentChild,
                      onTap: () => onPick(c),
                    ),
                  ),
                ),
              ],
              if (onAdd != null) ...[
                const SizedBox(width: gap),
                Flexible(
                  child: _Slot(
                    // 옆 칸에 지우기 단추가 있으면 카드 높이를 맞춘다
                    below: onDelete == null ? null : const SizedBox(),
                    child: _AddCard(key: ChildrenScreen.addKey, onTap: onAdd!),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: Depth.edge),
      ],
    );
  }
}

/// 카드 한 칸 + 아래 단추 자리
class _Slot extends StatelessWidget {
  const _Slot({required this.child, this.below});
  final Widget child;
  final Widget? below;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 320),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 380),
            child: SizedBox.expand(child: child),
          ),
        ),
        if (below != null) ...[
          const SizedBox(height: Gaps.sm),
          SizedBox(height: 60, child: below),
        ],
      ],
    ),
  );
}

class _ChildCard extends StatelessWidget {
  const _ChildCard({
    super.key,
    required this.child,
    required this.selected,
    required this.onTap,
  });
  final ChildProfile child;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = Phrases.current.nickname(child.nickname);
    return Pressable(
      onTap: onTap,
      semanticLabel: child.timeUp
          ? '$name, ${context.l10n.play_limitTitle}'
          : name,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
        decoration: BoxDecoration(
          color: selected ? Palette.yellowSoft : Palette.panel,
          borderRadius: BorderRadius.circular(Radii.xl),
          boxShadow: Depth.raised(
            selected ? Palette.yellowDeep : Palette.panelEdge,
          ),
        ),
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(child: ChildFace(child)),
                  // 오늘 놀이 시간을 다 쓴 아이는 달 그림
                  if (child.timeUp)
                    const Positioned(
                      top: 6,
                      right: 6,
                      child: SizedBox.square(
                        dimension: 44,
                        child: CustomPaint(painter: MoonPainter()),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: Gaps.xs),
            FitBox(
              child: Text(
                name,
                maxLines: 1,
                style: const TextStyle(
                  fontSize: TextSizes.heading,
                  color: Palette.text,
                  height: 1.15,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 아이의 캐릭터 얼굴 (쓴 모자와 안경까지). 색종이 액자 아래에서 얼굴을 내민다.
class ChildFace extends StatelessWidget {
  const ChildFace(this.child, {super.key});
  final ChildProfile child;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _ChildFacePainter(child), size: Size.infinite);
}

class _ChildFacePainter extends CustomPainter {
  _ChildFacePainter(this.child);
  final ChildProfile child;

  /// 보여 줄 얼굴 영역 (200 x 240 좌표계): 긴 귀·모자 끝부터 턱 아래까지
  static const face = Rect.fromLTRB(2, -26, 198, 166);

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final k = min(size.width / face.width, size.height / face.height);
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(box, const Radius.circular(Radii.md)))
      ..drawRect(box, Paint()..color = Palette.skyTop)
      ..translate(size.width / 2, size.height)
      ..scale(k)
      ..translate(-face.center.dx, -face.bottom);
    AnimalPainter(
      zodiac: child.zodiac,
      items: CharacterView.resolve(child.equipped),
    ).paint(canvas, AnimalPainter.design);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ChildFacePainter old) => old.child != child;
}

class _AddCard extends StatelessWidget {
  const _AddCard({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    semanticLabel: context.l10n.children_add,
    child: Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
      decoration: BoxDecoration(
        color: Palette.inset,
        borderRadius: BorderRadius.circular(Radii.xl),
        boxShadow: Depth.raised(Palette.panelEdge),
      ),
      child: Column(
        children: [
          const Expanded(
            child: FractionallySizedBox(
              heightFactor: .6,
              child: FittedBox(
                child: Icon(Icons.add_rounded, color: Palette.textSoft),
              ),
            ),
          ),
          const SizedBox(height: Gaps.xs),
          FitBox(
            child: Text(
              context.l10n.children_add,
              maxLines: 1,
              style: const TextStyle(
                fontSize: TextSizes.heading,
                color: Palette.textSoft,
                height: 1.15,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _DeleteButton extends StatelessWidget {
  const _DeleteButton({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    semanticLabel: label,
    child: Center(
      child: FitBox(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.delete_outline_rounded, color: _danger, size: 24),
            const SizedBox(width: Gaps.xs),
            Text(
              label,
              style: const TextStyle(fontSize: TextSizes.body, color: _danger),
            ),
          ],
        ),
      ),
    ),
  );
}

const _danger = Color(0xFFC9566F);

/// 지우기 전에 한 번 더: 누구의 무엇이 사라지는지, 되돌릴 수 없다고 알린다
class DeleteChildDialog extends StatelessWidget {
  const DeleteChildDialog({super.key, required this.child});
  final ChildProfile child;

  static const okKey = ValueKey('child-delete-ok');

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final name = Phrases.current.nickname(child.nickname);
    Widget button(String label, bool ok) => PillButton(
      key: ok ? okKey : null,
      height: 62,
      color: ok ? _danger : Palette.inset,
      edge: ok ? Depth.edgeOf(_danger) : Palette.panelEdge,
      semanticLabel: label,
      onTap: () => Navigator.of(context).pop(ok),
      child: Text(
        label,
        style: TextStyle(
          fontSize: TextSizes.button,
          color: ok ? Colors.white : Palette.text,
        ),
      ),
    );
    return Dialog(
      backgroundColor: Palette.panel,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.xl),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  SizedBox(width: 124, height: 112, child: ChildFace(child)),
                  const SizedBox(width: Gaps.lg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.children_deleteTitle(name),
                          style: const TextStyle(
                            fontSize: TextSizes.title,
                            color: Palette.text,
                          ),
                        ),
                        const SizedBox(height: Gaps.sm),
                        Text(
                          l.children_deleteNote,
                          style: const TextStyle(
                            fontSize: TextSizes.small,
                            color: Palette.textSoft,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Gaps.lg),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: Gaps.lg,
                runSpacing: Gaps.md,
                children: [
                  button(l.children_deleteCancel, false),
                  button(l.children_deleteOk, true),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
