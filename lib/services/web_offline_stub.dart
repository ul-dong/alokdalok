import 'web_offline.dart';

/// 앱(안드로이드·iOS): 오프라인 준비를 따로 하지 않는다 (모든 파일이 앱 안에 있다)
class WebOffline {
  WebOffline._();
  static bool get supported => false;
  static bool get controlled => false;
  static Future<bool> settled() async => false;
  static Future<OfflineStatus> status(String locale) async =>
      const OfflineStatus(OfflineState.unavailable);
}
