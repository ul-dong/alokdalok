import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'child_profile.dart';
import 'save_data.dart';

/// 기기 내부 저장소. 서버 전송은 없다. 아이마다 저장 자리가 따로 있다.
///
/// ```
/// alokdalok_save            첫째 자리 (프로필이 없던 때와 같은 이름: 옛 기록이 그대로 첫째 아이)
/// alokdalok_save_2, _3      둘째·셋째 자리
/// <자리>_backup             그 아이의 직전 저장값
/// alokdalok_profiles        지금 아이와 순서     (아이가 둘이 된 뒤에만 쓴다)
/// alokdalok_device          기기 공통 값         (아이가 둘이 된 뒤에만 쓴다)
/// ```
///
/// 저장 자리에 값이 있으면 그 아이가 있는 것이다. 나머지 두 값은 깨지거나 없어도 되살릴 수 있다
/// (순서는 자리 번호, 기기 공통 값은 아이 저장값 안의 사본).
///
/// "아이 추가"로 만드는 새 아이는 "좋아요"를 누를 때까지 메모리에만 있다 ([startDraft]~[select]).
/// 그동안의 [save]는 아무것도 쓰지 않고, 자리와 순서도 그대로다.
abstract class StorageService {
  static const firstKey = 'alokdalok_save';
  static const profilesKey = 'alokdalok_profiles';
  static const deviceKey = 'alokdalok_device';

  static String keyOf(int child) =>
      child == 1 ? firstKey : '${firstKey}_$child';
  static String backupKeyOf(int child) => '${keyOf(child)}_backup';

  /// 저장된 값 그대로 (없으면 null). 문자열이 아니게 손상됐을 수도 있다.
  FutureOr<Object?> readValue(String key);
  FutureOr<void> writeValue(String key, String value);
  FutureOr<void> removeValue(String key);

  List<int> _children = const [1];
  int _current = 1;

  /// 아이가 둘이 된 적이 있어 기기 공통 값을 따로 저장하는지
  bool _shared = false;
  String? _savedDevice;

  /// 새 아이를 만드는 중인지 (이 동안은 아무것도 저장하지 않는다)
  bool _drafting = false;
  bool get drafting => _drafting;

  /// 새 아이 만들기를 시작한다: 지금 아이와 순서는 그대로 두고, [select]나 [endDraft]까지
  /// [save]를 모두 건너뛴다 (지금 자리에 새 아이 값이 덮어쓰이지 않게).
  void startDraft() => _drafting = true;

  /// 새 아이 만들기를 그만둔다 (아무것도 쓰지 않았으니 지울 것도 없다)
  void endDraft() => _drafting = false;

  /// 아이 자리 (보여 주는 순서)
  List<int> get children => List.unmodifiable(_children);

  /// 지금 아이. [save]는 부른 순간의 이 자리에 쓴다.
  int get current => _current;

  /// 새 아이가 쓸 빈 자리 (다 찼으면 null)
  int? get freeSlot {
    for (var i = 1; i <= ChildProfile.maxChildren; i++) {
      if (!_children.contains(i)) return i;
    }
    return null;
  }

  // 쓰기는 부른 순서대로 하나씩 한다 (늦게 시작한 저장이 앞 저장을 덮지 않게)
  Future<void>? _busy;
  Future<T> _inOrder<T>(Future<T> Function() job) async {
    final before = _busy;
    final done = Completer<void>();
    _busy = done.future;
    try {
      if (before != null) await before;
      return await job();
    } finally {
      if (identical(_busy, done.future)) _busy = null;
      done.complete();
    }
  }

  /// 지금 아이의 기록. 저장소를 열 수 없어도 기본값으로 시작한다.
  Future<SaveData> load() => _inOrder(() async {
    try {
      final found = <int>[
        for (var i = 1; i <= ChildProfile.maxChildren; i++)
          if (await readValue(keyOf(i)) != null ||
              await readValue(backupKeyOf(i)) != null)
            i,
      ];
      final book = _parse(await readValue(profilesKey)) ?? const {};
      final order = book['order'];
      _children = {
        if (order is List) ...order.whereType<int>().where(found.contains),
        ...found,
      }.toList();
      if (_children.isEmpty) _children = const [1];
      final current = book['current'];
      _current = _children.contains(current) ? current as int : _children.first;
      _drafting = false;
      await _dropUnfinished();
      _savedDevice = null;
      final device = await readValue(deviceKey);
      _shared = device != null || _children.length > 1;
      final data = await _record(_current);
      return _withDevice(_parse(device), data);
    } catch (_) {
      return SaveData.initial();
    }
  });

  /// 앱을 열 때: 다 만들지 않은 아이(`setupDone` false)가 있고 다 만든 아이도 있으면 덜 만든 아이를 지우고,
  /// 지금 아이가 지워졌으면 마지막으로 놀던 다 만든 아이(오늘 논 날이 가장 늦은 아이, 같으면 앞 순서)로 시작한다.
  /// 덜 만든 아이밖에 없으면 그대로 둔다 (친구 고르기부터 시작한다). 읽지 못한 기록은 지우지 않는다.
  Future<void> _dropUnfinished() async {
    final records = <int, SaveData>{
      for (final i in _children)
        i: ?await _tryRecord(i),
    };
    final unfinished = [
      for (final i in _children)
        if (records[i] case final d? when !d.setupDone) i,
    ];
    if (unfinished.isEmpty || unfinished.length == _children.length) return;
    final keep = [..._children]..removeWhere(unfinished.contains);
    if (unfinished.contains(_current)) {
      String day(int i) => records[i]?.playDay ?? '';
      _current = keep.reduce((a, b) => day(b).compareTo(day(a)) > 0 ? b : a);
    }
    _children = keep;
    for (final i in unfinished) {
      try {
        await removeValue(backupKeyOf(i));
        await removeValue(keyOf(i));
      } catch (_) {
        // 못 지웠으면 다음에 켤 때 다시 지운다
      }
    }
    try {
      await writeValue(
        profilesKey,
        jsonEncode({'current': _current, 'order': _children}),
      );
    } catch (_) {}
  }

