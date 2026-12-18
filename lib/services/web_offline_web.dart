import 'dart:js_interop';

import 'web_offline.dart';

@JS('alokOffline')
external _Api? get _api;

extension type _Api(JSObject _) implements JSObject {
  external bool controlled();
  external JSPromise<JSBoolean> settled();
  external JSPromise<_Status> status(String locale);
}

extension type _Status(JSObject _) implements JSObject {
  external String get state;
  external int get done;
  external int get total;
  external bool get controlled;
  external JSArray<JSString>? get missing;
  external String? get error;
}

/// 웹: web/offline.js 가 알려 주는 서비스 워커 상태
class WebOffline {
  WebOffline._();

  static bool get supported => _api != null;

  /// 이 화면이 서비스 워커를 거치는지
  static bool get controlled {
    try {
      return _api?.controlled() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// 워커가 이 화면을 맡거나 못 맡는 것이 정해질 때까지 (true = 맡음)
  static Future<bool> settled() async {
    final api = _api;
    if (api == null) return false;
    try {
      return (await api.settled().toDart).toDart;
    } catch (_) {
      return false;
    }
  }

  static Future<OfflineStatus> status(String locale) async {
    final api = _api;
    if (api == null) return const OfflineStatus(OfflineState.unavailable);
    try {
      final s = await api.status(locale).toDart;
      return OfflineStatus(
        switch (s.state) {
          'ready' => OfflineState.ready,
          'loading' => OfflineState.loading,
          _ => OfflineState.unavailable,
        },
        done: s.done,
        total: s.total,
        controlled: s.controlled,
        missing: s.missing?.toDart.map((e) => e.toDart).toList(),
        debugError: s.error,
      );
    } catch (_) {
      return const OfflineStatus(OfflineState.unavailable);
    }
  }
}
