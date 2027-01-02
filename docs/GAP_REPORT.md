# 사양 대비 코드 차이 (GAP REPORT)

- 기준 사양: `docs/MASTER_PROMPT.md` (2026-10-21, iOS 정식 포함)
- 기준 코드: 커밋 b7d9f24 (2026-12-04 문서 점검). 처음 기준선은 2026-10-21 05:04 스냅샷(첫 커밋 `기준선`)
- 기준선 이후 GitHub 웹 빌드에만 있던 기능(놀이터 화면, 모양·크기·짝 놀이, 부모 확인, 놀이 시간·눈 쉬기, ALOK1- 백업, 버튼 이름 읽기, 기차·열기구 + 저장 옮기기, 탈것 방향, 꾹 눌러 나가기)은 트랙 A~D에서 모두 다시 만들었다.
- 표기: **있음** / **부분** / **없음**

## 검증 결과

| 항목 | 결과 |
|---|---|
| `flutter pub get` | 성공 (13개 패키지 상위 버전 있음, 제약상 미적용) |
| `flutter analyze` | 한글 경로에서 분석 서버 크래시(JSON FormatException). ASCII 경로 복사본에서 **No issues found** |
| 통합 마무리 (2026-10-22) | `flutter test` **323개 전부 통과**, `flutter analyze` **0건** (이 경로는 ASCII라 바로 실행), `flutter test test_preview --update-goldens` **131개 통과** (568×320·844×390·1280×800 주요 화면 그림 확인). 빌드 3종은 11장 참고 |
| 짝 맞추기 짧게 (2026-10-22, match5) | `flutter test` **440개 전부 통과**, `flutter analyze` **0건**, `flutter test test_preview --update-goldens` **197개 통과** (game_match_1~5 × 568·844·1280, 결과 화면 5문제·3장) |
| 홈·놀이터 진입 개선 (2026-11-13, home3) | `flutter test` **513개 전부 통과**, `flutter analyze` **0건**, `flutter test test_preview --update-goldens` **218개 통과** (홈 기록 있음·없음, 놀이터 568·844·1280, `playground_items.png`), 터치 칸 감사 통과. 문장 목록 1044 = manifest 1044 = mp3 1044 |
| 렉·터치 점검 (2026-11-14, perf) | `flutter test` **540개 전부 통과**, `flutter analyze` **0건**, `flutter test test_preview --update-goldens` **225개 통과** (`settings_perf_diag_*` 렉·터치 진단 칸). 홈 1초 다시 그리기 2880 → 172 (`test/perf_test.dart`), 웹 얼굴 인식은 Web Worker(`web/eye_worker.js`), 웹 녹음 조각은 최근 48개만 풀어 둠 |
| 부모님 카메라 안내 (2026-11-15, consent) | `flutter test` **786개 전부 통과** (`test/camera_notice_test.dart` 22개 추가), `flutter analyze` **0건**, `flutter test test_preview --update-goldens` **430개 통과** (`shots/camera_notice_<ko·en>_<ask·later·denied·settings>_<568·844·1280>.png`, `l10n_<ko·en>_camera_notice*`). `flutter build apk --debug`, `flutter build ios --simulator` 성공 |
| 1회 해금 골격 (2026-11-15, monet) | `flutter test` **845개 전부 통과** (`test/billing_test.dart` 59개 추가, 플래그 꺼짐에서 기존 786개는 저장 버전 숫자 3곳·부모 화면 허용 목록 1곳만 고침), `flutter analyze` **0건**, `flutter test test_preview --update-goldens` **466개 통과** (`shots/billing_<stage·shop·unlock_*·settings_*>_*.png`). release AAB 매니페스트: INTERNET·AD_ID 없음, BILLING 추가 |
| 문서 점검 (2026-12-04, docs1) | 코드 변경 없음. `flutter test` **845개 전부 통과**, `flutter analyze` **0건**, `flutter test test_preview --update-goldens` **466개 통과**. README와 코드의 차이는 17장 |
| 디자인 1·2단계 + 전체 점검·말 안내 (2026-12-04, polish1) | `flutter test` **908개 전부 통과**, `flutter analyze` **0건**, `flutter test test_preview --update-goldens` **587개 통과**. 자세한 것은 18장 |
| 점검 수정 (2026-10-22, release2) | `flutter test` **395개 전부 통과**, `flutter analyze` **0건**, `flutter test test_preview --update-goldens` **187개 통과**. 문장 목록 577 = manifest 577 = mp3 577 (14장) |
| 기준선 `flutter test` (test/) | **120개 전부 통과** (소스상 `test`/`testWidgets` 72곳: state 33·widget 19·logic 14·eye_guard 6, 화면 크기 반복 포함 실행 120건). 사양 목표 142 |
| 기준선 `flutter test test_preview` | 그대로 돌리면 9 통과 / 32 실패 (골든 비교: `shots/` 없음 + 저장된 PNG 픽셀 차이). 미리보기 생성기이므로 `--update-goldens`로 돌리면 **41개 전부 통과** |

## 1. 화면 구성과 흐름

| 사양 | 상태 | 현재 코드 / 메모 |
|---|---|---|
| 첫 실행: 친구 고르기 → 이름 짓기 → 이후 홈 | 있음 | `lib/app.dart` RootGate, `screens/zodiac_picker_screen.dart`, `screens/nickname_screen.dart` |
| 첫 실행 부모님 카메라 안내 → 그 뒤에 카메라 권한 (2026-11-15 사용자 결정) | 있음 | `screens/camera_notice_screen.dart`: 친구 고르기보다 **앞에** 한 번(설치하고 처음 여는 사람은 대개 부모님, 아이가 친구를 고른 뒤면 아이 혼자 누르기 쉬움), 글자만(음성·캐릭터 없음). [허용하고 시작] → `EyeGuard.requestAccess`가 이때 처음 카메라 창을 열어 OS·브라우저 권한 창을 띄움. [나중에]·거절 → 눈 지킴이만 끔(`eyeGuardOn=false`) + "설정에서 다시 켤 수 있어요" 안내, 다시 묻지 않음. 안내 전에는 `GameState._eyeEnabled`(= `eyeGuardOn && cameraNoticeSeen`)가 false라 카메라를 열지 않고, 안내 화면은 `EyeScreen.parent`. 설정에서 켤 때 안내로 허용한 적이 없으면 같은 안내([허용하고 켜기])를 다시 띄움. 눈 지킴이를 못 쓰는 기기(데스크톱 등)는 안내 없음. 저장 v9. `test/camera_notice_test.dart` |
| 홈: 맨 위 큰 자리 "또 하기"(마지막 놀이·단계), 아래 줄 놀이터 가기·내 캐릭터·꾸미기 상점. 기록이 없으면 시안3 배치(왼쪽 친구, 가운데 큰 놀이터 가기, 오른쪽 내 캐릭터·꾸미기 상점) | 있음 (2026-11-13, 시안3 2026-12-24) | `screens/home_screen.dart`. 또 하기는 내 캐릭터 + 놀이 내용물 그림(`PlayItemPainter`), 누르면 말 없이 `gameScreen(kind, replayStage)`로 바로(잠겨 있으면 열린 단계 중 가장 높은 단계), 길게 누르면 "숫자 놀이야!". 마지막 놀이는 놀이 화면이 열릴 때 `GameState.rememberPlay`로 저장(`SaveData.lastGame/lastStage`, 저장 버전 7). 나머지 버튼은 누르면 이름을 말함. 내 가방(`bag_screen.dart`)은 홈에서 빠짐(내 캐릭터 화면이 같은 일을 함), 탈것 꾸미기는 내 캐릭터 → 탈것 탭에서 |
| 홈 구석 작은 톱니바퀴 → 부모 확인 → 설정 | 있음 | 톱니바퀴(60px) → `confirmParent(context)`(트랙 C `widgets/parental_gate.dart`) 통과하면 설정 (`HomeScreen._openSettings`) |
| 놀이터 화면 (놀이 내용물 그림 5개, 이름표, 깬 단계만큼 별, 내 캐릭터 서 있음) | 있음 (2026-11-13 그림 바꿈) | `screens/playground_screen.dart` + `playground_art.dart` `PlayItemPainter`(1·2·3 계단 미끄럼틀, 풍선 다발, 도형 블록, 큰 공·작은 공, 양말 한 켤레). 짧게 누르면 "숫자 놀이!" → 단계 고르기 → 놀이 |
| 길게 누르기(400ms) = 놀이 이름 듣기 | 있음 (2026-11-13) | `widgets/common.dart` `LongPress.sayName`(400ms 상수), `Pressable.onLongPress`. 놀이터 그림·홈 또 하기. 음성 5개 "숫자 놀이야!", "색깔 놀이야!", "모양 놀이야!", "크기 놀이야!", "짝 맞추기야!"(`GameKind.nameLine`) |
| 단계 고르기: 카드에 문제 그림 + 계절 아이콘, 아래 골인 길 | 있음 | `screens/stage_picker.dart`: `PagedGrid`(화살표 쪽 넘기기), 잠긴 카드 흔들림(`ShakeOnChange`) + 음성. 카드 그림은 `StageArtBox`가 카드 크기에 맞춰 줄이고 키운다(1280 화면에서도 크게), 계절 아이콘은 카드 머리줄 오른쪽. 그림·놀이 연결은 `games/game_entry.dart`(`stageArt`, `openGame`) |
| 놀이 화면 (시안3): 위 말풍선 질문(친구의 말, 꼬리가 친구를 가리킴) / 왼쪽 위 멈춤·오른쪽 위 코인 / 왼쪽 아래 큰 친구(탈것을 고르면 타고) / 장면 속 문제·오른쪽 볼록 보기 / 아래 모래 길 발자국 돌 + 골인 깃발 | 있음 (시안3 2026-12-24) | `games/common/game_frame.dart`(`GameStage`·`StageMetrics`로 자리 크기를 재서 문제 자리에 알려 줌), `games/common/quiz_widgets.dart`(`QuizCard`: 흰 카드 대신 위 말풍선 + 친구 오른쪽 보기 자리, 칭찬·"다시 찾아볼까요?"는 말풍선 글 자리에), `games/common/paw_stones.dart`(`PawStones`·`PawStone`). 맞히면 친구 폴짝(`cheer`), 돌 하나 찍힘. 예전 위 발자국 줄(`PawProgress`)과 놀이 화면 아래 골인 길은 없앰(`JourneyTrail`은 단계 고르기에만). 568 화면은 보기가 60px 아래로 줄지 않게 친구 칸을 조금 좁히고, 숫자 놀이 물건 칸이 좁으면(250px 미만) 작은 화면 배치(꽉 찬 물건·모서리 도장). 문제 그림 키우기(2026-12-24): 위 말풍선(높이 18%)·모래 길(14%)을 얇게, 숫자 놀이는 물건과 보기 단추가 함께 가장 크게 보이는 비율로 나누고(`numberFieldShare`, 보기 72px 이상) 물건 줄 나눔도 가장 크게(`objectFieldRows`, 높은 칸에서 3개 → 2+1, 태블릿은 보기를 세로 한 칸으로), 탈것 그림은 친구 칸보다 1.4배 넓게 그려 칸을 채움(`GameStage.rideScale`). 풀밭 울타리(2026-12-24 시안3): `games/common/fence.dart`(`FenceDecor`·`FencePainter`, 뾰족 머리 하얀 기둥 + 가로대 두 줄, 높이는 화면의 15%(40~110px), 친구 칸 3/4 지점부터 화면 62%까지, 모래 길보다 먼저 그려 친구·문제·보기 뒤에 둠, `IgnorePointer`·`RepaintBoundary`·다시 그리지 않음). 테스트 `test/game_stage_test.dart`(돌 개수·친구 폴짝·말풍선 말·탈것 타기·9놀이×3크기×걷기/타기 넘침), `test/play_layout_test.dart`, `test/play_size_test.dart`(세 크기 물건·보기·친구·탈것 아래 한계) |
| 친구 색 바꾸기 (2027-01-02 사용자 결정): 내 캐릭터 색깔 탭, 몸 털·피부만, 친구마다 색깔마다 10코인 | 있음 | `screens/friend_color_shelf.dart`(72px 동그라미, 568은 3+2), `data/friend_colors.dart`(친구마다 3~4색), `GameState.buyFriendColor`·`setFriendColor`·`colorOf`, `FriendLook.tint` → `FriendArt.drawArt`(칠하기 층 `assets/chars/*_body.webp` 61장, `tool/make_char_paint.py`, `core/paint_tint.dart`). 저장 v17 `friendColors`·`friendColorOn`. 새 녹음 "원래 색으로 돌아왔어요!"·"Back to the original color!" 한 줄씩(Qwen3-TTS), 색 이름·칠했어요·코인 모자람은 탈것 색칠 녹음. `test/friend_color_test.dart`, 미리보기 `test_preview/friend_color_preview_test.dart` |
| 내 캐릭터: 탈것 타기, 친구 바꾸기, 친구 전용 꾸미기 입기·벗기 (옷 입기는 2026-12-24 닫음) | 있음 | `screens/character_screen.dart`. 오른쪽 위 탈것·꾸미기·색깔 탭(`SectionTabs`), 칸은 `PagedGrid`(밀기 없음). 친구 꾸미기는 26장. `screens/bag_screen.dart`는 홈에서 빠져 들어갈 길이 없음 — 지울지는 사용자 결정(13장) |
| 설정: 눈 보호·놀이 시간·눈 쉬기 간격·소리·백업 | 있음 | `screens/settings_screen.dart`: 눈 보호(켜기·경고 거리 25/30/35/40cm·30cm 보정), 하루 놀이 시간, 눈 쉬기 간격, 소리, 부모 확인 켜기/끄기, 백업, 닉네임, 기록 지우기, 라이선스 |

