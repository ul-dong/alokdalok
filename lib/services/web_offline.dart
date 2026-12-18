// 웹 오프라인 준비 상태 (web/offline.js, web/offline_sw.js). 앱(안드로이드·iOS)에서는 늘 "해당 없음".
export 'web_offline_stub.dart'
    if (dart.library.js_interop) 'web_offline_web.dart';

/// 오프라인 준비 상태
enum OfflineState { ready, loading, unavailable }

class OfflineStatus {
  const OfflineStatus(
    this.state, {
    this.done = 0,
    this.total = 0,
    this.controlled = false,
    this.missing,
    this.debugError,
  });

  final OfflineState state;
  final int done, total;

  /// 이 화면이 서비스 워커를 거치는지 (받은 파일이 워커 캐시에 담긴다)
  final bool controlled;

  /// 워커 캐시에 아직 없는 지금 언어 녹음 (assets/... 주소). 모르면 null
  final List<String>? missing;

  /// 개발자 모드(?debug=1)에서만: 마지막 서비스 워커 등록 실패 ("단계: 오류 메시지"). 평소에는 null
  final String? debugError;

  /// 받는 중 몇 % (0~99)
  int get percent =>
      total <= 0 ? 0 : (done * 100 ~/ total).clamp(0, done >= total ? 100 : 99);
}
