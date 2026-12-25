// 놀이터 쪽 넘기기 화살표: 아이폰 사파리에서 "화살표 인식이 잘 안 된다"는 의견으로 고친 것.
// - 누르는 칸은 그림보다 넉넉하고(72px 이상) 다른 버튼·놀이 칸과 겹치지 않는다.
// - 가운데든 가장자리든 한 번 누르면 바로 넘어간다.
// - 꾹 눌렀다 떼도 넘어간다 (예전에는 0.4초 넘게 누르면 길게 누르기가 이겨서 "더 있어요"만 말하고 멈췄다).
import 'package:alokdalok/core/app_theme.dart';
import 'package:alokdalok/l10n/l10n.dart';
import 'package:alokdalok/screens/playground_screen.dart';
import 'package:alokdalok/services/audio_service.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/widgets/common.dart';
import 'package:alokdalok/widgets/paged_grid.dart';
import 'package:alokdalok/widgets/screen_fit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'l10n_screens.dart';

import 'package:alokdalok/theme/app_widgets.dart';

bool _onPage2(WidgetTester t) => find
    .byWidgetPredicate((w) => w is PlaygroundRide && w.kind == GameKind.hangul)
    .evaluate()
    .isNotEmpty;

void main() {
  tearDown(() => L10n.use(AppLanguage.fallback));

  // (화면 크기, 안전 영역) — 마지막 둘은 아이폰 사파리 가로(주소창 있음)와 홈 화면 웹앱
  const cases = [
    (Size(568, 320), EdgeInsets.zero),
    (Size(844, 390), EdgeInsets.zero),
    (Size(1280, 800), EdgeInsets.zero),
    (Size(874, 339), EdgeInsets.fromLTRB(62, 0, 62, 20)),
    (Size(874, 402), EdgeInsets.fromLTRB(62, 0, 62, 20)),
  ];

  Future<GameState> open(WidgetTester t, Size size, EdgeInsets pad) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    final fake = FakeViewPadding(
      left: pad.left,
      top: pad.top,
      right: pad.right,
      bottom: pad.bottom,
    );
    t.view.padding = fake;
    t.view.viewPadding = fake;
    addTearDown(t.view.reset);
    final s = await l10nState('ko');
    L10n.use(const Locale('ko'));
    await t.pumpWidget(
      AppScope(
        state: s,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          locale: const Locale('ko'),
          supportedLocales: AppLanguage.supported,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          // 앱과 같이: 높이 340 미만이면 통째로 줄인다
          builder: (context, child) => MinHeightScaler(child: child!),
          home: const PlaygroundScreen(),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 800));
    return s;
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
  }

  for (final (size, pad) in cases) {
    final name =
        '${size.width.toInt()}x${size.height.toInt()}'
        '${pad == EdgeInsets.zero ? '' : ' 안전 영역'}';

    testWidgets('놀이터 화살표 $name: 넉넉한 칸, 겹치지 않음', (t) async {
      await open(t, size, pad);
      expect(t.takeException(), isNull);
      final arrow = t.getRect(find.byType(PageArrow));
      // 실제 화면에서 72px 이상 (낮은 화면은 통째로 줄어든다)
      expect(arrow.shortestSide, greaterThanOrEqualTo(72));
      // 안전 영역 안
      expect(arrow.left, greaterThanOrEqualTo(pad.left - .5));
      expect(arrow.right, lessThanOrEqualTo(size.width - pad.right + .5));
      expect(arrow.bottom, lessThanOrEqualTo(size.height - pad.bottom + .5));
      // 놀이 칸·홈 버튼·동전 표시와 겹치지 않는다
      for (final e in find.byType(PlaygroundRide).evaluate()) {
        expect(
          arrow.overlaps(t.getRect(find.byWidget(e.widget))),
          isFalse,
          reason: '${(e.widget as PlaygroundRide).kind.name}와 겹침',
        );
      }
      expect(arrow.overlaps(t.getRect(find.byType(AppIconButton))), isFalse);
      expect(arrow.overlaps(t.getRect(find.byType(CountBadge))), isFalse);
      await close(t);
    });

    testWidgets('놀이터 화살표 $name: 가운데·가장자리·꾹 누르기 모두 넘어간다', (t) async {
      await open(t, size, pad);
      final next = find.byType(PageArrow);
      Rect r() => t.getRect(next);

      // 1) 가운데
      await t.tapAt(r().center);
      await t.pump(const Duration(milliseconds: 400));
      expect(_onPage2(t), isTrue, reason: '가운데 누르기');
      // 앞 쪽 화살표: 노란 동그라미 밖, 누르는 칸 가장자리 (왼쪽 위 모서리 가까이)
      await t.tapAt(r().topLeft + const Offset(4, 4));
      await t.pump(const Duration(milliseconds: 400));
      expect(_onPage2(t), isFalse, reason: '앞 쪽 화살표 가장자리');

      // 2) 다음 쪽 화살표 가장자리 (오른쪽 아래 모서리 가까이·왼쪽 끝 가까이)
      await t.tapAt(r().bottomRight - const Offset(4, 4));
      await t.pump(const Duration(milliseconds: 400));
      expect(_onPage2(t), isTrue, reason: '다음 쪽 화살표 오른쪽 아래 가장자리');
      await t.tapAt(r().center);
      await t.pump(const Duration(milliseconds: 400));
      expect(_onPage2(t), isFalse);
      await t.tapAt(r().centerLeft + const Offset(3, 0));
      await t.pump(const Duration(milliseconds: 400));
      expect(_onPage2(t), isTrue, reason: '다음 쪽 화살표 왼쪽 가장자리');

      // 3) 꾹 눌렀다 떼기 (1.2초) — 길게 누르기에 먹히지 않는다
      final g = await t.startGesture(r().center);
      await t.pump(const Duration(milliseconds: 1200));
      await g.up();
      await t.pump(const Duration(milliseconds: 400));
      expect(_onPage2(t), isFalse, reason: '앞 쪽 화살표 꾹 누르기');
      final g2 = await t.startGesture(r().center);
      await t.pump(const Duration(milliseconds: 1200));
      // 손가락이 조금 미끄러져도
      await g2.moveBy(const Offset(10, 8));
      await t.pump(const Duration(milliseconds: 100));
      await g2.up();
      await t.pump(const Duration(milliseconds: 400));
      expect(_onPage2(t), isTrue, reason: '다음 쪽 화살표 꾹 누르기');
      await close(t);
    });
  }

  testWidgets('놀이터 화살표: 한 번 누르면 넘기면서 안내 말을 함께 한다', (t) async {
    final s = await open(t, const Size(844, 390), EdgeInsets.zero);
    final audio = s.audio as RecordingAudio;
    audio.spoken.clear();
    await t.tap(find.byType(PageArrow));
    await t.pump(const Duration(milliseconds: 400));
    expect(_onPage2(t), isTrue);
    expect(audio.spoken, [L10n.current.playground_moreSay]);
    await close(t);
  });
}