## 2. 놀이 9종

공통 규칙: 단계 5개(숫자 8개), 한 판 1~3단계 3문제·4단계부터 5문제(`GameKind.questionsAt(stageId)`, `Economy.shortQuestionsPerSession = 3`·`shortStageMax = 3`·`questionsPerSession = 5`, 2027-01-02 사용자 결정, `test/short_rounds_test.dart`; 짝 맞추기는 모든 단계 한 판 3장 `Economy.matchQuestionsPerSession = 3`), 목소리 문제 + "다시 듣기".

| 놀이 | 상태 | 현재 코드 / 메모 |
|---|---|---|
| 숫자 놀이 (1·2·3 미끄럼틀), 8단계 | 있음 | `games/number_game/`, `data/stages.dart` `Stages.number` 8단계, 4단계부터 섞인 물건 중 한 가지만 세기 (`NumberMode`) |
| └ 보기에는 숫자만 크게 (2026-10-22 주사위 발자국 제거) | 있음 | `number_game_screen.dart` `_ChoiceFace` (숫자 색은 `games/common/number_colors.dart`) |
| └ 정답·오답 모두 "하나, 둘…" 세기 + 도장 "쾅" + 보기 자리에 큰 숫자, 물건 가리지 않음 | 있음 | `_startCountingHint`, `games/common/stamp.dart`, `Sfx.stamp` |
| └ 원색, 단계마다 다양, 많으면 줄 맞춤 | 있음 | `objectRows()` 줄 맞춤, 단계별 색 목록 |
| 색깔 놀이 (풍선 다발), 5단계 | 있음 | `games/color_game/`, `Stages.color` 5단계 (`swatchFromStart`, `mixedShapes`) |
| 모양 놀이 (도형 블록) | 있음 (트랙 B) | `games/shape_game/` (`shape_round.dart` 순수 로직, `shape_art.dart` 그림), `Stages.shape` 5단계: 쉬운 세 모양(견본은 한 번 틀리면 회색 힌트) → 여섯 모양 → 같은 색 → 회전 → 견본과 같은 모양 |
| 크기 놀이 (큰 공·작은 공) | 있음 (트랙 B) | `games/size_game/`, `Stages.size` 5단계: 보기 2→2→3→3→4, 3개 이상은 "가장 큰/작은", 이웃 크기 비율 2.2→1.2로 감소 |
| 짝 맞추기 (양말 한 켤레) | 있음 (트랙 B) | `games/match_game/`, `Stages.match` 2→2→3→3→4쌍(최대 4쌍), 카드 모두 보임, 5단계는 같은 물건 다른 색(색을 바꿀 수 있는 물건만). 한 문제 = 카드 한 판, 한 판 3장(2026-10-22 사용자 결정) |
| 한글·셈·시계·동전 놀이 | 있음 (2026-12-05) | `games/common/pick_game.dart` 공통 흐름 + `games/{hangul,sum,clock,money}_game/`, 각 5단계. 19장 |
| 공통 흐름: 정답→효과음·칭찬·코인→다음, 결과(별·코인, 또 하기/다음 단계/집으로) | 있음 | `game_frame.dart` 결과 화면 |
| 단계마다 계절 배경·음악 | 있음 | `scene_game.dart` `seasonForStage`, 계절 음악 4곡 |
| 1번 틀림 그림 힌트, 2번 틀림 정답 빛남, 틀린 보기 흐려짐 | 있음 | 숫자(`wrongPicks`, `glow`, opacity .35), 색깔(`faded`, `glow`) |
| `GameKind` 확장 | 있음 (트랙 B) | `enum GameKind { number, color, shape, size, match }` + `title`·`stageCount`. 진입: `games/game_entry.dart` `gameScreen(kind, stageId)`·`openGame(context, kind, stageId)`·`stageArt(kind, stageId)`. `SaveData`에 `shape/size/matchStageUnlocked·Cleared` 추가(버전 5 유지, 없으면 1단계부터) |

## 3. 캐릭터 (24마리)

| 사양 | 상태 | 메모 |
|---|---|---|
| 12지신 + 공룡 12종 | 있음 | `character/zodiac.dart` (`FriendGroup.zodiac/dino`), `animal_painter.dart` |
| 같은 2등신 몸매, 옷 공유 | 있음 | |
| 이름 짓기: 예시 없음, 비우면 랜덤, 동물 실명 | 있음(확인 권장) | `character/nickname.dart`, `nickname_screen.dart` |
| 친구 12마리 화살표 쪽 넘기기 | 있음 (트랙 A) | 12지신/공룡 탭 + `PagedGrid` (칸이 64px보다 작아지면 화살표로 넘김) |

## 4. 옷 꾸미기 / 상점

| 사양 | 상태 | 메모 |
|---|---|---|
| 테마 17개 | 있음 | `data/item_catalog.dart` `OutfitTheme` 17개 |
| 자리 5곳 (머리·옷·신발·장식·등) | 있음 | `ItemSlot` |
| 아이템 71개, 10~45코인 | 있음 | 71개, 가격 10~45 (README도 71로 고침) |
| 눌러서 바로 입어 보기, 이름 말하기 | 있음 | `shop/shop_screen.dart` `say(item.name)` |
| ✔/✖ 구매 확인 | 있음 | `shop/item_widgets.dart` |
| 코인 부족: "놀이하면서 코인을 모아요" + 진행 막대, 결제 화면 없음 | 있음 | `shop_screen.dart` ~433행 |
| 테마 17개 큰 화살표 쪽 넘기기 (가로 밀기 금지) | 있음 | `ThemeTabs` → `widgets/paged_grid.dart`. 테마 안의 옷 칸도 `PagedGrid`(예전 세로 `GridView` 대신) |

## 5. 탈것 7종

| 사양 | 상태 | 메모 |
|---|---|---|
| 열기구 20 · 기차 25 · 자동차 40 · 오토바이 40 · 소방차 50 · 비행기 50 · 우주선 50 | 있음 | `data/vehicles.dart` 7종. 소방차는 직접 그린 네모난 소방차(2026-12-27, 지붕에 직사각형 경광등·사다리 없음, 원본 `design_mock/vehicles/firetruck/firetruck_90.png`, 창 너머 친구·친구 크기 0.8배·빨간 차체 칠하기·흰 줄무늬 포인트). 나머지 그림은 제미나이 v3 그림 파일 (`assets/vehicles`, `vehicle/vehicle_art.dart`) |
| 자전거·킥보드 → 기차·열기구 저장 마이그레이션 (스티커·색 옮김) | 있음 | `SaveData.migrate` 끝에서 버전과 상관없이 `Vehicles.retired`에 있는 id를 옮김 (가진 탈것·타는 탈것·스티커·칠한 색·산 색). 여러 번 돌려도 같음. 버전 번호는 그대로 |
| 고르고 "탑승!" 눌러야 탄다 (상점에서 사면 바로 탐, 2027-01-02) | 있음 | 내 친구·상점·꾸미기 모두 고르기(이름 말하기) → "탑승!". 상점에서 사면 바로 탄다(`ShopScreen._buyVehicle` → `setRide`, `buyVehicle` 자체는 타지 않음). 상점의 안 산 탈것은 무대에 친구 없이 흐리게(`ShopStyle.unownedPreview`, `test/vehicle_test.dart`, 미리보기 `test_preview/shop_ride_preview_test.dart`) |
| 타면 친구가 앉음 (정면, 2026-12-24 바뀜) | 있음 | `vehicle/vehicle_painter.dart`: 머리 폭 맞춤 + 두 눈 가운데를 자리 가운데에 (`riderSpecs`). 24마리 × 7종 |
| 스티커 10종 × 6색, 고르고→누르기, 덮어쓰기·같은 스티커로 떼기, 드래그 없음 | 있음 | `StickerKind` 10, `stickerColors` 6, `StickerRules.tap`, `vehicle/garage_screen.dart` (최대 12장) |
| 색칠: 탈것마다 따로, 한 색 10코인, 처음 색 공짜 | 있음 | `Vehicles.paintPrice = 10`, `paintKey('paint@vehicle')`, `canPaint`. 코인이 모자라면 꾸미기 화면에 "놀이하면서 코인을 모아요" + 진행 막대 |
| 가로 스크롤 금지 | 있음 | 꾸미기·내 친구·상점 탈것 칸 모두 공용 `PagedGrid` (예전 `vehicle/fit_grid.dart`는 합치면서 없앰) |

## 6. 코인 규칙

| 하는 일 | 사양 | 코드 (`lib/core/economy.dart`) | 상태 |
|---|---|---|---|
| 처음 시작 | 10 | `startingCoins = 10` | 있음 |
| 한 번에 맞힘 | 2 | `correctFirstTry = 2` | 있음 |
| 다시 시도해서 맞힘 | 1 | `correctAfterRetry = 1` | 있음 |
| 한 판 끝내기 | 3 | `sessionComplete = 3` | 있음 |
| 처음 판을 끝냄 (한 번) | 5 | `firstPlayBonus = 5` | 있음 |
| 새 단계 처음 끝냄 | 5 | `newStageBonus = 5` | 있음 |
| 틀려도 차감 없음 | | `state_test.dart`에서 검사 | 있음 |

## 7. 아이 안전·건강

