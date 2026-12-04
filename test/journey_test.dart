// 앱 전체를 아이와 부모님처럼 눌러서 끝까지 도는 점검.
// 첫 실행 → 친구·이름 → 홈 → 모든 놀이의 모든 단계(정답·오답) → 결과 → 상점·내 캐릭터 → 탈것 꾸미기
// → 설정(부모 확인, 백업·복원) → 다시 켜기. 예외·넘침·눌리지 않는 버튼·나갈 수 없는 화면이 있으면 실패한다.
import 'package:alokdalok/app.dart';
import 'package:alokdalok/data/item_catalog.dart';
import 'package:alokdalok/data/vehicles.dart';
import 'package:alokdalok/games/common/quiz_widgets.dart';
import 'package:alokdalok/games/game_entry.dart';
import 'package:alokdalok/l10n/l10n.dart';
import 'package:alokdalok/screens/home_screen.dart';
import 'package:alokdalok/screens/playground_screen.dart';
import 'package:alokdalok/screens/settings_screen.dart';
import 'package:alokdalok/screens/zodiac_picker_screen.dart';
import 'package:alokdalok/services/audio_service.dart';
import 'package:alokdalok/services/eye_guard.dart';
import 'package:alokdalok/services/game_state.dart';
import 'package:alokdalok/services/save_data.dart';
import 'package:alokdalok/services/storage_service.dart';
import 'package:alokdalok/shop/item_widgets.dart';
import 'package:alokdalok/vehicle/garage_screen.dart';
import 'package:alokdalok/vehicle/ride_view.dart';
import 'package:alokdalok/widgets/common.dart';
import 'package:alokdalok/widgets/parental_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// 카메라가 있지만 얼굴은 찾지 못하는 기기 (첫 실행 카메라 안내가 나오게)
class _Camera implements EyeSensor {
  @override
  bool keepCamera = true;
  @override
  String get mode => '';
  @override
  bool get supported => true;
  @override
  EyeDetectStats? get detectStats => null;
  @override
  double defaultDistanceCm(double size) => 1 / size;
  @override
  Future<FaceReading?> sampleOnce({
    Duration budget = EyeRules.windowBudget,
  }) async => null;
  @override
  Future<void> stop() async {}
}

class Journey {
  Journey(this.t, this.code);
  final WidgetTester t;
  final String code;
  final storage = MemoryStorage();
  late GameState s;

  /// 지금 어디쯤인지 (실패했을 때 알려 준다)
  String at = '';

  AppLocalizations get l => L10n.current;

  Future<void> pump([int ms = 500]) async {
    for (var left = ms; left > 0; left -= 125) {
      await t.pump(const Duration(milliseconds: 125));
      final e = t.takeException();
      if (e != null) fail('[$at] $e');
    }
  }

  Future<void> tap(Finder f, [String? what]) async {
    final now = f.hitTestable();
    if (now.evaluate().isEmpty) {
      final labels = [
        for (final p in t.widgetList<Pressable>(find.byType(Pressable)))
          p.semanticLabel,
      ];
      fail('[$at] 누를 수 없음: ${what ?? f} / 지금 있는 버튼: $labels');
    }
    await t.tap(now.first);
    await pump();
  }

  Finder button(String label) => find.byWidgetPredicate(
    (w) => w is Pressable && w.enabled && w.semanticLabel == label,
  );
  Future<void> press(String label) => tap(button(label), label);

  void here<T extends Widget>() =>
      expect(find.byType(T).hitTestable(), findsWidgets, reason: '[$at] $T');

  /// 앱을 (다시) 켠다
  Future<void> launch() async {
    await t.pumpWidget(const SizedBox());
    await pump();
    s = GameState(
      storage: storage,
      audio: RecordingAudio(),
      eyeGuard: EyeGuard(sensor: _Camera()),
    );
    await s.load();
    await t.pumpWidget(AlokdalokApp(key: UniqueKey(), state: s));
    await pump(800);
  }

  Future<void> firstRun() async {
    at = '첫 실행';
    await press(l.cameraNotice_later);
    await press(l.cameraNotice_ok);
    here<ZodiacPickerScreen>();
    await press(l.zodiac_groupDino);
    await press(l.common_nextPage);
    await tap(find.byType(ZodiacTile).last);
    await press(l.zodiac_choose);
    await t.enterText(find.byType(TextField), code == 'ko' ? '콩이' : 'Coco');
    await pump();
    await press(l.nickname_ok);
    await pump(1000);
    here<HomeScreen>();
    expect(s.nickname, code == 'ko' ? '콩이' : 'Coco');
  }

