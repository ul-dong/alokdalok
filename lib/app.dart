import 'package:flutter/material.dart';

import 'core/app_theme.dart';
import 'core/palette.dart';
import 'core/slow_clock.dart';
import 'l10n/l10n.dart';
import 'screens/camera_notice_screen.dart';
import 'screens/zodiac_picker_screen.dart';
import 'screens/children_screen.dart';
import 'screens/home_screen.dart';
import 'services/eye_guard.dart';
import 'services/game_state.dart';
import 'services/play_clock.dart';
import 'widgets/common.dart';
import 'widgets/eye_guard_overlay.dart';
import 'widgets/play_guard_overlay.dart';
import 'widgets/screen_fit.dart';
import 'widgets/web_safe_area.dart';

class AlokdalokApp extends StatefulWidget {
  const AlokdalokApp({super.key, required this.state});

  final GameState state;

  @override
  State<AlokdalokApp> createState() => _AlokdalokAppState();
}

class _AlokdalokAppState extends State<AlokdalokApp> {
  GameState get state => widget.state;

  /// 아이를 바꾸는 동안 화면을 모두 치운다. 앞 아이의 놀이 화면·창·타이머가 하나도 남지 않고,
  /// 다시 열리면 그 아이의 홈(새 아이는 친구 고르기)부터 시작한다.
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    state
      ..closeScreens = _close
      ..openScreens = _open;
  }

  @override
  void dispose() {
    state
      ..closeScreens = null
      ..openScreens = null;
    super.dispose();
  }

  Future<void> _close() async {
    if (!mounted) return;
    setState(() => _closed = true);
    // 한 장을 다 그리고 나면 옛 화면은 모두 dispose된 뒤다
    await WidgetsBinding.instance.endOfFrame;
  }

  void _open() {
    if (mounted) setState(() => _closed = false);
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: _closed
          ? const ColoredBox(color: Palette.skyTop)
          // 언어 설정(자동/한국어/English)이 바뀌면 앱 전체를 그 언어로 다시 그린다
          : ValueListenableBuilder<String>(
              valueListenable: state.languageSetting,
              builder: (context, language, _) => _app(language),
            ),
    );
  }

  Widget _app(String language) => MaterialApp(
    onGenerateTitle: (context) => L10n.of(context).app_title,
    debugShowCheckedModeBanner: false,
    theme: buildAppTheme(),
    // 'auto'면 기기(웹은 브라우저) 언어, 지원하지 않는 언어면 한국어
    locale: language == AppLanguage.auto ? null : Locale(language),
    supportedLocales: AppLanguage.supported,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    localeListResolutionCallback: (locales, _) =>
        AppLanguage.resolve(AppLanguage.auto, locales),
    // 웹(아이폰 사파리)에서는 노치·홈 막대 여백을 먼저 MediaQuery 에 넣는다 ([WebSafeArea])
    builder: (context, child) => WebSafeArea(
      child: Builder(builder: (context) => _frame(context, child)),
    ),
    home: const RootGate(),
  );

  Widget _frame(BuildContext context, Widget? child) {
    // 화면 밖 문장(놀이 문제)과 목소리도 같은 언어로. 언어가 바뀌면 L10n.current·
    // Phrases.current만 읽는 위젯(놀이 문제 글 등)도 다시 그리게 한 번 전부 다시 만든다.
    if (state.applyLocale(Localizations.localeOf(context))) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) _rebuildAll(context);
      });
    }
    final mq = MediaQuery.of(context);
    // 가로 전용 앱: 세로 창이면 "화면을 옆으로 돌려 주세요" 덮개를 지금 화면 **위에** 띄운다.
    // 밑의 화면(놀이 화면과 그 진행)은 그대로 두고 멈추기만 해서, 가로로 돌아오면 같은 문제에서 이어진다.
    // (예전에는 화면 전체를 안내로 바꿔서 놀이 화면이 사라지고 홈으로 돌아갔다)
    final portrait = mq.size.width < mq.size.height;
    _portrait = portrait;
    if (state.rotatedAway.value != portrait) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncRotated());
    }
    // 글자 크기 설정이 너무 크면 버튼이 깨지므로 1.3배까지만 따른다
    return MediaQuery(
      data: mq.copyWith(textScaler: mq.textScaler.clamp(maxScaleFactor: 1.3)),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Sideways(
            on: portrait,
            // 높이 340 미만이면 화면 전체(덮개 포함)를 340 높이로 그려서 줄인다
            child: MinHeightScaler(
              // 줄이기·세로 덮개로 감싸는 모양이 바뀌어도 화면(Navigator)과 놀이 진행이 그대로 남게
              child: KeyedSubtree(
                key: _screensKey,
                child: Stack(
                  children: [
                    _StillWhenCovered(child: child!),
                    // 놀이 시간 끝("오늘은 여기까지!")·눈 쉬기("창밖 먼 곳을 봐요") 덮개
                    const Positioned.fill(child: PlayGuardOverlay()),
                    // 화면이 너무 가깝거나 자세가 비뚤어지면 덮는 안내 (눈 지킴이)
                    const Positioned.fill(child: EyeGuardOverlay()),
                  ],
                ),
              ),
            ),
          ),
          if (portrait) const Positioned.fill(child: RotateHint()),
        ],
      ),
    );
  }

  /// 앱 화면들 (세로 덮개·줄이기로 감싸는 모양이 바뀌어도 같은 화면으로 남는다)
  final _screensKey = GlobalKey(debugLabel: 'screens');
  bool _portrait = false;

  void _syncRotated() {
    if (!mounted || state.rotatedAway.value == _portrait) return;
    state.rotatedAway.value = _portrait;
    // 돌리는 동안 하던 말은 멈춘다 (놀이 화면은 멈춤 화면을 띄운다)
    if (_portrait) state.audio.stopVoice();
  }
}

