/// 앱에 담긴 제3자 자료의 출처·라이선스 글 (설정 → 오픈소스 라이선스에 표시)
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 번들 글꼴 Jua (SIL OFL 1.1)
const juaLicenseAsset = 'assets/licenses/Jua-OFL.txt';

/// 녹음 목소리를 만든 음성 합성 모델 Supertonic 3 (Supertone Inc., OpenRAIL-M).
/// 라이선스(Attachment A (e))가 기계가 만든 소리임을 밝히라고 해서, 글 맨 앞에 AI 합성 음성 고지를 둔다.
/// (부모님 화면 '부모님께'에도 같은 고지가 글자로 있다: settings_note6)
const supertonicLicenseAsset = 'assets/licenses/Supertonic-OpenRAIL-M.txt';

/// 라이선스 화면 이름표
const supertonicLicenseName = 'Supertonic (AI voice)';

/// 캐릭터를 누르면 나는 진짜 동물 소리 (Wikimedia Commons의 퍼블릭 도메인·CC0 녹음을 다듬음).
/// 라이선스가 표시를 요구하지 않지만, 어떤 파일을 어떻게 잘랐는지 출처를 적어 둔다.
const animalSoundsSourcesAsset = 'assets/licenses/animal_sounds_sources.txt';

/// 라이선스 화면 이름표
const animalSoundsName = 'Animal sounds (Wikimedia Commons, PD/CC0)';

/// 앱 라이선스 화면(showLicensePage)에 번들 자료 라이선스를 등록한다. main()에서 한 번 부른다.
void registerLicenses() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Jua font',
    ], await rootBundle.loadString(juaLicenseAsset));
    yield LicenseEntryWithLineBreaks([
      supertonicLicenseName,
    ], await rootBundle.loadString(supertonicLicenseAsset));
  });
}