| 사양 | 상태 | 메모 |
|---|---|---|
| 부모 확인: 덧셈(각 6~9) 숫자 패드, 설정 진입·놀이 시간 연장 시 | 있음 | `widgets/parental_gate.dart` `confirmParent(context)` (틀리면 새 문제, 닫으면 false). 놀이 시간 연장은 덮개 안에서 바로 연결. 설정 진입 연결은 트랙 A |
| 눈 보호·놀이 시간·부모 확인 **기본 켜짐** | 있음 | 저장 v6: `eyeGuardOn`·`parentGateOn` 기본 true, `playLimitMin` 기본 10. v5→v6에서 눈 보호를 켬 |
| 눈 보호 기준 30cm / 해제 34cm | 있음 | `services/eye_guard.dart` `EyeRules.tooCloseCm 30`, `clearCm 34` |
| 각도 좌우 35° · 위아래 30° · 기울기 45° | 있음 | `maxYaw 35`, `maxPitch 30`, `maxRoll 45` |
| 처음 본 뒤 다음 창(3초 뒤)에서도 그대로일 때만 (경고까지 3~5초, 2026-11-13 "2~3초"에서 바꿈) | 있음 | `closeHold 2s`, `angleHold 2.5s`(3초 창 주기에서 두 번째 창에 걸리게), `clearHold 0.9s` |
| 안드로이드 ML Kit / 웹 MediaPipe(앱 내장) | 있음 | `services/eye_sensor_io.dart` (google_mlkit_face_detection + camera), `services/eye_sensor_web.dart` + `web/eye_guard.js` + `web/mediapipe/` (CDN 없음) |
| iOS ML Kit | 빌드됨, 카메라는 실기기 확인 필요 | `eye_sensor_io.dart`가 `Platform.isIOS` 지원 (bgra8888, 회전 처리) |
| 부모님 거리 맞추기(보정) | 있음 | `calibrateNow` + 경고 거리 선택(`EyeGuard.tooCloseCm`, 풀림 = +4cm), 설정 `_EyeGuardCard` |
| 덮개 "조금 더 멀리서 봐요" | 있음 | `widgets/eye_guard_overlay.dart` |
| 눈 보호 카메라 발열 줄이기 (사양 원칙 8) | 있음 | 카메라는 아이 화면 전체(홈·첫 실행·놀이터·단계 고르기·내 캐릭터·상점·꾸미기·놀이·결과)에서 켜고, 설정(부모용)·부모 확인, 멈춤 화면, "오늘은 여기까지!"·눈 쉬기 덮개, 백그라운드, 쉬어 가기 중에는 끈다(짧은 전환 1초 지연, 경고 덮개 중엔 켜 두되 끝이 있음): `EyeGuard.wanted` + `EyeScreen`(`EyeWatch` 위젯: `RootGate`는 아이 화면, `SettingsScreen`·`ParentalGate`는 부모님 화면, `GameFrame` 멈춤은 멈춤). 홈도 넉넉 10초 주기라 발열 부담이 작다. *(2026-11-14 "놀이 화면에서만"에서 바꿈)* 네이티브 낮은 해상도 + fps 요청(안드로이드 10, iOS 5) + 미리보기 멈춤. **발열 2단계(듀티 사이클):** 이미지 스트림을 계속 열지 않고 `EyeSensor.sampleOnce`로 창을 짧게 열어(최대 1초, 유효 프레임 2~3장, 가장 큰 얼굴) 보고 `stopImageStream` (`EyeWindow`, 앱·웹 공용). 창 주기 넉넉(42cm 넘고 자세 바름, 얼굴 없음) 10초·기준 가까이(36cm 이하, 각도 80% 넘음) 3초·경고 중 1.5초, 36~42cm는 직전 유지. 창 사이 CameraController는 살려 둠(기본, `EyeRules.keepCameraDefault`), 진단 칸 '방식 바꾸기'로 창마다 dispose와 비교. 1분 카메라 켜짐 비율(창 1초 최악) 안전 10%·주의 33%·경고 67%. ML Kit은 얼굴 상자·고개 각도만. 웹 320×240, 초당 5(최대 10), 창 사이 `video.pause()`. 덮개·멈춤 화면 뒤 장면은 TickerMode로 멈춤. `test/eye_camera_test.dart`. 실기기 측정 전 |
| 하루 놀이 시간 (제한 없음·10·15·20·30·45·60분), "오늘은 여기까지!", 부모 확인 후 +15분, 다음 날 리셋 | 있음 | 순수 로직 `services/play_clock.dart` `PlayClock`(시계 주입), 덮개 `widgets/play_guard_overlay.dart`(`app.dart`에서 전체 화면 위). 논 시간은 저장(30초마다·백그라운드 갈 때) |
| 눈 지킴이 경고는 끝이 있다 → "쉬어 가기" | 있음 | 경고 중 얼굴 10초 안 보임(`EyeRules.noFaceGiveUp`) 또는 경고 75초(`alertGiveUp`)면 카메라를 끄고 `PlayBlock.eyeRest` (`EyeGuard.resting`). 화면은 `EyeBreakCard(onWake:)` 재사용, 한 번 누르면 복귀·카메라 다시 켬(막 뜬 1초 터치는 무시). 경고 음성 8초 간격 최대 3번(`EyeGuardOverlay.maxSpeaks`). `test/safety_logic_test.dart`, `test/eye_camera_test.dart` |
| 덮개가 떠 있으면 밑단 멈춤 | 있음 | 경고·눈 쉬기·쉬어 가기·오늘은 여기까지: 뒤 화면 TickerMode 끔(Flame `SceneGame.frozen`, paused), `SlowClock.held`, `AudioService.musicHeld`. 경고 덮개 완전 불투명 `0xFFFFF6E5`. 눈 쉬기 고리는 공용 시계 대신 1초 타이머 |
| 눈 지킴이 발열·절전 백오프 | 있음 | `services/device_heat.dart` + 채널 `alokdalok/device_heat` (플러그인 없음): 안드로이드 `MainActivity` (`getCurrentThermalStatus`·`addThermalStatusListener` API 29+, 그 아래는 모름, `isPowerSaveMode`, 배터리 %), iOS `AppDelegate` (`thermalState` fair=MODERATE·serious=SEVERE, 저전력 모드, `UIDevice` 배터리). MODERATE 이상·절전·배터리 20% 이하 → 창 주기 2배, SEVERE 이상 → 이번 실행 동안 끔(`EyeGuard.heatOff`, 설정에 "기기가 뜨거워서 눈 지킴이를 잠시 껐어요"). 웹은 백오프 없음. 실기기 측정 전 |
| 눈 지킴이 다시 가까이 오면 다시 경고 (2026-11-14 사용자 보고) | 있음 | 경고 풀림·쉬어 가기 복귀·덮개 해제 뒤 재검출을 실제 창 주기로 확인(`test/eye_redetect_test.dart`). 원인: 창 하나가 실패하면(막 끈 카메라를 OS가 아직 놓는 중, `stopImageStream` 뒤 `startImageStream` 오류 등) `error`를 남기고 앱을 다시 켤 때까지 눈 지킴이가 멈췄다. 이제 권한 거부·카메라 없음(`EyeSensorDenied`)만 멈추고, 그 밖의 실패는 3초(2번)·그 뒤 10초마다 다시 연다. 앱 센서는 실패하거나 프레임이 두 창 이어서 안 온 카메라를 놓고 새로 연다(고장 난 컨트롤러도 새로). 웹은 끊긴 카메라 트랙·두 창 이어서 볼 수 없는 영상이면 스트림을 새로 연다, 자동 재생 거부는 권한 거부로 보지 않는다. 실기기 확인 전 |
| 눈 지킴이 실측 진단 | 있음 | `EyeStats` (최근 1분: 실제 초당 프레임, 검사 횟수, 카메라 켜짐 비율). 창 수·창 열기 평균/마지막 ms, 마지막 창 결과(얼굴 cm/얼굴 없음/실패 이유, 몇 초 전)·최근 창 5개·다음 창까지 남은 시간·꺼진 이유·부모님 계속하기 남은 시간, 방식(카메라 유지/창마다 끄기, '방식 바꾸기'로 전환하고 기록을 새로 잼), 기기 열·절전·배터리도 보여 줌. 설정 '부모님께' 안내를 길게 누르면 열림 (`EyeDiagnosticsPanel`, release에서도). 실기기 측정 전 |
| 눈 쉬기 10/20분(기본 10) → 20초 "잠깐 쉬어요"(2027-01-02 시안 A), 친구 + 하트·별 + 줄어드는 고리, 느낌표·부모님 버튼 없음, 5분 이상 안 보면 쉰 것으로 | 있음 | `PlayClock` + `EyeBreakCard`(크림 바탕 `RestBackdropPainter`, `CharacterView`, `RestFloatiesPainter`는 덮개 전용 시계 `SlowClock.cover`로 20초만 움직임, `ShrinkingRingPainter`, 1초마다 고리 갱신). 음성 "잠깐 쉬어요. 기지개 쭉 펴 볼까요?". 백그라운드 5분 이상이면 쉰 것. "오늘은 여기까지"가 20초 넘게 떠 있어도 쉰 것 |

## 8. 저장과 백업

| 사양 | 상태 | 메모 |
|---|---|---|
| 기기 안에만 저장, 버전 번호 + 마이그레이션 | 있음 | `services/save_data.dart` **v11** (v10→v11: 새 놀이 진행 `plays`. v9→v10: 1회 해금 `unlocked`·`keepStages`, 16장. v6→v7: 홈 또 하기용 `lastGame`·`lastStage`, 예전 저장값은 기록 없음. v7→v8: 언어. v8→v9: `cameraNoticeSeen`·`cameraPermission`, 예전 저장값은 이미 권한 창을 봤으므로 안내 본 것으로·권한 'unknown'. 이 두 값은 기기마다 달라 백업에 넣지 않고, 복구할 때 이 기기의 눈 지킴이 켜짐도 그대로 둔다). `migrate()` = 버전 단계 목록 `SaveData.steps`(n→n+1) + 매번 도는 멱등 정리 단계 `SaveData.repairs`(트랙 D 탈것 정리 자리). `services/storage_service.dart` (직전 값 백업 키) |
| 없어진 탈것 스티커를 새 탈것으로 옮김 | 있음 | v3→v4 색깔별 탈것 통합 + `SaveData.repairs`의 자전거·킥보드 → 기차·열기구 (5장) |
| 'ALOK1-' 백업 문자열 복사/붙여 넣기 복구 | 있음 | `services/backup_code.dart`: `ALOK1-<base64url JSON>-<FNV-1a 체크섬>`, 버전 검사(새 버전 거절·예전 버전 마이그레이션), 띄어쓰기 무시, 잘못된 글자는 이유와 함께 거절. 카메라 보정·오늘 논 시간은 빼고 백업 |

## 9. UI/UX 원칙 1~9

