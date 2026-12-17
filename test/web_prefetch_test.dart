// 웹 녹음 미리 받기·오프라인 준비 (2026-12 테스터 보고: 수백 개 동시 요청, 503, 서비스 워커 등록 실패, 첫 로딩 빈 화면)
import 'dart:convert';
import 'dart:io';

import 'package:alokdalok/l10n/en/voice_lines_en.dart';
import 'package:alokdalok/l10n/ko/voice_lines_ko.dart';
import 'package:alokdalok/l10n/l10n.dart';
import 'package:alokdalok/screens/settings_screen.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/services/voice_lines.dart';
import 'package:alokdalok/services/voice_prefetch.dart';
import 'package:alokdalok/services/web_offline.dart';
import 'package:alokdalok/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'l10n_screens.dart';

VoicePack _pack(String code) {
  final raw = File('assets/voice/$code/manifest.json').readAsStringSync();
  final map = (jsonDecode(raw) as Map).cast<String, String>();
  return VoicePack(map, folder: VoicePack.folderOf(code));
}

void main() {
  tearDown(() => L10n.use(AppLanguage.fallback));

  test('놀이별 문장을 합치면 전체 문장 목록과 같다 (목록·녹음은 그대로)', () {
    for (final (all, part) in [
      (KoVoiceLines.sentences(), KoVoiceLines.sentences),
      (EnVoiceLines.sentences(), EnVoiceLines.sentences),
    ]) {
      final joined = {for (final g in GameKind.values) ...part(game: g)};
      expect(joined, everyElement(isIn(all)));
      expect(joined.length, greaterThan(all.length * .9));
    }
  });

  test('숫자 놀이에 들어가면 그 놀이의 녹음 파일을 먼저 받는다 (지금 언어 것만)', () {
    for (final code in ['ko', 'en']) {
      final pack = _pack(code);
      final number = gameVoiceAssets(pack, GameKind.number, code);
      final color = gameVoiceAssets(pack, GameKind.color, code);
      expect(number, isNotEmpty, reason: code);
      expect(number, everyElement(startsWith('voice/$code/v')));
      expect(number.toSet(), everyElement(isIn(pack.assets.toSet())));
      // 놀이마다 다르고, 전체보다 훨씬 적다
      expect(number.toSet(), isNot(color.toSet()));
      expect(number.length, lessThan(pack.files.length));
      // "숫자 놀이 문제 문장" 하나가 실제로 들어 있다
      final q =
          (code == 'ko'
                  ? KoVoiceLines.sentences(game: GameKind.number)
                  : EnVoiceLines.sentences(game: GameKind.number))
              .first;
      expect(number, containsAll(pack.plan(q)!.map((c) => c.asset)));
    }
  });

  test('셈·시계·동전·한글 놀이도 자기 문장이 있다', () {
    final pack = _pack('ko');
    for (final g in [
      GameKind.sum,
      GameKind.clock,
      GameKind.money,
      GameKind.hangul,
    ]) {
      expect(
        gameVoiceAssets(pack, g, 'ko').length,
        greaterThan(KoVoiceLines.fixed.length ~/ 4),
        reason: '$g',
      );
    }
  });

  test('오프라인 준비 퍼센트: 다 받기 전에는 100이 되지 않는다', () {
    expect(
      const OfflineStatus(OfflineState.loading, done: 0, total: 0).percent,
      0,
    );
    expect(
      const OfflineStatus(OfflineState.loading, done: 1, total: 3).percent,
      33,
    );
    expect(
      const OfflineStatus(OfflineState.loading, done: 999, total: 1000).percent,
      99,
    );
    expect(
      const OfflineStatus(OfflineState.ready, done: 10, total: 10).percent,
      100,
    );
  });

  for (final code in ['ko', 'en']) {
    testWidgets('$code: 부모님 화면에 오프라인 사용 준비 상태가 글자로 보인다 (웹)', (t) async {
      final s = await l10nState(code);
      final l = lookupAppLocalizations(Locale(code));
      final states = [
        const OfflineStatus(OfflineState.loading, done: 42, total: 100),
        const OfflineStatus(OfflineState.ready, done: 100, total: 100),
        const OfflineStatus(OfflineState.unavailable),
      ];
      var i = 0;
      await t.pumpWidget(
        l10nApp(
          s,
          Material(
            child: Builder(
              builder: (c) => OfflineStatusNote(
                web: true,
                read: (locale) async {
                  expect(locale, AppScope.read(c).audio.locale);
                  return states[i];
                },
              ),
            ),
          ),
          code,
        ),
      );
      await t.pump();
      await t.pump();
      expect(find.text(l.settings_offlineLoading(42)), findsOneWidget);
      i = 1;
      await t.pump(const Duration(seconds: 2));
      await t.pump();
      expect(find.text(l.settings_offlineReady), findsOneWidget);
      i = 2;
      await t.pump(const Duration(seconds: 2));
      await t.pump();
      expect(find.text(l.settings_offlineUnavailable), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('앱(안드로이드·iOS)에서는 오프라인 줄이 없다', (t) async {
    final s = await l10nState('ko');
    await t.pumpWidget(
      l10nApp(s, const Material(child: OfflineStatusNote(web: false)), 'ko'),
    );
    await t.pump(const Duration(seconds: 3));
    expect(find.byType(Text), findsNothing);
  });

  group('웹 파일 약속', () {
    final sw = File('web/offline_sw.js').readAsStringSync();
    final page = File('web/offline.js').readAsStringSync();
    final index = File('web/index.html').readAsStringSync();
    final boot = File('web/flutter_bootstrap.js').readAsStringSync();

    test('서비스 워커 설치는 녹음 음성을 받지 않고, 2개씩만, 실패하면 다시 받는다', () {
      expect(sw, contains('const PARALLEL = 2;'));
      expect(sw, contains('const RETRIES = 3;'));
      expect(sw, contains("!f.startsWith(VOICE)"));
      // 화면이 받은 파일을 확인해 캐시에 담는다 (같은 파일을 두 번 받지 않게)
      expect(sw, contains('keep('));
      expect(sw, contains("data.type !== 'status'"));
    });

    test('등록은 첫 화면 뒤에, 하위 경로(/alokdalok/) 기준으로, 실패해도 앱은 그대로', () {
      expect(boot, isNot(contains('serviceWorker.register')));
      expect(page, contains("'flutter-first-frame'"));
      expect(page, contains("new URL('offline_sw.js', document.baseURI)"));
      expect(page, contains("phase = 'failed'"));
      expect(
        index.indexOf('<script src="offline.js">'),
        allOf(
          isPositive,
          lessThan(index.indexOf('<script src="flutter_bootstrap.js"')),
        ),
      );
    });

    test('첫 로딩 화면: 앱과 같은 바탕색, 첫 장면이 그려지면 걷는다', () {
      expect(index, contains('id="loading"'));
      expect(
        RegExp(
          r'#loading \{[^}]*background: #e6f4fc',
          dotAll: true,
        ).hasMatch(index),
        isTrue,
      );
      expect(index, contains('<svg'));
      expect(index, contains("addEventListener('flutter-first-frame'"));
      expect(index, contains('prefers-reduced-motion'));
      // 안전 영역 장치는 그대로
      expect(index, contains('id="safe-area-probe"'));
      expect(index, contains('safeArea='));
    });
  });
}
