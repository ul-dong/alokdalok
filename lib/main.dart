import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'character/friend_art.dart';
import 'core/credits.dart';
import 'data/vehicles.dart';
import 'l10n/l10n.dart';
import 'services/audio_service.dart';
import 'services/device_heat.dart';
import 'services/game_state.dart';
import 'services/perf_monitor.dart';
import 'services/storage_service.dart';
import 'vehicle/vehicle_art.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 렉·터치 진단 (설정 '부모님께'를 길게 누르면 보이는 칸): 프레임 시간과 최근 누름
  PerfMonitor.instance.start();

  // 번들 글꼴(Jua, SIL OFL 1.1)·녹음 목소리 합성 모델(한국어 Qwen3-TTS, Apache-2.0 · 영어 Supertonic 3, OpenRAIL-M) 라이선스를 앱 라이선스 화면에 등록
  registerLicenses();

  // 가로 화면 전용 (아이가 화면을 가까이 들여다보지 않도록). 웹은 세로일 때 돌려 달라는 안내를 띄운다.
  if (!kIsWeb) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    // 기기 열·절전·배터리 (눈 지킴이 창 주기 백오프). 웹은 열 정보가 없다.
    unawaited(DeviceHeat.instance.bind());
  }

  final audio = DeviceAudio();
  final state = GameState(storage: PrefsStorage(), audio: audio);
  await state.load();
  // 녹음 팩·기기 음성을 처음부터 맞는 언어로 연다 (앱이 뜬 뒤에는 MaterialApp이 다시 알려 준다)
  state.applyLocale(
    AppLanguage.resolve(
      state.language,
      WidgetsBinding.instance.platformDispatcher.locales,
    ),
  );
  await audio.init();
  // 내 친구 그림(서 있는 그림·앉은 그림)을 미리 풀어 둔다: 첫 화면에서 친구가 비어 보이지 않게.
  // 웹에서 느리게 받아지면 오래 기다리지 않는다 (풀리는 대로 다시 그린다).
  // 타고 있는 탈것 그림도 함께 (나머지 탈것은 화면에 나올 때 풀린다)
  final ride = state.ride == null ? null : Vehicles.byId(state.ride!);
  await Future.wait([
    FriendArt.preload(
      [state.zodiac],
      sit: true,
      look: state.lookOf(state.zodiac),
    ),
    if (ride != null) VehicleArt.preload([ride.kind]),
  ]).timeout(const Duration(seconds: 3), onTimeout: () => const []);

  runApp(AlokdalokApp(state: state));
}