| # | 사양 | 상태 | 메모 |
|---|---|---|---|
| 1 | 목소리 먼저: 모든 문제·칭찬·안내 음성 | 있음 | `services/audio_service.dart`, `voice_lines.dart`, 녹음 1320개 = 문장 목록 1320 = manifest 1320 (놀이 문제 통문장 464개 포함, 2026-11-15 만화 캐릭터 느낌 목소리(약 310Hz, 서울 말투 억양)로 1044개 전부 다시 녹음, 같은 날 튐·깨짐 고친 설정(옥타브 오류 보정, 무성음 보호, 질문 천천히, 64kbps)으로 한 번 더. 2026-11-16 WORLD 재합성·클릭 고치기·숫자 높이 맞추기·한국어 조금 빠르게로 다시 녹음. 놀이터 인사말은 "뭘 하고 놀까요?" 한 문장) |
| 1 | 물건·탈것·옷 누르면 이름 말하기 | 있음 | `Pressable(speak:)` / `RoundIconButton(speakLabel:)`: 홈 버튼·놀이터 기구·옷·탈것. 놀이 화면은 `SayName`(widgets/common.dart): 숫자 놀이 세는 물건("사과!", 섞인 물건은 "빨간 사과!"), 모양·크기·짝 견본 그림, 색깔 견본. 보기 칸에는 붙이지 않아 답 고르기와 겹치지 않고, 같이 세는 중에는 말하지 않는다 |
| 1 | 큰 노란 "다시 듣기" 62px, 6초마다 통통 | 있음 | 공용 위젯 `widgets/listen_again_button.dart`(공용 20fps 시계, 튈 때만 구독). 모양·크기·짝의 `ReplayButton`(`games/common/quiz_widgets.dart`)과 숫자·색깔 화면 모두 이 위젯 하나를 쓴다 |
| 2 | 놀이를 기구 그림으로 고르기, 단계 카드에 문제 그림 | 있음 | 놀이터 기구(트랙 A), 단계 카드 그림 |
| 3 | 터치 60~72px, 눌리면 작아짐 + 효과음 | 있음 | `widgets/common.dart` `Pressable` (scale .94), `RoundIconButton` 기본 72. `test_preview/touch_audit_test.dart`(홈·단계·숫자·색깔·꾸미기·상점·내 캐릭터·설정 모두 60px 이상), `test/screens_test.dart` 화면 크기별 검사. 물건 이름 듣기(`SayName`)는 버튼이 아닌 덤이라 물건 크기 그대로(섞인 숫자 단계에서는 작다) |
| 4 | 가로 밀기 금지, 자동 칸 크기, 많으면 큰 화살표 쪽 넘김 | 있음 | `widgets/paged_grid.dart`: 상점 테마·옷 칸, 내 캐릭터 옷 칸, 단계 고르기, 친구 고르기, 탈것 칸. lib 전체에 가로 스크롤 없음(`test/polish_test.dart`가 소스를 검사). 세로 스크롤은 부모님용 설정·이름 입력(키보드)과 안 쓰는 `bag_screen.dart`에만 |
| 5 | 놀이 중 나가기 = 멈춤 → 집으로 꾹 누르기(~1초 고리) | 있음 (트랙 A) | `widgets/hold_button.dart` `HoldToConfirm`, `game_frame.dart` `_PauseOverlay` |
| 5 | ✔/✖ 구매 확인, 뒤로가기 = 멈춤 화면 | 있음 | `PopScope` → `_paused = true` |
| 6 | 단계적 도움 | 있음 | 2장 참고 |
| 7 | 노치 대응, 높이 340 미만 전체 축소, 568×320·844×390·1280×800 넘침 없음 | 있음 | `widgets/screen_fit.dart` `MinHeightScaler`를 `app.dart` builder에 적용 (안전 영역 여백도 같은 비율) |
| 8 | 공용 20fps 시계, 멈춘 장면 안 그림, 계속 도는 애니메이션 금지 | 있음 | `core/slow_clock.dart` (50ms, 듣는 위젯이 없으면 멈춤). lib에 `repeat()` 없음(`RotateHint`도 공용 시계로 세 번만 눕히고 멈춤). 남은 60fps는 누를 때 한 번 도는 짧은 반응뿐: 폴짝(0.7~0.9초), 도장(0.5초), 꾹 누르기 고리, 정답 반짝이(`SceneGame._boostFrames` 약 1.6초) |
| 9 | 짧은 페이드 전환 | 있음 | `softRoute` 260ms `FadeTransition` + 테마 `fadePageTransitions` (MaterialPageRoute도 페이드), 첫 실행 → 홈도 `RootGate` 260ms 페이드, 덮개는 250ms 페이드. 번쩍임·빠른 깜빡임 없음(캐릭터 눈 깜빡임만 3.2초마다 한 번) |

## 10. 아트·사운드

| 사양 | 상태 | 메모 |
|---|---|---|
| 모든 그림 CustomPainter | 있음 | 이미지 에셋 없음 (`assets/`에 폰트·오디오만) |
| 계절 배경 | 있음 | `scene_game.dart` |
| Jua 글꼴 내장 | 있음 | `assets/fonts/Jua-Regular.ttf` + OFL |
| 녹음 mp3 + 없는 문장만 TTS | 있음 | `assets/voice/ko` 1317개 + `assets/voice/en` 1202개 (2026-12-06 옛 콕 말 3개씩 뺌) + `flutter_tts`. 아이 이름 등 목록 밖 문장만 TTS |
| 음악: 홈·상점·계절별 | 있음 | home·shop·계절 4곡 (`assets/audio/music/`, `tool/generate_music.py`). 2026-12-06 잔잔하게 다시 만듦("귀 아프다" 의견): 멜로디 음·리듬은 그대로 한 옥타브 낮게, 72~88 BPM, 둥근 음색·4분음표 반주·높은 타악기 없음, 3.4kHz 저역 통과, -26 LUFS(예전 -20). 1~2kHz 소리 힘 45~62% → 1% 아래. 반복 길이 `AudioService.musicLoopSeconds` 함께 바꿈 |
| 효과음 7종 직접 합성 | 있음 | `tool/generate_sfx.py`, `assets/audio/sfx/` 8개 (사양 7종 + `poke`). 2026-12-06: 4kHz 저역 통과, 코인·사기 한 옥타브 낮춤, 팡파르 끝 3kHz 반짝임 뺌 |

## 11. 빌드·배포·테스트

| 사양 | 상태 | 메모 |
|---|---|---|
| 웹 `--base-href /alokdalok/ --no-web-resources-cdn`, 서비스 워커, MediaPipe 내장 | 있음 | `tool/build_web.sh`. Flutter 기본 SW는 자기 등록을 지우는 껍데기라 `web/offline_sw.js`(+`web/flutter_bootstrap.js`)로 교체, 파일 489개·47.6MB 미리 담음. 헤드리스 Chrome에서 서버를 끈 뒤 열리는 것 확인. 2026-10-22 다시 빌드 성공 (파일 624개, 48.5MB) |
| 안드로이드 `install_and_build.command`, arm 전용(armeabi-v7a, arm64-v8a) | 있음 | 저장소 루트 스크립트(caffeinate). `abiFilters` + `disable-abi-filtering=true`. release 키는 `android/key.properties`(git 제외) + 비밀번호 직접 입력, 없으면 debug 키 |
| Google Play 출시 준비 (AAB·targetSdk 36·권한·개인정보처리방침·스크린샷) | 있음 (2026-11-15) | `tool/build_android.sh`(AAB, 출시 키 없으면 멈춤, `--debug-signed`는 점검용), `build.gradle.kts` compileSdk·targetSdk 36·minSdk 24 고정, ABI에 x86_64 추가(크롬북), 매니페스트에서 INTERNET·RECORD_AUDIO·저장소·AD_ID 제거 + `camera.any` 선택 + `allowBackup=false` + Android 16 큰 화면 가로 유지 속성, `web/privacy.html`, `tool/store_shots.sh`(→ `tool/out/store_shots/`), `test_preview/insets_preview_test.dart`, `test/release_test.dart`. 콘솔 입력값·남은 일은 `docs/RELEASE.md`. 2026-11-15: 데이터 안전성 B안(ML Kit 진단 정보 신고) 확정, 개인정보처리방침에 ML Kit 진단 정보 문장, 문의 연락처는 앱 전용 이메일 자리표시 `[앱 전용 문의 이메일 — 출시 전 입력]` |
| ML Kit Play 서비스 버전(용량 줄이기) | 있음 | `com.google.mlkit:face-detection` 제외 → `play-services-mlkit-face-detection:17.1.0`, 매니페스트 `com.google.mlkit.vision.DEPENDENCIES=face`. APK 89.6MB → 42.0MB. 2026-10-22 arm 전용 release APK(debug 키 서명) **43.3MB** 빌드 성공 (armeabi-v7a, arm64-v8a) |
| 음성 `gen_voice.command` | 있음 | `tool/gen_voice.command` (목록 내보내기 → 없는 문장만 `assets/voice`에 녹음, manifest 합치기). 2026-10-22 `~/alokdev/melo-venv`로 135문장 녹음(69초) |
| 테스트 142개 | 있음 | 1,221개 (2026-12-24 실행, 시안3 놀이 화면 `game_stage_test`·`play_size_test` 포함; 트랙 A `screens_test`, B `games_*_test`, C `safety_*_test`, D `vehicle_test`, 통합 `polish_test` 18개 등) |

## 12. iOS 준비 상태

| 항목 | 상태 | 메모 |
|---|---|---|
| Info.plist `NSCameraUsageDescription` | 있음 | 한국어 설명 문구 있음 (`ios/Runner/Info.plist`) |
| 가로 고정 | 있음 | `UISupportedInterfaceOrientations`(+~ipad) LandscapeLeft/Right만, `UIRequiresFullScreen = true`, `main.dart`에서 `setPreferredOrientations` |
| 최소 iOS 버전 | 있음 | `platform :ios, '15.5'`, pbxproj·모든 Pod 15.5 (ML Kit 요구) |
| 눈 보호 센서 | 코드 준비됨 | `eye_sensor_io.dart`는 `google_mlkit_face_detection` + `camera` (Android 전용 API 아님, iOS 분기 있음). 실기기 검증 필요 |
| Podfile | 있음 | iOS 27 시뮬레이터는 x86_64를 못 돌려서 arm64 제외 대신 `tool/ios/mlkit_sim_slices.py`로 arm64 시뮬레이터 사본(`Pods/MLKitSim`)을 만들어 시뮬레이터 빌드에서만 사용. `flutter build ios --simulator` 성공, iPhone 17e(iOS 27) 실행 확인. 2026-10-22 다시 빌드·설치: 친구 고르기 → 이름 짓기(비워 두고 좋아요) → 홈까지 확인 |
| 서명·번들 ID | 사용자 몫 | 번들 ID `io.github.uldong.alokdalok`. Team(Apple 개발자 계정)·서명은 Xcode에서 사용자가 설정. `Podfile.lock` 커밋 |
| 표시 이름 | 있음 | `CFBundleDisplayName = 알록달록 꼬마 놀이터`. Android `@string/app_name` (영어 `values-en`: Balloon Playground) |
| 앱 아이콘 | 있음 | 색종이 풍선 3개 묶음 `lib/branding/app_icon_painter.dart` → `tool/gen_icons_test.dart`로 웹·Android(레거시 + 어댑티브 전경, 단색 배경) PNG 생성. iOS `AppIcon.appiconset` 15개도 같은 그림(투명 없음, 2026-12-04) |
| 노치·홈 인디케이터 | 있음 | `SafeArea` 사용, Info.plist `UIStatusBarHidden`, `UIRequiresFullScreen` |

## 13. 남은 차이와 사용자 결정

- **`screens/bag_screen.dart`(내 가방)**: 홈 버튼 3개 사양에 맞춰 홈에서 빠졌고 들어갈 길이 없다. 내 캐릭터 화면이 같은 일을 한다. 지울지는 사용자 결정 (지금은 그대로 둠).
- **사양 '남은 일' 중 사용자 결정 대기**: 캐릭터 완전 옆모습 여부, 오토바이 다리 보임 여부, 연령 확장 계획, iOS 출시(서명·Team은 사용자 몫).
- **실기기 확인 필요**: iOS·안드로이드 눈 보호(ML Kit) 카메라 동작은 시뮬레이터·테스트로만 확인.
- 사양의 웹 빌드 명령(`flutter build web ...`)은 그대로 쓰면 오프라인 목록이 빠져서 `tool/build_web.sh`로 대신한다 (같은 옵션 + 서비스 워커 목록).
- `flutter analyze`는 한글 경로(`~/Documents/알록달록`)에서만 크래시 → ASCII 경로에서 실행 (CLAUDE.md 참고).

## 14. 2026-10-22 점검 수정 (release2: games2 + rider2 + screens2)

