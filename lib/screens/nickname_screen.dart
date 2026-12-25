import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../character/character_view.dart';
import '../character/nickname.dart';
import '../core/palette.dart';
import '../games/common/scene_game.dart';
import '../l10n/l10n.dart';
import '../services/audio_service.dart';
import '../l10n/phrases.dart';
import '../widgets/common.dart';
import '../widgets/dice_button.dart';
import '../theme/app_widgets.dart';

/// 닉네임 정하기. 첫 실행(onboarding)에서는 건너뛰기가 있고, 이후에는 변경 화면으로 쓴다.
class NicknameScreen extends StatefulWidget {
  const NicknameScreen({super.key, this.onboarding = false});

  final bool onboarding;

  static const diceKey = ValueKey('nickname-dice');
  static const characterKey = ValueKey('nickname-character');
  static const noteKey = ValueKey('nickname-parent-note');

  /// 왼쪽 칸에 서는 내 친구 크기 (칸 높이를 거의 다 쓰고, 칸 너비도 넘지 않게)
  static double characterSize(Size space) =>
      min(space.height / 1.2, space.width * .95).clamp(60.0, 380.0);

  @override
  State<NicknameScreen> createState() => _NicknameScreenState();
}

class _NicknameScreenState extends State<NicknameScreen> {
  late final TextEditingController _ctrl;
  String? _error;
  final int _cheer = 0;

