// AI 합성 음성 고지 (영어 Supertonic 3, OpenRAIL-M: 기계가 만든 소리임을 밝혀야 한다. 한국어 Qwen3-TTS(Apache-2.0)도 함께 밝힌다).
// 부모님 화면(설정 '부모님께')에 글자로만 있고, 아이 화면·음성에는 없다. 라이선스 화면에도 고지 + 라이선스 글.
import 'dart:io';

import 'package:alokdalok/core/credits.dart';
import 'package:alokdalok/l10n/l10n.dart';
import 'package:alokdalok/screens/settings_screen.dart';
import 'package:alokdalok/services/audio_service.dart';
import 'package:alokdalok/services/voice_lines.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'l10n_screens.dart';

const _ko =
    '앱의 목소리는 AI로 합성한 음성입니다(한국어: Qwen3-TTS, Alibaba Qwen · 영어: Supertonic, Supertone). 실제 사람의 목소리가 아닙니다.';
const _en =
    "The app's voice is AI-generated speech (Korean: Qwen3-TTS by Alibaba Qwen; English: Supertonic by Supertone), not a real person's voice.";

Future<void> _settle(WidgetTester t, [int n = 15]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  tearDown(() => L10n.use(AppLanguage.fallback));

  for (final (code, text) in [('ko', _ko), ('en', _en)]) {
    testWidgets('$code: 설정 \'부모님께\'에 AI 합성 음성 고지가 글자로 있고, 말하지 않는다', (t) async {
      t.view.physicalSize = const Size(844, 390);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = await l10nState(code);
      await t.pumpWidget(l10nApp(s, const SettingsScreen(), code));
      await _settle(t);
      final notice = find.text(text, skipOffstage: false);
      await t.scrollUntilVisible(
        notice,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await _settle(t, 3);
      expect(notice, findsOneWidget);
      expect(t.takeException(), isNull);
      final spoken = (s.audio as RecordingAudio).spoken;
      expect(
        spoken.where((l) => l.contains('Supertonic') || l.contains('Qwen')),
        isEmpty,
      );
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 3));
    });
  }

  test('고지 문장은 녹음 문장 목록에 없다 (부모님 화면은 글자만)', () {
    for (final code in VoiceLines.locales) {
      final lines = VoiceLines.forLocale(code);
      expect(
        lines.where(
          (l) =>
              l.contains('Supertonic') ||
              l.contains('Qwen') ||
              l.contains('AI'),
        ),
        isEmpty,
        reason: code,
      );
    }
  });

  for (final code in ['ko', 'en']) {
    testWidgets('$code: 아이 화면에는 고지가 보이지 않는다', (t) async {
      t.view.physicalSize = const Size(844, 390);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      for (final sc in l10nScreens.where((e) => !e.name.startsWith('settings'))) {
        final s = await l10nState(code);
        await sc.setup?.call(s);
        await t.pumpWidget(l10nApp(s, sc.build(), code));
        await _settle(t, sc.wait);
        for (final w in ['Supertonic', 'Qwen']) {
          expect(
            find.textContaining(w, skipOffstage: false),
            findsNothing,
            reason: sc.name,
          );
        }
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 3));
      }
    });
  }

  test('고지는 설정 화면 코드에서만 쓴다', () {
    final users = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && !f.path.contains('/gen/'))
        .where((f) => f.readAsStringSync().contains('l10n.settings_note6'))
        .map((f) => f.path.replaceAll(r'\', '/'))
        .toList();
    expect(users, ['lib/screens/settings_screen.dart']);
  });

  testWidgets('라이선스 화면에 Supertonic·Qwen3-TTS 고지와 라이선스가 등록된다', (t) async {
    registerLicenses();
    final entries = await t.runAsync(() => LicenseRegistry.licenses.toList());
    final st = entries!.where(
      (e) => e.packages.contains(supertonicLicenseName),
    );
    expect(st, hasLength(1));
    final text = st.single.paragraphs.map((p) => p.text).join('\n');
    expect(text, contains('AI-generated voice notice'));
    expect(text, contains('AI 합성 음성'));
    expect(text, contains('Supertone'));
    expect(text, contains('Open RAIL-M'));
    expect(text, contains('machine generated'));
    expect(entries.any((e) => e.packages.contains('Jua font')), isTrue);
    // 한국어 목소리: Qwen3-TTS 고지 + Apache-2.0 (같은 등록에서 확인: 등록은 한 번만)
    final q = entries.where((e) => e.packages.contains(qwenTtsLicenseName));
    expect(q, hasLength(1));
    final qt = q.single.paragraphs.map((p) => p.text).join('\n');
    expect(qt, contains('AI-generated voice notice'));
    expect(qt, contains('AI 합성 음성'));
    expect(qt, contains('Qwen3-TTS'));
    expect(qt, contains('Alibaba Cloud'));
    expect(qt, contains('Apache License'));
    expect(qt, contains('Version 2.0'));
  });

  test('라이선스 글 파일이 에셋 폴더에 있다', () {
    expect(File(supertonicLicenseAsset).existsSync(), isTrue);
    expect(File(qwenTtsLicenseAsset).existsSync(), isTrue);
    expect(File(juaLicenseAsset).existsSync(), isTrue);
    expect(File('pubspec.yaml').readAsStringSync(), contains('assets/licenses/'));
  });
}