| 점검 항목 | 고친 내용 | 남은 점 |
|---|---|---|
| 숫자판 되살리기 (같이 세기) | 셀 때 보기 자리를 덮는 큰 숫자판(제목 "같이 세어 볼까요?", 큰 숫자, 한글 읽기). 도장이 닿는 순간 숫자·도장 소리·진동·목소리가 함께, 말이 끝나야 다음 숫자. 오답은 다 센 뒤 0.9초 뒤 판을 내림, 정답은 빠르게 세고 "셋, 정말 잘했어요!" | 정리됨 (아래 polish3) |
| 숫자 보기 크기 (이번 점검에서 발견) | 1280×800에서 보기 동그라미는 커졌는데 숫자·주사위는 46px 그대로라 동그라미 안에 작게 떠 있었다(높이의 약 21%). 보기 안쪽 높이가 160 이상이면 숫자·주사위를 버튼에 맞춰 키움(`choiceGrowFrom`, 높이 80%·폭 68% 안). 568·844는 그대로. 테스트 `1280x800 숫자 보기는 큰 동그라미에 맞춰 숫자도 커진다` | |
| 꾹 누르기 고리 (멈춤 화면) | 이름표 "집으로 (꾹)" + 손가락 그림, 0.9초 고리, 톡 누르면 고리가 살짝 찼다 줄며 "꾹 누르고 있어요." | |
| 태블릿 카드 크기 | `TileGrid`가 1~3줄 중 가장 큰 배치를 고르고 크기 상한을 없앰. 문제 글씨도 카드 높이에 비례 | 정리됨 (아래 polish3) |
| 사과 빨강·물건 그림체 | 사과는 늘 빨강, 오리는 늘 노랑(`ObjectKind.fixedColor`). 놀이 물건·모양은 갈색 외곽선 없이 납작한 면 + 같은 계열 그늘 | |
| 탑승 옆얼굴 | 탄 친구 24마리 모두 가는 쪽(오른쪽)을 보는 옆얼굴. 귀·뿔·볏은 뒤로, 옆 주둥이 따로, 모자는 살짝만 돌림. 정면 그림은 그대로 | 완전 옆모습(몸까지)은 사용자 결정 대기(13장) |
| 설정 버튼 위치 | 홈 톱니바퀴를 오른쪽 아래 구석으로(작고 흐리게, 누르는 칸 60px). 568·844·1280 모두 버튼과 겹치지 않음 | |
| 상점 물건 확대 | 정사각형 칸에 물건 부위를 크게(모자는 머리, 옷은 몸, 신발만 등). 상점 코인을 왼쪽 위로 | 정리됨 (아래 polish3) |
| 친구 6마리씩 | 한 쪽 3×2 얼굴만 크게, 화살표·쪽 점, 이름은 왼쪽 이름표에. 처음에는 지금 친구가 있는 쪽 | |
| 단계 고르기 | 카드를 넓혀 문제 그림을 키움, 잠긴 단계는 회색 + 큰 자물쇠, 골인 길 화면 높이 17% | |
| 음성 | 문장 목록을 내보내 manifest·`assets/voice`와 비교: 577 = 577 = 577, 녹음 없는 문장 0, 안 쓰는 녹음 0. "꾹 누르고 있어요."(v0489), "같이 세어 볼까요?"(v0001), "셋, 정말 잘했어요!"(셋 v0025 + 정말 잘했어요! v0002)가 실제 manifest로 녹음 조각 재생되는 것을 테스트로 확인 | |

미리보기 확인 (568×320·844×390·1280×800): 홈, 숫자판(정답·오답), 짝 맞추기, 멈춤 꾹 고리, 상점, 친구 고르기, 단계 고르기, 탑승 옆얼굴(`side_faces`, `ride_big_*`). 위 "남은 점" 말고 넘침·잘림·겹침 없음.

### 14-1. 남은 점 정리 (polish3)

| 남은 점 | 고친 내용 | 테스트 |
|---|---|---|
| 568 숫자판: 작은 물건을 도장이 덮고 글씨 약 9px | 물건 칸 높이 100 미만(568)이면 작은 화면 배치: 흩어 놓은 물건은 칸을 화면 비율에 맞게 1~3줄로 다시 나눠(`compactScatterGrid`, 예: 12개 → 2줄 6칸) 칸의 92%로 키움(약 24 → 37px), 줄 맞춘 물건은 칸의 94%. 읽는 순서는 그대로, 세는 물건은 도장 번호 순서대로 놓음. 도장은 물건의 절반 크기로 오른쪽 위 모서리(`Stamped.corner`). 숫자판 높이 110 미만이면 숫자를 왼쪽에 크게(약 60px), 제목·한글 읽기를 오른쪽에 17.5px(화면 전체 축소 뒤에도 16px 이상). 844·1280은 그대로 | `test/polish3_test.dart` 568 숫자판 (도장 < 물건, 글씨 16px 이상, 844 예전 배치) |
| 1280 짝 맞추기 카드 묶음이 오른쪽으로 약 100px | `QuizCard`가 왼쪽 줄 폭을 `QuizCenter`로 알려 주고, `QuizGrid`가 묶음을 카드 가운데에 놓음(보기 칸 밖으로는 안 나감). 큰 화면(칸 120px 이상)에서 자리가 모자라면 칸을 조금 줄여(최대 25%, 예: 8장 220 → 175px) 가운데로. 모양·크기 놀이도 같은 카드라 함께 고쳐짐. 휴대폰은 칸 크기를 지키고 남는 자리 안에서만 옮김 | 1280 짝 맞추기 1~5단계·모양·크기: 묶음 중심과 판 중심 차이 24px 이하 |
| 568·844 상점 칸이 땅(안내 띠)에 걸침 | 오른쪽 칸 영역 아래를 땅 높이(화면 86%)보다 6px 위에서 끝나게 비움(`ShopBackdropPainter.gridBottomInset`). 탈것 칸 최소 높이 48 → 60(568은 4칸 2줄), 옷 칸 최소 80 → 72(568에서도 한 쪽에 두 줄 유지) | 568·844·1280 × 탈것·옷: 칸 영역·칸 아래 끝 ≤ 땅, 칸 60px 이상 |

미리보기(`count_*_8_568`, `game_match_*_1280`, `shop_*`, `main_shop_*`)로 확인. 테스트 408개 통과, analyze 0건.

### 14-2. 답 미리 보임 고침, 숫자 보기 주사위 제거 (fix4)

| 점검 항목 | 고친 내용 | 테스트 |
|---|---|---|
| 모양 1단계: 왼쪽 견본이 처음부터 정답과 같은 색·같은 모양이라 소리를 안 들어도 그림만 맞춰 풀림 | 이름을 듣고 찾는 단계(1~4)는 처음에 견본을 숨기고, 한 번 틀리면 회색(`GameColor.gray`) 견본을 힌트로. 두 번 틀리면 정답 빛남은 그대로. `ShapeStage.sampleFromStart` 삭제. 견본 찾기(5단계)는 처음부터 견본, 색은 보기에 없는 색. 견본 자리가 비어도 보기 묶음은 `QuizCenter`로 판 가운데 | 이름 단계: 처음 견본 없음 → 한 번 틀리면 견본(정답·모든 보기와 다른 색) → 두 번 틀리면 빛남. 견본 찾기: 처음부터 견본, 보기와 다른 색 (로직 + 화면) |
| 다른 놀이 점검 | 크기·짝 맞추기: 그림 힌트는 한 번 틀린 뒤에만 나옴(그대로). 색깔 놀이 1~3단계 견본은 물건 그림이 아니라 둥근 물감 칩(`_Swatch`)이라 색만 알려 줌(그대로) | |
| 숫자 보기 주사위 발자국 | 사용자 결정으로 제거, 숫자만 버튼 안쪽(높이 78%·폭 72%)에 크게. `number_shape.dart`(주사위·발자국 그림) 삭제, 숫자 색표는 `number_colors.dart`. 세는 소리·큰 숫자판·틀리면 힌트·두 번 틀리면 빛남은 그대로 | 568·844·1280 숫자 보기에 그림(painter) 없음, 숫자 하나가 버튼 높이 40% 이상 |

### 14-3. 짝 맞추기 짧고 쉽게 (match5, 2026-10-22 사용자 결정 "한 판 3장, 최대 4쌍")

| 점검 항목 | 고친 내용 | 테스트 |
|---|---|---|
| 한 판이 길다 (마지막 단계 6쌍 × 5장 = 30짝) | 짝 맞추기만 한 판 3장(`Economy.matchQuestionsPerSession`). `QuizSession.questionCount`가 발자국 돌(`PawStones`, 2026-12-24 시안3 전에는 위 발자국 줄·아래 골인 길)·결과 별 칸(`SessionSummary.total`) 수를 정한다. 별은 한 번에 맞힌 판마다 1개(3장 다 한 번에 → 별 3개 가득). 다른 놀이는 그대로 5문제 | 결과 화면 발자국 3칸·별 3칸 중 노란 별 2개·`+코인` = 실제 지급액. 크기 놀이는 별 5개·발자국 5칸 |
| 쌍 수 | 2→2→3→3→4쌍. 2단계는 1단계(사과·오리·자동차)와 다른 물건(별·공·풍선·꽃·물고기). 5단계 4쌍은 같은 물건 다른 색, 색을 바꿀 수 있는 물건만(풍선·자동차·공·물고기·별) | `[2,2,3,3,4]`, 2단계 물건이 1단계와 겹치지 않음, 5단계 한 물건·4색·`tintable` |
| 코인 | `core/economy.dart` 값 그대로 (한 번에 2, 다시 1, 한 판 3). 문제 수만 줄어 한 판 코인이 조금 적다 | 위 결과 화면 테스트 |

## 15. 다국어 구조 (2026-11-14, l10n)

사양(MASTER_PROMPT)은 아직 "한국어"만 적혀 있다. 이번 작업은 해외 출시를 위한 **구조**까지이고, 사양 문서는 바꾸지 않았다(사용자 승인 필요).

| 항목 | 상태 | 현재 코드 / 메모 |
|---|---|---|
| ARB 화면 문구 (ko 기준, en) | 있음 | `lib/l10n/app_ko.arb`, `app_en.arb` (`l10n.yaml`, 생성 `lib/l10n/gen/`). 영어에 빠진 키·한글·Jua에 없는 글자 검사 `test/l10n_test.dart` |
| 기기 언어 따르기 + 설정에서 수동 선택 | 있음 | 설정 → 언어: 자동 / 한국어 / English. `AppLanguage.resolve`, 저장 v8 `language` (새 설치 auto, 예전 저장값 ko) |
| 문장 조립기 (조사·셈 단위 / 관사·복수형) | 있음 | `lib/l10n/phrases.dart`, `ko/korean_phrases.dart`, `en/english_phrases.dart`. `test/phrases_test.dart` |
| 한국어 녹음 조각 선택이 그대로 | 있음 | `test/voice_ko_snapshot_test.dart`: 구조 바꾸기 전 코드로 만든 스냅숏(음성 문장 1044개 순서, 놀이 문제 12100문장, 1255문장의 mp3 조합·쉼)과 완전히 같음 |
| 음성 언어별 폴더 | 있음 | `assets/voice/ko/` (git mv, 파일 이름 v0001… 그대로), `assets/voice/en/`도 같은 구조(976개). 웹 서비스 워커는 예전 앱이 찾는 옛 경로를 ko로 돌려준다 |
| 녹음 없는 언어·문장 → 기기 음성 | 있음 | `DeviceAudio.route`/`loadVoicePack`. 영어도 녹음 조각, 녹음 없는 문장만 en-US TTS. `test/voice_locale_test.dart` |
| 영어 음성 녹음 | 있음 (2026-11-15) | `tool/gen_voice.command en`으로 976문장 = manifest 976 = mp3 976. MeloTTS EN-US + 만화 캐릭터 느낌 억양(약 370Hz, 튐·깨짐 고친 설정, 질문 3.2음절/초 이하, `tool/voice/child_voice.py` `VOICES["EN"]`). 실제 manifest로 놀이·화면 말이 모두 녹음 조각으로 나오는지 `test/voice_locale_test.dart`에서 확인 |
| 목소리 교체: Supertonic F3 + AI 합성 음성 고지 | 있음 (2026-12-05) | 사용자가 고른 시안 "09 슈퍼토닉F3_맑게_1반음"으로 녹음 2,525개(ko 1,320 + en 1,205)를 모두 다시 만듦. `tool/voice/supertonic_voice.py`: Supertonic 3 화자 F3, 빠르기 1.0, +1반음, 문장 끝 밝게(문장부호만; 짧은 문장의 "10개"를 모델이 잘못 읽어 합성 입력에서만 "열 개"·"십오 분"처럼 한글로 적음), 문장마다 씨앗 3개 → whisper-small 받아쓰기 + 억양(튐·거칠기·말끝 기울기)으로 고름, -16 LUFS, mp3 44.1kHz 96kbps. 파일 이름·manifest 그대로. 점검 표 `tool/voice_report/report_<언어>.tsv`(받아쓰기 fail: ko 38, en 5 — 대부분 낱글자·조사 조각·받아쓰기 버릇). 음성 크기 50.0MB → 57.3MB. 고지: 설정 '부모님께'(`settings_note6`, 글자만), 목소리 설명(`settings_voiceHint`), 라이선스 화면 'Supertonic (AI voice)'(`lib/core/credits.dart`, `assets/licenses/Supertonic-OpenRAIL-M.txt`), 스토어 설명, 개인정보처리방침. `test/ai_voice_notice_test.dart` |
| 목소리 교체: Qwen3-TTS (한국어 소희·영어 세레나) | 있음 (2026-12-25) | 사용자 결정(한국어 "너무 인위적이야" → 소희 선생님 말투, 영어 "3번 세레나"). `tool/voice/qwen_voice.py`: `Qwen3-TTS-12Hz-1.7B-CustomVoice`, 언어별 화자·선생님 말투 지시문(`LANG`), 문장마다 조각 3개(fail 이면 최대 9개) → whisper-small 받아쓰기 + 억양으로 고름, 짧은 줄(한국어 3음절 이하·영어 한 낱말)은 두 번 말하게 해서 앞 조각만(영어는 1.3초 이하 깨끗한 조각 먼저), -16 LUFS, mp3 96kbps. 영어 1,248줄: pass 1,221 · near 25 · fail 2("Camo uniform!"→Camel, "Bone!"→Bong — 귀로 확인), 약 2시간 24분, 영어 음성 28.7MB → 29.0MB. Supertonic 녹음은 더 싣지 않음: 쓰지 않던 ko `v1093`(지우개)·en `v0013`·`v0991`(지우개) 지움, 라이선스 화면·`assets/licenses/Supertonic-OpenRAIL-M.txt` 뺌, 고지(`settings_note6`)는 Qwen3-TTS 하나로. `test/ai_voice_notice_test.dart` |
| 영어 화면 넘침 | 있음 | `test/l10n_en_layout_test.dart` (568×320·844×390·1280×800, 화면 28종 × 한국어·영어), 미리보기 `test_preview/l10n_preview_test.dart` → `shots/l10n_<언어>_<화면>_<폭>.png` |
| 글꼴 | 있음 | Jua에 기본 라틴 글자가 있고 영어 화면 그림에서 깨짐·폭 넘침 없음 → 글꼴 추가 안 함 |
| 한국어로 남는 곳 | 허용 | `test/l10n_hangul_test.dart` 허용 목록: 한국어 원본 이름 자료(아이템·친구·탈것), 닉네임 비속어 거르기, 개발 진단 칸(`settings_diagnostics.dart`) |