  @override
  void initState() {
    super.initState();
    final state = AppScope.read(context);
    final keep = !widget.onboarding && state.nickname != Nickname.fallback;
    _ctrl = TextEditingController(text: keep ? state.nickname : '');
    if (widget.onboarding) {
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) state.audio.say(L10n.current.nickname_askSay);
      });
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _finish() {
    // 첫 실행이면 동물 고르기 화면까지 닫고 메인 화면으로
    if (widget.onboarding) {
      Navigator.of(context).popUntil((r) => r.isFirst);
    } else {
      Navigator.of(context).pop();
    }
  }

  /// 주사위: 글을 몰라도 눌러서 이름을 받는다 (칸에 써 넣고 그 이름을 말해 준다).
  /// 마음에 들면 좋아요, 아니면 또 굴린다.
  void _roll() {
    final state = AppScope.read(context);
    var name = Nickname.random();
    // 같은 이름이 연달아 나오지 않게
    for (var i = 0; i < 4 && name == _ctrl.text; i++) {
      name = Nickname.random();
    }
    setState(() {
      _ctrl.text = name;
      _error = null;
    });
    state.audio.say(Phrases.current.nickname(name));
  }

  Future<void> _save() async {
    final state = AppScope.read(context);
    var value = _ctrl.text.trim();
    // 비워 두면 귀여운 이름을 아무거나 하나 지어 준다
    if (value.isEmpty) {
      value = Nickname.random();
      _ctrl.text = value;
    }
    final error = Nickname.validate(value);
    setState(() => _error = error);
    if (error != null) return;
    await state.setNickname(value);
    state.audio.play(Sfx.correct);
    state.audio.say(L10n.current.nickname_greetSay(value));
    if (mounted) _finish();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    // 작은 휴대폰: 이름 칸 글자와 부모님 안내가 잘리지 않게 여백을 줄인다
    final small = MediaQuery.sizeOf(context).height < 360;
    final gap = small ? 6.0 : 12.0;
    return LandscapePage(
      background: const SceneBackground(groundLevel: .8),
      child: Row(
        children: [
          Expanded(
            flex: small ? 4 : 5,
            child: Column(
              children: [
                Row(
                  children: [
                    AppIconButton(
                      icon: Icons.arrow_back_rounded,
                      label: context.l10n.common_back,
                      size: 60,
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    const Spacer(),
                  ],
                ),
                // 내 친구를 왼쪽 칸 가운데에 크게 (구석에 작게 있지 않게)
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, c) => Center(
                      child: CharacterView(
                        key: NicknameScreen.characterKey,
                        equipped: state.equipped,
                        cheer: _cheer,
                        size: NicknameScreen.characterSize(c.biggest),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            flex: 7,
            child: AppCard(
              padding: small
                  ? const EdgeInsets.fromLTRB(12, 8, 12, 8)
                  : const EdgeInsets.all(16),
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    Text(
                      context.l10n.nickname_title,
                      style: const TextStyle(fontSize: 26, color: Palette.text),
                    ),
                    SizedBox(height: gap),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _ctrl,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 26,
                              color: Palette.text,
                              fontFamily: 'Jua',
                            ),
                            maxLength: Nickname.maxLength,
                            inputFormatters: [
                              LengthLimitingTextInputFormatter(
                                Nickname.maxLength,
                              ),
                              FilteringTextInputFormatter.deny(RegExp(r'\s')),
                            ],
                            onChanged: (_) => setState(() => _error = null),
                            onSubmitted: (_) => _save(),
                            decoration: InputDecoration(
                              hintText: context.l10n.nickname_field,
                              hintStyle: TextStyle(fontSize: small ? 18 : 26),
                              errorText: _error,
                              errorStyle: const TextStyle(
                                fontSize: TextSizes.small,
                              ),
                              counterText: '',
                              filled: true,
                              fillColor: Palette.inset,
                              contentPadding: EdgeInsets.symmetric(
                                vertical: 16,
                                horizontal: small ? 6 : 16,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(Radii.lg),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: small ? 6 : 10),
                        // 아무거나 지어 줘 (주사위)
                        DiceButton(
                          key: NicknameScreen.diceKey,
                          label: context.l10n.nickname_dice,
                          onRoll: _roll,
                        ),
                        SizedBox(width: small ? 6 : 10),
                        AppPillButton(
                          height: 62,
                          tone: PillTone.accent,
                          sound: null,
                          padding: EdgeInsets.symmetric(
                            horizontal: small ? 14 : 24,
                          ),
                          onTap: _save,
                          semanticLabel: context.l10n.nickname_ok,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // 작은 휴대폰에서는 이름 칸이 넉넉하게 ✔ 그림을 뺀다
                              if (!small) ...[
                                const Icon(
                                  Icons.check_rounded,
                                  color: Colors.white,
                                  size: 32,
                                ),
                                const SizedBox(width: 6),
                              ],
                              Text(
                                context.l10n.nickname_ok,
                                style: const TextStyle(
                                  fontSize: TextSizes.title,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: gap - 2),
                    Text(
                      context.l10n.nickname_randomHint,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: small ? TextSizes.small : TextSizes.body,
                        color: Palette.textSoft,
                      ),
                    ),
                    SizedBox(height: gap),
                    _ParentNotice(small: small),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ParentNotice extends StatelessWidget {
  const _ParentNotice({required this.small});

  /// 작은 휴대폰: 두 줄에 들어가게 한 단계 작은 글씨
  final bool small;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(small ? 8 : 10),
    decoration: BoxDecoration(
      color: Palette.yellowSoft,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 작은 휴대폰에서는 두 줄에 들어가게 그림을 뺀다
        if (!small) ...[
          const Icon(
            Icons.info_outline_rounded,
            color: Palette.textSoft,
            size: 24,
          ),
          const SizedBox(width: 8),
        ],
        // 부모님 안내: 짧게 한두 줄, 읽기 쉬운 크기로
        Expanded(
          child: Text(
            context.l10n.nickname_parentNote,
            key: NicknameScreen.noteKey,
            // 부모님용 글이라 작은 휴대폰에서는 보조 단계보다 조금 작게 (두 줄 안에)
            style: TextStyle(
              fontSize: small ? AppText.caption - 2 : AppText.caption,
              color: Palette.textSoft,
              height: 1.25,
            ),
          ),
        ),
      ],
    ),
  );
}