  /// 한 문제: [wrong]번 틀린 뒤 맞힌다
  Future<void> solve(dynamic game, GameKind kind, int wrong) async {
    final round = game.round;
    if (kind == GameKind.match) {
      final board = round.board;
      for (var i = 0; i < (board.cards.length as int); i++) {
        if (round.matched.contains(i) as bool) continue;
        final twin = board.twinOf(i) as int;
        await tap(find.byType(QuizTile).at(i));
        for (var j = 0; wrong > 0 && j < (board.cards.length as int); j++) {
          if (j == i || j == twin || (round.isDisabled(j) as bool)) continue;
          await tap(find.byType(QuizTile).at(j));
          wrong--;
        }
        await tap(find.byType(QuizTile).at(twin));
      }
      return;
    }
    final q = round.question;
    if (kind == GameKind.number) {
      final all = [...q.choices as List<int>];
      for (final c in all.where((c) => c != q.count).take(wrong)) {
        await press('$c');
        for (var i = 0; i < 80 && (game.counting as bool); i++) {
          await pump(500);
        }
        expect(game.counting, isFalse, reason: '[$at] 같이 세기가 끝나지 않음');
      }
      await press('${q.count}');
      return;
    }
    final answer = q.answerIndex as int;
    final n = find.byType(QuizTile).evaluate().length;
    for (var i = 0; wrong > 0 && i < n; i++) {
      if (i == answer) continue;
      await tap(find.byType(QuizTile).at(i));
      wrong--;
    }
    await tap(find.byType(QuizTile).at(answer));
  }

  /// 지금 놀이 화면을 끝(결과 화면)까지 논다
  Future<void> playSession(GameKind kind, int stage) async {
    final screen = find.byWidgetPredicate(
      (w) => w.runtimeType == gameScreen(kind, stage).runtimeType,
    );
    expect(screen, findsOneWidget, reason: '[$at]');
    final dynamic game = t.state(screen);
    expect((game.stage.id as int), stage, reason: '[$at]');
    for (var q = 0; game.summary == null; q++) {
      expect(q, lessThan(6), reason: '[$at] 끝나지 않음');
      await press(l.common_listenAgain);
      final round = game.round;
      await solve(game, kind, q % 3);
      for (
        var i = 0;
        i < 80 && game.summary == null && identical(round, game.round);
        i++
      ) {
        await pump(500);
      }
      if (game.summary == null) {
        expect(identical(round, game.round), isFalse, reason: '[$at] 멈춤');
      }
    }
    await pump(700);
  }

  Future<void> playAll() async {
    await press(l.home_playground);
    here<PlaygroundScreen>();
    for (final kind in GameKind.playable(code)) {
      at = '${kind.name} 단계 고르기';
      if (button(kind.title).evaluate().isEmpty) {
        await press(l.common_nextPage);
      }
      await press(kind.title);
      await press(l.stage_card(1));
      for (var stage = 1; stage <= kind.stageCount; stage++) {
        at = '${kind.name} $stage단계';
        if (stage == 1) {
          await press(l.game_pause);
          await press(l.game_resume);
        }
        await playSession(kind, stage);
        if (stage == 1) {
          at = '${kind.name} 또 하기';
          await press(l.home_replay);
          await playSession(kind, stage);
        }
        if (stage < kind.stageCount) await press(l.game_nextStage);
      }
      at = '${kind.name} 마지막 결과';
      await press(l.common_home);
      here<PlaygroundScreen>();
      expect(s.clearedStages(kind).length, kind.stageCount, reason: at);
    }
    at = '놀이터에서 나가기';
    await press(l.common_home);
    here<HomeScreen>();
    // 홈의 "또 하기" → 꾹 눌러 나가기
    at = '홈 또 하기';
    await tap(
      find.byWidgetPredicate(
        (w) => w is Pressable && w.semanticLabel == l.home_replay,
      ),
    );
    await press(l.game_pause);
    final hold = await t.startGesture(
      t.getCenter(find.byIcon(Icons.home_rounded).hitTestable().last),
    );
    await pump(1800);
    await hold.up();
    await pump();
    here<HomeScreen>();
  }