## 16. 수익 규칙과 1회 해금 결제 (2026-11-15, monet)

사양 "현금 결제, 광고, 뽑기(가챠)는 없다"를 사용자 결정으로 바꿨다(MASTER_PROMPT 절대 원칙, CLAUDE.md). 판단 근거와 범위·가격은 `docs/MONETIZATION.md`.

| 사양 | 상태 | 현재 코드 / 메모 |
|---|---|---|
| 광고 없음 (영구) | 있음 | 광고 SDK 없음, AD_ID는 매니페스트에서 `tools:node="remove"` (`test/release_test.dart`) |
| 확률형 뽑기 없음 (영구) | 있음 | 상점은 고른 물건을 정해진 코인 값에 산다 |
| 코인 현금 판매 없음 (영구), 틀려도 차감 없음 | 있음 | 코인은 `Economy` 보상으로만 늘어난다 |
| 구독 없음 | 있음 | |
| 1회성 전체 해금 결제 (부모 확인 뒤, 아이 화면에 가격 없음) | 부분 (골격, 기능 플래그 꺼짐) | `core/features.dart` `kBillingEnabled = false`(웹은 항상 꺼짐). `services/entitlement.dart`(비소모성 `full_unlock`, 보류·복원·오프라인 캐시, `FreeTier`), `services/billing_store.dart`(in_app_purchase 3.3.1), `screens/unlock_screen.dart`(`openUnlock` → `confirmParent(force: true)` → 부모용 화면, ARB ko/en, 스토어 현지 가격). 꺼져 있으면 스토어 초기화·연결 없음, 전부 열림 |
| 무료 범위: 숫자 1~3·색깔 1~2·나머지 1단계, 로봇 옷, 열기구 | 있음 (플래그 켜졌을 때만) | `GameState.stageCap/unlockedStage/progressStage/stageNeedsUnlock/itemLocked/vehicleLocked`, `PurchaseResult.locked` |
| 잠긴 단계: 자물쇠만, 누르면 부모 확인 | 있음 (플래그 켜졌을 때만) | `stage_picker.dart` `_tap`, 자물쇠는 공용 `widgets/big_lock.dart`. 상점 잠긴 옷·탈것은 가격 대신 자물쇠, 입어 보기 없음 |
| 기존 사용자 보호 (산 것 계속 사용, 결제가 처음 켜질 때 열린 단계 유지) | 있음 | 저장 v10 `keepStages`(백업 포함), `unlocked`(백업 제외, 스토어 복원) |
| 실기기 결제 확인 | 없음 | 상품 등록 뒤 내부 테스트 트랙에서 (`MONETIZATION.md` 10절) |

## 17. README와 코드의 차이 (2026-12-04, docs1)

| README 내용 | 실제 코드 | 처리 |
|---|---|---|
| 내 가방 화면 (`screens/bag_screen.dart`) | **앱에서 들어갈 길이 없음.** lib에서 부르는 곳이 없고 테스트만 연다. 옷 입기·탈것 타기는 내 캐릭터 화면에 있다 | 파일을 지울지는 사용자 결정 (13장) |
| 연령 모드·프로필로 확장 | 프로필은 있음(2026-12-05, 20장). 연령 모드(새싹/반짝)는 **없음** | README를 코드에 맞게 고침 |
| iOS 앱 아이콘 | 있음. 처음 점검 때는 Flutter 기본 그림이었다 | 2026-12-04 해결 (12장, 18장) |
| 저장 버전 5, 화면 크기 5가지(320×568부터), 조각으로 수천 문장, 갈색 외곽선, 홈 큰 버튼 3개 | 저장 버전 10, 메인 화면 검사는 가로 6가지, 놀이 문장은 대부분 통문장 녹음, 외곽선 없는 그림체, 홈은 또 하기 + 버튼 3개 | README를 코드에 맞게 고침 |

실기기에서 확인하지 않은 것: INTERNET 권한을 뺀 release 빌드의 눈 지킴이, 눈 지킴이 발열, 실제 결제(플래그 꺼짐).

## 18. 디자인 1·2단계와 전체 점검 (2026-12-04)

**디자인.** 1단계에서 공통 색·배경·홈·놀이터를, 2단계에서 다섯 놀이·상점·내 캐릭터·결과 화면을 색종이 그림체(외곽선·그라데이션 없는 단색 면)로 통일했다.

**전체 점검.** `test/journey_test.dart`가 실제 앱으로 첫 실행 → 친구·이름 → 다섯 놀이 모든 단계(정답·오답) → 결과 → 상점 → 탈것 꾸미기 → 설정·백업·복원 → 재실행까지 돈다 (568·844·1280 × 한국어·영어). 예외·넘침·막다른 화면은 없었다.

| 찾은 것 | 고친 내용 |
|---|---|
| 568 이름 짓기: 이름 칸 글자가 "이름 □"로, 부모님 안내 끝줄이 잘림 | 작은 화면에서 여백·글자 크기를 줄여 다 보임 |
| 568 탈것 색칠: "코인을 모아요" 안내가 깨알같이 작음 | 아래 줄 전체에 두 줄로 |
| 탈것 꾸미기 탭·아래 버튼 48~52px, 친구 고르기 탭 52px | 60px, 탭에 그림을 함께 |
| 상점 물건 5개일 때 아랫줄 칸이 더 넓음 | 모든 칸을 같은 크기로, 덜 찬 줄은 가운데 |
| 오답 힌트 그림이 작음, 길 말풍선이 작고 깃발을 가림, 568에서 길 위 친구가 작음 | 힌트·말풍선·친구를 키우고 말풍선은 길 위로 |
| 소방관 공기통이 소화기처럼 보임 | 노란 통 두 개 + 어깨끈·눈금 |
| 부모용 결제 화면의 ₩가 네모 | 주아체에 없는 글자만 시스템 글꼴로 (`currencyFonts`) |
| 눈 쉬기 하늘·물감 방울의 그라데이션 | 단색 |
| iOS 앱 아이콘이 Flutter 기본 그림 | 풍선 아이콘 15개 |

**글자·숫자를 못 읽는 아이를 위한 말 안내** (앱이 읽어 준다. 마이크·음성 인식 없음)

| 어디 | 언제 무엇을 |
|---|---|
| 숫자 놀이 보기 (`choice_reader.dart`) | 4초쯤 안 누르면 문제마다 한 번, "다시 듣기" 뒤에는 바로, 왼쪽부터 읽으며 살짝 키움 |
| 결과 화면 | 6초쯤 가만히 있으면 "다음 단계로 가 볼까요?" 한 번 |
| 상점 | 코인이 모자라면 모으자고, 사기 확인에서 "살까요?" |
| 단계 카드·테마 탭·버튼 (`button_voice.dart`) | 꾹 누르면 이름 |

새 녹음은 한국어 19개·영어 20개이고, 기존 녹음 2,020개는 바뀌지 않았다. 테스트는 `test/voice_guide_test.dart`.

## 19. 한글·셈·시계·동전 놀이 (2026-12-05, games1)

| 항목 | 내용 |
|---|---|
| 놀이터 | 첫 쪽은 다섯 놀이 그대로, 큰 화살표로 넘긴 둘째 쪽에 새 놀이 |
| 영어 | 한글 놀이만 숨김 (`GameKind.playable`). 진행 기록은 남아 있어 한국어로 돌아오면 이어짐 |
| 저장 v11 | 새 놀이 진행 `plays`. 예전 진행·해금은 그대로 |
| 결제가 켜질 때 | 새 놀이는 1단계가 무료 (`FreeTier`). 지금은 꺼짐 |
| 녹음 | 한국어 257개·영어 209개 추가. 기존 2,059개는 바이트까지 그대로 |
| 테스트 | `test/new_games_test.dart`, `test/journey_test.dart`(모든 놀이 모든 단계) |

남은 점: "차"로 시작하는 쉬운 그림 낱말이 없어 "차"는 같은 글자 찾기에만 나온다. 새 녹음은 길이·음량만 재었고 사람이 듣지 않았다. 한 글자 "바"·"하"·"차"는 또렷한지 확인하지 못해서, 늘 낱말과 함께("바나나 할 때 바") 들려주고 보기를 하나씩 읽는 첫 글자 찾기에는 내지 않는다.

한 문제의 보기 글자는 모두 같은 크기로 쓴다 (숫자 놀이 포함, `BigText.like`).

## 20. 아이 프로필 (2026-12-05)

| 사양 | 상태 | 코드 |
|---|---|---|
| 최대 3명, 기록은 아이마다, 설정은 기기 공통 | 있음 | `services/child_profile.dart` `DeviceSettings.keys`, `services/storage_service.dart` |
| 추가·바꾸기·지우기 (부모 확인 뒤), 지우기 확인, 마지막 한 명 보호 | 있음 | `screens/children_screen.dart`, `GameState.addChild/switchChild/deleteChild` |
| "오늘은 여기까지!"에서 다른 아이로 바꾸기 | 있음 | `widgets/play_guard_overlay.dart` |
| 바뀐 아이를 말로 반기기 | 있음 (새 녹음 없음) | `GameState.takeWelcome` |
| 새 아이는 "좋아요"를 누를 때 처음 저장, 친구 고르기 ← 로 그만두기, 켤 때 덜 만든 아이 정리 (2026-12-25) | 있음 | `StorageService.startDraft/endDraft`(만드는 동안 저장 건너뜀), `GameState.addChild/cancelAddChild/_finishSetup`, `RootGate`(← 는 `addingChild`일 때만), `StorageService._dropUnfinished`, 저장 v15 `setupDone`(예전 아이는 이름 짓기를 지났거나 기본 이름이 아닌 이름이 있으면 마친 아이). 복구한 백업이 지금 아이를 덜 만든 아이로 만들지 않음. 예전 앱이 남긴 덜 만든 아이(기본 이름 '꼬마친구' + 이름 짓기 전)와, 예전 앱에서 '기록 모두 지우기' 뒤 아직 이름을 다시 짓지 않은 형제는 v15로 열 때 지워진다 |
| 새싹/반짝 모드, 난이도 자동 조절, 계절 지도, 부모 화면 | 없음 | 이번 범위가 아님 |