  /// 다른 아이의 기록 (본 값 → 직전 백업 → 기본값)
  Future<SaveData> read(int child) => _inOrder(() => _record(child));

  Future<SaveData> _record(int child) async =>
      await _tryRecord(child) ?? SaveData.initial();

  /// 본 값 → 직전 백업 (둘 다 읽지 못하면 null)
  Future<SaveData?> _tryRecord(int child) async {
    for (final key in [keyOf(child), backupKeyOf(child)]) {
      try {
        final raw = await readValue(key);
        if (_parse(raw) != null) return SaveData.decode(raw as String);
      } catch (_) {
        // 이 값만 건너뛴다
      }
    }
    return null;
  }

  SaveData _withDevice(SaveJson? device, SaveData data) {
    if (device == null) return data;
    try {
      return DeviceSettings.apply(device, data);
    } catch (_) {
      return data;
    }
  }

  /// 지금 아이의 기록을 저장한다. 어느 아이의 무엇을 쓸지는 부른 순간에 정해진다
  /// (저장이 늦게 끝나는 사이 아이가 바뀌어도 섞이지 않는다).
  /// 실패(저장 공간 부족 등)하면 false. 놀이는 막지 않는다.
  Future<bool> save(SaveData data) {
    // 새 아이를 만드는 중이면 메모리에만 둔다 ("좋아요"를 누르면 [select] 뒤에 저장한다)
    if (_drafting) return Future.value(true);
    final child = _current;
    final text = data.encode();
    final device = _shared ? jsonEncode(DeviceSettings.of(data)) : null;
    return _inOrder(() async {
      try {
        if (device != null && device != _savedDevice) {
          await writeValue(deviceKey, device);
          _savedDevice = device;
        }
        final old = await readValue(keyOf(child));
        if (_parse(old) != null) {
          await writeValue(backupKeyOf(child), old as String);
        }
        await writeValue(keyOf(child), text);
        return true;
      } catch (_) {
        return false;
      }
    });
  }

  /// 지금 아이를 바꾼다 (없던 자리면 새 아이). 이 뒤의 [save]부터 그 자리에 쓴다.
  /// 새 아이 만들기 중이었으면 끝낸다.
  Future<void> select(int child) {
    _drafting = false;
    if (!_children.contains(child)) _children = [..._children, child];
    _current = child;
    _shared = true;
    return _writeBook();
  }

  /// 아이 한 명의 기록을 지운다. 지금 아이는 지울 수 없다.
  Future<void> delete(int child) {
    assert(child != _current);
    _children = [..._children]..remove(child);
    final book = _writeBook();
    return _inOrder(() async {
      try {
        // 백업부터 지운다: 도중에 꺼져도 백업에서 옛 기록이 되살아나지 않게
        await removeValue(backupKeyOf(child));
        await removeValue(keyOf(child));
      } catch (_) {
        // 못 지웠으면 다음에 켤 때 그 아이가 다시 보이고, 다시 지울 수 있다
      }
    }).then((_) => book);
  }

  Future<void> _writeBook() {
    final text = jsonEncode({'current': _current, 'order': _children});
    return _inOrder(() async {
      try {
        await writeValue(profilesKey, text);
      } catch (_) {
        // 없어도 저장 자리로 아이를 찾는다
      }
    });
  }

  /// 지금 아이의 직전 저장값을 지운다 (기록 모두 지우기)
  Future<void> forgetBackup() {
    final key = backupKeyOf(_current);
    return _inOrder(() async {
      try {
        await removeValue(key);
      } catch (_) {}
    });
  }

  static SaveJson? _parse(Object? raw) {
    if (raw is! String) return null;
    try {
      final json = jsonDecode(raw);
      return json is Map ? Map<String, Object?>.from(json) : null;
    } catch (_) {
      return null;
    }
  }
}

/// Android/iOS는 SharedPreferences(UserDefaults), Web은 브라우저 localStorage
class PrefsStorage extends StorageService {
  static const key = StorageService.firstKey;
  static const backupKey = '${StorageService.firstKey}_backup';

  SharedPreferences? _prefs;

  Future<SharedPreferences> get _p async =>
      _prefs ??= await SharedPreferences.getInstance();

  @override
  Future<Object?> readValue(String key) async => (await _p).get(key);

  @override
  Future<void> writeValue(String key, String value) async {
    if (!await (await _p).setString(key, value)) {
      throw StateError('not saved: $key');
    }
  }

  @override
  Future<void> removeValue(String key) async => (await _p).remove(key);
}

/// 테스트용 메모리 저장소
class MemoryStorage extends StorageService {
  MemoryStorage();

  /// 부모님 카메라 안내를 이미 지난 저장소 (눈 지킴이가 바로 켜지는 테스트용)
  MemoryStorage.noticeSeen() {
    raw = (SaveData.initial()..cameraNoticeSeen = true).encode();
  }

  final Map<String, Object?> values = {};

  /// 첫째 아이의 저장값
  String? get raw => values[StorageService.firstKey] as String?;
  set raw(String? text) => values[StorageService.firstKey] = text;

  @override
  Object? readValue(String key) => values[key];

  @override
  void writeValue(String key, String value) => values[key] = value;

  @override
  void removeValue(String key) => values.remove(key);
}
