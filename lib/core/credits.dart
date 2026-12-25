/// 앱에 담긴 제3자 자료의 출처·라이선스 글 (설정 → 오픈소스 라이선스에 표시)
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 번들 글꼴 Jua (SIL OFL 1.1)
const juaLicenseAsset = 'assets/licenses/Jua-OFL.txt';

/// 영어 녹음 목소리를 만든 음성 합성 모델 Supertonic 3 (Supertone Inc., OpenRAIL-M).
/// 라이선스(Attachment A (e))가 기계가 만든 소리임을 밝히라고 해서, 글 맨 앞에 AI 합성 음성 고지를 둔다.
/// (부모님 화면 '부모님께'에도 같은 고지가 글자로 있다: settings_note6)
const supertonicLicenseAsset = 'assets/licenses/Supertonic-OpenRAIL-M.txt';

/// 라이선스 화면 이름표
const supertonicLicenseName = 'Supertonic (AI voice)';

/// 한국어 녹음 목소리를 만든 음성 합성 모델 Qwen3-TTS (Alibaba Cloud Qwen, Apache-2.0, 2026-12-25).
/// 글 맨 앞에 AI 합성 음성 고지를 두고 Apache-2.0 전문을 붙인다.
const qwenTtsLicenseAsset = 'assets/licenses/Qwen3-TTS-Apache-2.0.txt';

/// 라이선스 화면 이름표
const qwenTtsLicenseName = 'Qwen3-TTS (AI voice)';

/// 앱 라이선스 화면(showLicensePage)에 번들 자료 라이선스를 등록한다. main()에서 한 번 부른다.
void registerLicenses() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      ['Jua font'],
      await rootBundle.loadString(juaLicenseAsset),
    );
    yield LicenseEntryWithLineBreaks(
      [supertonicLicenseName],
      await rootBundle.loadString(supertonicLicenseAsset),
    );
    yield LicenseEntryWithLineBreaks(
      [qwenTtsLicenseName],
      await rootBundle.loadString(qwenTtsLicenseAsset),
    );
  });
}