테스트는 `test/children_test.dart`, 그림은 `test_preview/children_preview_test.dart`. 실기기에서는 아직 확인하지 않았다.

## 21. 캐릭터를 콕 누르면 몸짓과 효과음만 (2026-12-06~07, sound1)

| 사양 | 상태 | 코드 |
|---|---|---|
| 캐릭터를 콕 누르면 몸짓 + `poke.wav`만 (말·동물 소리 없음) | 있음 | `widgets/poke_character.dart` `PokeCharacterState._poke`: 누를 때마다 폴짝 → 흔들 → 쭉, `Sfx.poke`. 홈·놀이터·내 캐릭터·상점·결과 화면이 모두 이 위젯을 쓴다. 효과음을 끄면 몸짓만 |
| 동물 소리 | 뺌 (2026-12-07 사용자 결정) | 흉내말 녹음(12-06 1차)도, Commons 진짜 동물 녹음(12-06 2차)도 모두 뺐다. 녹음·소리 파일·출처 글·만드는 도구 없음 |
| 이름 소개 "나는 호랑이야!" | 있음 | 친구 고르기에서만 (꾹 누르기 이름 소개 없음). 아이가 바뀐 뒤 인사(`GameState.takeWelcome` "안녕! 나는 호랑이야!")는 예전 그대로 |
| 옛 콕 말 "안녕!"·"나는 ○○야!"·"간지러워!"·"같이 놀자!"·"또 만져 줘!" | 뺌 | "간지러워!"·"같이 놀자!"·"또 만져 줘!"(영어 3개)는 다른 곳에서 안 써서 문구·녹음·manifest에서도 지움. "안녕!"·"나는 ○○야!"는 인사·친구 고르기에서 계속 씀 |

테스트는 `test/ux_test.dart` '캐릭터 콕 누르기' (누르면 poke.wav와 몸짓만·말 없음, 꾹 눌러도 이름 없음, 친구 고르기는 이름, 효과음 끄면 몸짓만, 옛 말·흉내말이 녹음 목록에 없음).

## 22. 테스터 보고 다듬기 (2026-12-18, ux3)

| 보고 | 상태 | 원인 → 고친 곳 |
|---|---|---|
| 놀이 중 세로로 돌렸다 오면 홈으로, 1번 문제부터 | 고침 | 원인: `app.dart` `_frame`이 세로 창이면 `MaterialApp.builder`의 child(Navigator) 대신 `RotateHint`만 돌려줘서 화면 쌓임과 놀이 상태가 통째로 버려졌다. → 세로 안내는 화면 위 덮개(Stack), 밑 화면은 `Sideways`(가로 크기 그대로 Offstage)로 남기고, 감싸는 모양이 바뀌어도 같은 화면이 되게 `GlobalKey`로 묶었다. 세로 동안 `GameState.rotatedAway` → TickerMode 끔·공용 시계·음악 멈춤·말 멈춤, 놀이는 멈춤 화면(`GameFrame`). 멈춤 화면 동안 같이 세기·다음 문제 넘어가기는 `GameState.untilPlaying()`으로 기다린다 |
| 한 판 진행이 화면 안에만 있음 | 고침 | `services/round_memo.dart` `RoundMemo`(GameState.rounds, 메모리에만): 문제 번호·발자국·코인·별·지금 문제(틀린 보기 포함)를 놀이·단계별로 남기고, 화면이 다시 만들어지면 그 자리에서 이어 간다. 판을 끝내면 비우고, 아이 바꾸기·기록 지우기·백업 복구 때 모두 비운다. 9개 놀이 모두 (`QuizSession.roundState/adoptRound`, 숫자·색깔은 화면에서 직접) |
| 힌트 뒤 정답인데 제목이 "같이 세어 볼까요?", 말풍선에 지난 말 | 고침 | `CountBoard.title`이 늘 같은 글이었다 → 맞혔을 때는 별 셋(`CountBoard.cheerKey`). 판이 내려가면 말풍선 "다시 찾아볼까요?" |
| 세는 동안 숫자 버튼을 눌러도 반응 없음 | 고침 | 판이 `AbsorbPointer`로 누르기를 삼켰다 → `BlockedNudge`(quiz_widgets.dart): 누르면 판이 살짝 흔들리고 `Sfx.tap` |
| 친구 고르기 칸 위아래 빈자리, 몸이 잘림 | 고침 | 칸을 정사각형으로 묶어서 태블릿에서 높이가 남았고, `ZodiacTile.face`(얼굴 영역 200×168)만 잘라 그렸다 → `FriendPager.cellSize`(높이를 다 쓰고 세로 1.3배까지), `ZodiacTile.body`(24마리 그림이 모두 들어가는 상자, 픽셀 검사 테스트) |
| 이름 짓기: 안내 글이 작고 길다, 친구가 구석에 작다 | 고침 | 안내 한두 줄·18px(작은 휴대폰 16px), 친구는 왼쪽 칸 가운데 크게(`NicknameScreen.characterSize`), 주사위 단추 `widgets/dice_button.dart`(새 녹음 "아무거나 지어 줘"/"Pick any name") |
| 한 번에 맞힘과 힌트 뒤 정답의 구분 (따로 커밋) | 있음 | 코인은 원래 2 / 1로 달랐다(`Economy.correctFirstTry/correctAfterRetry`, 테스터의 "같은 +1"은 사실과 다름), 발자국은 둘 다 1. 한 번에 맞히면 `CoinPop.sparkle`(금빛 반짝이 `FirstTrySparklePainter`) + `SceneGame.celebrateWith(sparkle: true)`(큰 금별 고리). 9개 놀이 모두. 보상은 그대로. 테스트 `test/first_try_sparkle_test.dart`, 그림 `shots/first_try_sparkle_*` |
| 세로 안내의 별이 가만히 있음 | 고침 | `widgets/rotate_phone.dart` `RotatePhonePainter`: 세로 폰 → 옆으로 눕기 → 화면에 웃는 해. 덮개 전용 시계 `SlowClock.cover`(밑 화면 시계는 멈춤)로 4번 보여 주고 멈춘다 |

테스트: `test/rotation_resume_test.dart`(세로로 돌렸다 오기, 9개 놀이 화면 다시 만들기), `test/tester_report_ux_test.dart`(숫자판 제목·말풍선·흔들림, 온몸 픽셀 검사, 칸 크기, 주사위·안내 줄 수), `test/polish_test.dart` 세로 안내. 그림: `test_preview/tester_report_preview_test.dart` (`shots/portrait_*`, `hint_nudge_*`, `hint_after_*`, `hint_correct_*`).

## 23. 테스터 보고 2차: 서비스 워커·오프라인 줄·정답 전환 (2026-12-18, webfix3)

| 보고 | 상태 | 원인 → 고친 곳 |
|---|---|---|
| 열 때마다 `offline_sw.js` 등록 실패, 다시 해도 매번 실패 | 고침 (테스터 브라우저는 서비스 워커 자체를 막음) | 테스터 브라우저(데스크톱 앱 안 Chromium 156)는 어떤 스크립트를 등록해도 같은 오류 → 그 브라우저 사정. 앱 쪽 점검: scope·경로는 `<base>` 기준으로 맞았고 중복 등록도 없었다. 다만 (1) 첫 화면만 기다리고 load 는 기다리지 않음, (2) 이미 맡고 있는 워커가 있어도 `register()`를 불러 비행기 모드로 열면 실패로 보임, (3) 페이지마다 4번씩 끝없이 다시 함, (4) 설치가 뼈대 52개(45MB, MediaPipe 포함) 중 하나만 실패해도 통째로 실패. → `web/offline.js`: 첫 화면과 load 둘 다 뒤에 한 번, 이미 맡고 있으면 register 없이 그 등록을 씀, 세션(sessionStorage)마다 2번까지만, 예전 `flutter_service_worker.js` 등록은 지움, `?debug=1`이면 마지막 오류(단계·메시지)를 콘솔과 설정 줄에. `web/offline_sw.js`: 설치는 앱이 뜨는 데 필요한 뼈대만(녹음·MediaPipe·효과음·NOTICES 빼고), 파일별 실패는 건너뛰고 던지지 않음, 나머지는 켜진 뒤 화면이 부탁하면(`fill`) 2개씩, `crypto.subtle` 없으면 내용 확인만 건너뜀. `tool/build_web.sh`: `--pwa-strategy=none`, `flutter_service_worker.js` 자리에는 스스로 등록을 지우는 작은 워커 |
| 설정 맨 아래 "오프라인 사용 준비: 사용 불가"만 나와 부모님이 할 일을 모름 | 고침 | `screens/settings_offline.dart`: '부모님께' 고정 안내 밖의 따로 한 줄, 상태마다 아이콘·색(완료 초록 체크 / 받는 중 파란 내려받기 / 사용 불가 주황 와이파이). 문구 ko·en (글자만, 웹만) |
| 한 번에 정답 직후 0.5초쯤 세기 숫자·별이 사라지는 1·2·3 버튼 위에 겹쳐 보임 | 고침 | 판이 버튼 위에서 0.26초 동안 서서히 나타났다(버튼은 그대로) → 버튼 묶음이 0.22초에 먼저 사라지고(`NumberGameScreen.choicesFade`), 그 뒤에 판이 뜬다. 오답 때도 같다 |
| 세기 판 숫자가 사과 위 숫자보다 한 박자 늦게 바뀜 | 고침 | 도장 숫자는 떨어지기 시작할 때 보이는데 판 숫자는 닿는 순간(`Stamped.impactDelay`, 약 0.22초 뒤)에 바뀌었다 → 같은 순간에 바뀌고, 판 숫자도 도장처럼 크게 나타났다 닿는 순간 내려앉는다. 소리·진동·목소리는 그대로 닿는 순간 |

테스트: `test/web_prefetch_test.dart`(설정 줄 세 상태의 문구·아이콘·색, 개발자 모드 오류 줄, 등록·설치 약속), `test/web_offline_test.dart`(Flutter 기본 워커 자리의 지우기 워커), `test/play_polish_test.dart`(버튼이 다 사라진 뒤 판, 판 숫자 = 도장 수, 닿는 순간 소리). 헤드리스 Chromium·WebKit 확인은 커밋 메시지 참고.

## 24. 친구 그림을 이미지 에셋으로, 옷 상점 닫기 (2026-12-24, 1단계)

사양 변경 (사용자 결정): "모든 그림은 코드로" → **친구와 탈것은 그림 파일, 나머지는 코드**. MASTER_PROMPT 아트 절·옷 꾸미기 절, CLAUDE.md를 함께 고쳤다.