  Future<void> shopAndRide() async {
    at = '상점 옷';
    await press(l.home_shop);
    final items = ItemCatalog.byTheme(OutfitTheme.robot);
    for (final (i, item) in items.indexed) {
      await tap(find.byType(ItemTile).at(i));
      if (!s.owns(item.id)) {
        await press(l.shop_buyFor(item.price));
        await press(l.common_no);
        expect(s.owns(item.id), isFalse);
        await press(l.shop_buyFor(item.price));
        await press(l.common_yes);
      }
      expect(s.owns(item.id), isTrue, reason: '[$at] ${item.id}');
      if (s.equipped[item.slot] != item.id) await press(l.shop_putOn);
      expect(s.equipped[item.slot], item.id);
      await press(l.shop_takeOff);
      expect(s.equipped[item.slot], isNull);
      await press(l.shop_putOn);
    }
    at = '상점 테마 넘기기';
    for (var i = 0; i < 20; i++) {
      final next = button(l.common_nextPage).hitTestable();
      if (next.evaluate().isEmpty) break;
      await tap(next);
      await tap(find.byType(ItemTile).first);
    }
    while (button(l.common_prevPage).hitTestable().evaluate().isNotEmpty) {
      await press(l.common_prevPage);
    }
    at = '상점 탈것';
    await press(l.shop_vehicles);
    final v = Vehicles.all.firstWhere((v) => v.price > 0);
    await tap(find.byType(GoodsTile).at(Vehicles.all.indexOf(v)));
    if (!s.ownsVehicle(v.id)) {
      await press(l.shop_buyFor(v.price));
      await press(l.common_yes);
    }
    expect(s.ownsVehicle(v.id), isTrue);
    if (s.ride != v.id) await press(l.character_rideButton);
    expect(s.ride, v.id);
    at = '꾸미기';
    await press(l.character_decorateRide);
    here<GarageScreen>();
    final before = s.stickersOf(v.id).length;
    // 차체 위를 누를 때까지 (탈것마다 몸통 자리가 다르다)
    final ride = t.getRect(find.byType(RideView).hitTestable().first);
    for (final y in const [.3, .5, .7]) {
      for (final x in const [.35, .5, .65]) {
        if (s.stickersOf(v.id).length > before) break;
        await t.tapAt(ride.topLeft + Offset(ride.width * x, ride.height * y));
        await pump(250);
      }
    }
    expect(s.stickersOf(v.id).length, before + 1, reason: '[$at] 스티커');
    await press(l.garage_eraser);
    await press(l.garage_eraser);
    await press(l.garage_paint);
    await press(l.common_home);
    at = '상점 나가기';
    await press(l.common_home);
    here<HomeScreen>();

    at = '내 캐릭터';
    await press(l.home_character);
    await tap(find.byType(ItemTile).first);
    await tap(find.byType(ItemTile).first);
    await press(l.settings_changeNickname);
    await press(l.common_back);
    await press(l.character_changeFriend);
    await press(l.settings_change);
    await press(l.shop_vehicles);
    await press(l.character_getOff);
    expect(s.ride, isNull);
    await press(l.character_ride);
    expect(s.ride, v.id);
    await press(l.common_home);
    here<HomeScreen>();
  }

  Future<void> settings() async {
    at = '설정';
    await press(l.settings_title);
    await press(l.common_close);
    here<HomeScreen>();
    await press(l.settings_title);
    final q = t.widget<Text>(find.byKey(ParentalGate.questionKey)).data!;
    for (final d in '${ParentalGate.answerOf(q)}'.split('')) {
      await tap(
        find.descendant(of: find.byType(ParentalGate), matching: find.text(d)),
      );
    }
    here<SettingsScreen>();
    at = '백업';
    await _scrollTo(l.settings_backupMake);
    await press(l.settings_backupMake);
    await press(l.settings_copy);
    await press(l.common_close);
    final coins = s.coins;
    final owned = {...s.equipped};
    await s.rewardCorrect(firstTry: true);
    s.resetOutfit();
    await pump();
    at = '복원';
    await press(l.settings_backupRestore);
    await t.enterText(find.byType(TextField).last, 'ALOK1-엉터리');
    await _scrollTo(l.settings_restore);
    await press(l.settings_restore);
    expect(find.byType(Dialog), findsOneWidget, reason: '틀린 글자는 받지 않는다');
    await _scrollTo(l.settings_paste);
    await press(l.settings_paste);
    await _scrollTo(l.settings_restore);
    await press(l.settings_restore);
    expect(find.byType(Dialog), findsNothing);
    expect(s.coins, coins);
    expect(s.equipped, owned);
    await pump(5000);
    at = '설정 나가기';
    await t.drag(
      find.byType(Scrollable).hitTestable().first,
      const Offset(0, 6000),
    );
    await pump();
    final back = button(l.common_back).hitTestable().evaluate().isNotEmpty
        ? l.common_back
        : l.common_home;
    await press(back);
    here<HomeScreen>();
  }

  Future<void> _scrollTo(String label) async {
    await t.ensureVisible(button(label).last);
    await pump();
  }

  Future<void> restart() async {
    at = '다시 켜기';
    final saved = SaveData.decode(storage.raw).encode();
    await launch();
    here<HomeScreen>();
    expect(SaveData.decode(storage.raw).encode(), saved);
    for (final k in GameKind.playable(code)) {
      expect(s.clearedStages(k).length, k.stageCount);
    }
  }
}

void main() {
  setUp(() => WidgetController.hitTestWarningShouldBeFatal = true);
  tearDown(() {
    WidgetController.hitTestWarningShouldBeFatal = false;
    L10n.use(AppLanguage.fallback);
  });

  for (final size in const [Size(568, 320), Size(844, 390), Size(1280, 800)]) {
    for (final code in const ['ko', 'en']) {
      testWidgets('처음부터 끝까지 ${size.width.toInt()} $code', (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        String? clip;
        t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (c) async {
            if (c.method == 'Clipboard.setData') {
              clip = (c.arguments as Map)['text'] as String;
            }
            return c.method == 'Clipboard.getData' ? {'text': clip} : null;
          },
        );
        final j = Journey(t, code);
        j.storage.raw = (SaveData.decode(null)..language = code).encode();
        await j.launch();
        await j.firstRun();
        await j.playAll();
        await j.shopAndRide();
        await j.settings();
        await j.restart();
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 10));
      });
    }
  }
}
