// 아이 셋이 있는 집 (테스트 파일 아님): test/children_test.dart와 test_preview가 함께 쓴다.
import 'package:alokdalok/character/zodiac.dart';
import 'package:alokdalok/services/audio_service.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/services/save_data.dart';
import 'package:alokdalok/services/storage_service.dart';

/// 아이 한 명의 저장값
SaveData childSave(String name, Zodiac zodiac, {int coins = 10, String? hat}) {
  final d = SaveData.initial()
    ..cameraNoticeSeen = true
    ..nickname = name
    ..nicknameChosen = true
    ..zodiac = zodiac
    ..coins = coins;
  if (hat != null) d.owned.add(hat);
  return d;
}

/// [kids]를 첫째부터 차례로 둔 기기. 지금 아이는 첫째.
Future<GameState> family(
  List<SaveData> kids, {
  StorageService? storage,
  DateTime Function()? now,
}) async {
  final store = storage ?? MemoryStorage();
  for (final (i, d) in kids.indexed) {
    await store.writeValue(StorageService.keyOf(i + 1), d.encode());
  }
  final s = GameState(storage: store, audio: RecordingAudio(), now: now);
  await s.load();
  return s;
}