| 항목 | 상태 | 코드 / 메모 |
|---|---|---|
| 친구 24마리 정면 그림 + 앉은 그림 13장 | 있음 | `assets/chars/*.webp` (37개, 약 2.4MB), `tool/make_char_assets.py`, `lib/character/friend_art.dart` (`FriendArt`: 한 번 풀어 기억, 시작할 때 지금 친구를 미리 풀기, 작은 칸은 작은 그림) |
| 발 위치 | 있음 | 예전 그림과 같은 땅(캐릭터 좌표 200×240에서 발바닥 y 232, 키 200, 폭 최대 232) |
| 기분 (기쁨·생각) | 부분 | 표정 그림 없이 기본 그림 하나. 기쁨 = 통통, 생각 = 갸웃 (`CharacterView`, 공용 20fps 시계) |
| 이동 (놀이 길·놀이터) | 있음 | 정면 그대로 통통 뛰며 이동 (`WalkView`/`WalkPainter.hop`). 옆모습 걷기는 지움 |
| 탈것 타기 | 있음 | 2단계(아래 25절)에서 정면 탈것 그림과 함께 다시 만듦 |
| 옷 상점 | 닫음 | `kWearablesOpen = false`: 상점은 탈것만, 내 캐릭터는 내 탈것만, 가방은 가진 탈것. 옷 사기·입기 막음 |
| 저장 v12 | 있음 | 가진 옷 값만큼 코인 돌려주기, 가진 옷·입은 옷 비우기 (아이마다, 백업 복원 포함). `test/friend_art_test.dart` |
| 웹 오프라인 | 있음 | `tool/web_offline_list.py`가 빌드 폴더 전체를 훑으므로 `assets/assets/chars/*.webp`도 목록에 들어간다 (테스트 추가) |
| 남은 코드 | 메모 | `RiderPose`·옛 탈것 그림은 2단계에서 지움. `AnimalPainter`·`item_art`·`ItemThumb`는 닫아 둔 옷 상점 코드(`kWearablesOpen`)가 아직 써서 남겨 둠 |

검증: `flutter test` **1137개 전부 통과** (전 1134개: 옷 상점 테스트를 빼고 친구 그림·환불·상점 닫기 테스트를 더함), `flutter analyze` **0건**, `flutter test test_preview --update-goldens` **886개 통과**.

## 25. 탈것 그림을 이미지 에셋으로, 정면 앉아 타기 (2026-12-24, 2단계)

| 항목 | 상태 | 코드 / 메모 |
|---|---|---|
| 탈것 7종 그림 | 있음 | 제미나이 v3 그림. `tool/make_vehicle_assets.py`(설정 `tool/vehicle/ride.json`) → `assets/vehicles/*.webp` 30개(약 457KB) + `lib/vehicle/vehicle_art_data.dart` |
| 정면 앉아 타기 | 있음 | 바탕 → 친구 → 앞 조각 → 유리. 머리 폭 맞춤, 두 눈 가운데를 자리 가운데에. 열기구는 바구니 테두리 아래로 바구니 안에서만 보임. 카드는 자리 가운데 기준 |
| 색칠 | 있음 | 차체·포인트 칠하기 층 + `ColorFilter.matrix` (그늘·반짝임 유지). 처음 색 = 원래 그림 |
| 스티커 | 있음 | 차체 안에만 보임(스티커 자리 그림), 놓을 수 있는 칸 안에만. 겹치면 덮어쓰기, 같은 스티커로 누르면 떼기 (지우개 지움) |
| 저장 v13 | 있음 | 예전 스티커 자리(300×200 칸 비율)를 새 그림의 스티커 자리로 옮김 (`SaveData.movedSticker`) |
| 놀이 길 | 있음 | 정면 탈것이 옆으로 가며 통통·기우뚱 (`RideView`) |
| 탈것 소리·바퀴 돌기 | 없음 | 그림 파일이라 바퀴·불꽃이 움직이지 않는다 (통통 튀기로 대신) |

검증: `flutter test` **1160개 전부 통과** (전 1137개), `flutter analyze` **0건**. 미리 보기: `test_preview/shots/ride_all24_a.png`·`ride_all24_b.png`(24친구 × 7종), `vehicle.png`(색·스티커), `ride_game_844_car.png`(놀이 길).

## 26. 친구 전용 꾸미기 (2026-12-24, 사용자 결정)

| 항목 | 상태 | 코드 / 메모 |
|---|---|---|
| 친구마다 두 가지: 꾸민 모습 60코인, 곁 소품 40코인 | 있음 | `lib/data/friend_decor.dart` (`FriendDecors`, id `<친구>_outfit`·`<친구>_side`, 한국어 이름은 `KoreanPhrases.decorName`, 영어 `EnglishPhrases.decorName`) |
| 그림 파일 | 있음 | `tool/make_char_assets.py decor` → `assets/chars/<id>_outfit.webp` 24개(약 1.87MB), `assets/items/<id>_side.webp` 24개(약 0.26MB, 높이 256), 자리 자료 `lib/character/friend_decor_data.dart`. 꾸민 그림은 몸 아래쪽(키의 42%) 모양이 가장 잘 겹치는 배율·가로 자리로 맞춤(겹침 0.95~0.995), 맨몸과 같은 px 배율로 저장 |
| 입고 벗어도 몸이 그대로 | 있음 | `FriendArt.decorRect`/`mapDecor`: 맨몸 그림 자리를 구한 뒤 자료의 사각형으로 옮김. 미리보기 `shots/decor_toggle.png`(맨몸 / 꾸민 / +곁 소품 / 겹쳐 보기, 발 줄 빨간 선) |
| 곁 소품 자리 | 있음 | `design_mock/items/dress.py` 규칙(키의 32%, 발 왼쪽, 아래를 발 줄에, 친구별 gap·x·dy)을 스크립트에 옮김. `CharacterView`에서 친구와 따로 그려 친구가 뛰어도 땅에 가만히 |
| 상점 | 있음 | 오른쪽 위 탈것·꾸미기 탭. 꾸미기 탭은 지금 친구의 두 칸, 누르면 이름 말하기 + 입어 보기, 코인으로만 사기(✔/✖ 확인, 사면 바로 입음), 모자라면 모으자는 안내. 결제·자물쇠 없음 |
| 내 캐릭터 | 있음 | 꾸미기 탭: 산 것만, 누르면 이름 말하고 입기/다시 누르면 벗기, 입은 칸은 초록 테두리 + 체크(`GoodsTile.greenRing`). 없으면 상점(꾸미기 탭) 가기 |
| 보이는 곳 | 있음 | `CharacterView`가 `GameState.lookOf`로 그림(홈·놀이터·놀이·결과·내 캐릭터·상점·친구 고르기). 길 가기(`WalkView`)는 꾸민 모습만 |
| 탈것에 탈 때 | 있음 | 앉은 그림으로 타는 13마리는 맨몸 앉은 그림, 서서 타는 11마리는 꾸민 모습(`VehiclePainter.ridesInOutfit`, 맨몸 자리에서 옮겨 눈 자리 같음). 곁 소품은 타는 동안 안 보임. 창틀(`riderClip`)에 모자 끝이 가려질 수 있음 (`shots/decor_ride.png`) |
| 저장 v14 | 있음 | `decor`(가진 것)·`decorOn`(입은 것, 가진 것 안에서만), 백업 포함. v13→14는 빈 목록 |
| 녹음 | 있음 | 이름 25개(꾸민 모습 + 곁 소품 24, 사과·딸기 등 일부는 이미 있던 조각) ko 23개·en 46개 새로 녹음(Supertonic F3). 받아쓰기 점검 fail: "뼈다귀"(뼈다기로 들림), "북"(한 글자) — 귀로 확인 필요 |
| 하얀 소품 가장자리 | 부분 | 프테라노돈 종이비행기·용 여의주(구름) 둘레에 흰 테가 조금 남음 (원본 그림 그대로, 받아들임) |

검증: `flutter test` **1252개 전부 통과** (전 1221개, `test/friend_decor_test.dart` 31개 추가), `flutter analyze` **0건**, `flutter test test_preview --update-goldens` **904개 통과** (`shots/decor_<home·character·shop·shop_try·game·game_ride>_<568·844·1280>.png`, `decor_ride.png`, `decor_toggle.png`, `decor_tabs.png`).

## 27. 디자인 일관성 정리 (2026-12-25, 사용자 결정)

| 항목 | 상태 | 코드 / 메모 |
|---|---|---|
| B1 디자인 토큰 | 있음 | `lib/theme/app_tokens.dart` (`AppColors` 바탕 3·글자 1·강조 1·카드·테두리, `AppRadius` 16/28, `AppShadow` 5px 단색, `AppBorder` 3px, `AppText` 28/22/20/18, `AppArt` 외곽선 #5A2A16). 예전 `Palette`·`Radii`·`TextSizes`·`Raised`·`Depth`는 새 값의 별칭으로 남김 |
| B1 공통 위젯 | 있음 | `lib/theme/app_widgets.dart`: `AppIconButton`·`AppCard`·`AppPillButton`(plain/accent/danger)·`SpeechBubble`·`QuestionCard`·`ProgressTrack`. 예전 `RoundIconButton`·`CreamCard`·`PillButton`·`FlatRoundButton`·`FlatPill` 삭제, 모든 화면이 새 위젯 사용 |
| B2 스티커 그림체 | 있음 | `lib/theme/sticker_paint.dart` `stickerShape`(채움 → 오른쪽 아래 음영 → 하이라이트 점 → 갈색 외곽선, 화면 1.5~3.2px). `cutPaper`·놀이 물건(`object_art`)·놀이터 그림·시계·동전·코인·별·발자국·이름표 그림이 사용. 숫자·글자 블록은 하이라이트 점 없음(글자와 겹침) |
| B2 홈 상점 칸 | 있음 | 상점의 빨간 자동차 그림 파일(`VehiclePainter` car, `fit`) 그대로 |
| B2 새 이미지 에셋 | 필요 없음 | 모두 CustomPainter로 맞춤 |
| B3 놀이터 이름표 | 있음 | 흰 알약 + 남색 글자, 놀이 색은 왼쪽 동그라미 그림(`GameBadgePainter(ring: true)`)에만 |
| B3·B4 홈 | 있음 | 흰 `AppCard` 칸 + 연한 그림 칸(`artTint`). 이어서 하기 칸만 강조색 ▶(↻ 대신), 놀이 그림 + 발자국 n/5(`RoundMemo`의 하다 만 판). 친구는 왼쪽 한 번. 내 캐릭터 칸 = 옷걸이 + 리본(`HangerPainter`) |
| B5 놀이 화면 | 있음 | `GameFrame`: 흰 멈춤 `AppIconButton`, 짧은 꼬리 `SpeechBubble`, 가운데 `QuestionCard`(내용 밖 8px에 그려 크기 그대로), 하단 `ProgressTrack`(깃발이 문제 칸에 가리지 않게 위에 그림). 울타리는 배경으로 남았지만 대부분 문제 칸 뒤에 가려짐 |
| B5 결과 화면 | 있음 | 다음에 누를 단추만 강조색, 나머지 흰색. 덮는 막은 어두운 막. 놀이 색은 왼쪽 그림 칸(햇살)에만 |
| B6 상점 탭 | 있음 | 높이 76, 탈것·친구 그림 아이콘 + 28px 글자, 고른 탭 강조색 |
| B6 칸 그림 | 있음 | 탈것 칸은 `VehiclePainter(fit: true)`로 칸에 꽉 차게(폭 약 80%). 상태 띠 바탕은 한 색, 상태는 띠 안 그림으로 |
| B6 내 캐릭터 빈 화면 | 있음 | 바닥의 빈 옷걸이대(`HangerStandPainter`) + 바로 아래 강조색 "상점 가기" |
| B6 탱크 → 소방차 | 있음 (2026-12-27) | id `firetruck`, 이름 소방차/Fire truck, 처음 색 빨강, 값 50. 저장 v16(`_v15to16`)이 탱크·탱크용 색·칠한 색·스티커·타는 탈것을 소방차로 옮기고 초록을 선물. 새 녹음 ko v1379 · en v1254·v1255 (예전 v0368 · v0379·v0380 지움). 소방차 그림 넣음(`tool/make_vehicle_assets.py`), 탱크 스티커는 v16 단계에서 소방차 스티커 자리로 옮김 |
| 부모님 화면 | 부분 | 설정·백업 등은 공통 위젯으로 바꿨지만 내부 목록 글자 일부는 예전 크기(부모님 보조 14px) |

검증: `flutter test` **1266개 전부 통과** (전 1252개, `test/design_system_test.dart` 14개 추가), `flutter analyze` **0건**, `flutter test test_preview --update-goldens` 통과 (`shots/design_<home·playground·playground2·number·hangul·shop·shop_decor·character·character_empty>_<1024·740>.png`). 전후 비교: `~/alokdev/design_mock/디자인정리_전후.png`.