/// 세로 창일 때: 밑의 가로 화면을 가로 크기(가로·세로를 바꾼 크기) 그대로 둔 채 보이지 않게 한다.
/// 화면을 세로 크기로 다시 배치하지 않으니 넘침도 없고, 놀이 화면의 상태도 그대로 남는다.
/// 가로일 때는 아무것도 바꾸지 않는다 (두 경우 모두 같은 모양이라 위젯이 다시 만들어지지 않는다).
class Sideways extends StatelessWidget {
  const Sideways({super.key, required this.on, required this.child});

  /// 세로 창이라 덮개가 가리고 있는지
  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final size = on ? mq.size.flipped : mq.size;
    return Offstage(
      offstage: on,
      child: OverflowBox(
        alignment: Alignment.topLeft,
        minWidth: size.width,
        maxWidth: size.width,
        minHeight: size.height,
        maxHeight: size.height,
        child: MediaQuery(
          data: on ? mq.copyWith(size: size) : mq,
          child: child,
        ),
      ),
    );
  }
}

/// [context] 아래 위젯을 모두 다시 그린다 (언어가 바뀌었을 때 한 번)
void _rebuildAll(BuildContext context) {
  void mark(Element e) {
    e.markNeedsBuild();
    e.visitChildren(mark);
  }

  (context as Element).visitChildren(mark);
}

/// 처음 실행이면 부모님 카메라 안내 → 친구 고르기·이름 짓기, 아니면 메인 화면
class RootGate extends StatelessWidget {
  const RootGate({super.key});

  /// 화면이 바뀌는 페이드 길이 (softRoute와 같다)
  static const fadeDuration = Duration(milliseconds: 260);

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    // 눈 지킴이: 홈·첫 실행 화면과 그 위에 올라오는 아이 화면(놀이터·단계 고르기·내 캐릭터·상점·
    // 꾸미기·놀이·결과)에서 카메라를 켠다. 설정·부모 확인·멈춤 화면이 뜨면 끈다.
    return EyeWatch(
      kind: EyeScreen.child,
      child: AnimatedSwitcher(
        duration: RootGate.fadeDuration,
        // 부모님 카메라 안내는 아이 화면보다 먼저 한 번 (끝나기 전에는 카메라를 열지 않는다)
        child: state.cameraNoticeNeeded
            ? CameraNoticeScreen(
                key: const ValueKey('cameraNotice'),
                onDone: state.answerCameraNotice,
              )
            : state.nicknameChosen
            ? const HomeScreen(key: ValueKey('home'))
            : ZodiacPickerScreen(
                key: const ValueKey('onboarding'),
                onboarding: true,
                // "아이 추가"로 왔으면 ← 로 그만두고 저장 없이 "누가 놀까요?"로 돌아간다
                onCancel: state.addingChild
                    ? () {
                        final nav = Navigator.of(context);
                        if (state.cancelAddChild()) {
                          nav.push(softRoute(const ChildrenScreen()));
                        }
                      }
                    : null,
              ),
      ),
    );
  }
}

/// 덮개(눈 지킴이 경고, 눈 쉬기, 쉬어 가기, "오늘은 여기까지!", 세로 창 안내)가 화면을 가리는 동안은 밑단을 멈춘다.
/// 덮개는 완전히 불투명해서 아래가 안 보이므로 계속 그릴 이유가 없다 (발열 줄이기).
///
/// - 뒤 화면: TickerMode를 꺼서 Flame 장면(`SceneGame.frozen` → 엔진 멈춤, 한 장도 안 그림),
///   캐릭터 숨쉬기, 애니메이션을 멈춘다.
/// - 공용 20fps 시계(`SlowClock.held`)를 멈춘다 (덮개 위 장식도 함께 멈춤).
/// - 배경 음악(`AudioService.musicHeld`)을 멈춘다. 음성 안내는 그대로 나온다.
/// 덮개가 사라지면 모두 되돌린다.
class _StillWhenCovered extends StatefulWidget {
  const _StillWhenCovered({required this.child});
  final Widget child;

  /// 지금 덮개가 화면을 가리고 있는지
  static bool covered(GameState s) =>
      s.playBlock != PlayBlock.none ||
      s.eye.alert != EyeAlert.none ||
      s.rotatedAway.value;

  @override
  State<_StillWhenCovered> createState() => _StillWhenCoveredState();
}

class _StillWhenCoveredState extends State<_StillWhenCovered> {
  GameState? _state;
  Listenable? _both;
  bool _covered = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = AppScope.read(context);
    if (identical(s, _state)) return;
    _both?.removeListener(_changed);
    _state = s;
    _both = Listenable.merge([s, s.eye, s.rotatedAway])..addListener(_changed);
    _changed();
  }

  void _changed() {
    final s = _state;
    if (s == null) return;
    final c = _StillWhenCovered.covered(s);
    if (c == _covered) return;
    _hold(s, c);
    if (mounted) setState(() {});
  }

  void _hold(GameState s, bool on) {
    _covered = on;
    SlowClock.instance.held = on;
    s.audio.musicHeld = on;
  }

  @override
  void dispose() {
    _both?.removeListener(_changed);
    final s = _state;
    if (s != null && _covered) _hold(s, false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      TickerMode(enabled: !_covered, child: widget.child);
}
