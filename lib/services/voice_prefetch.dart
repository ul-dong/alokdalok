// 웹: 놀이에 들어갈 때 그 놀이에서 나올 녹음 조각을 먼저 받기 위한 목록.
import '../l10n/en/voice_lines_en.dart';
import '../l10n/ko/hangul_letters.dart';
import '../l10n/ko/voice_lines_ko.dart';
import '../l10n/phrases.dart';
import '../l10n/play_lines.dart';
import 'game_state.dart' show GameKind;
import 'voice_lines.dart';

/// [kind] 놀이에서 [locale] 언어로 나올 수 있는 문장 (자주 쓰는 칭찬·안내 문장 포함)
List<String> gameVoiceLines(GameKind kind, String locale) {
  final en = locale == 'en';
  return {
    ...(en ? EnVoiceLines.fixed() : KoVoiceLines.fixed),
    ...(en
        ? EnVoiceLines.sentences(game: kind)
        : KoVoiceLines.sentences(game: kind)),
    ...playLines(en ? Phrases.en : Phrases.ko, game: kind),
    if (kind == GameKind.hangul && !en) ...HangulLetter.voiceLines(),
  }.toList();
}

/// [kind] 놀이의 녹음 파일 (assets/ 아래 경로, 예: voice/ko/v0766.mp3). 앞에 나오는 문장의 파일이 먼저.
List<String> gameVoiceAssets(VoicePack pack, GameKind kind, String locale) {
  final out = <String>{};
  for (final line in gameVoiceLines(kind, locale)) {
    for (final c in pack.plan(line) ?? const <VoiceClip>[]) {
      out.add(c.asset);
    }
  }
  return out.toList();
}
