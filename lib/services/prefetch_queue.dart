// 웹: 녹음 조각 파일을 받아 오는 줄 (순수 Dart, 웹 API 없음 → 가짜 받기로 시험한다).
//
// 예전에는 녹음 조각 수백 개를 한꺼번에 요청해서(앱 6개씩 + 서비스 워커 8개씩, 같은 파일을 두 번)
// GitHub Pages 가 503 으로 거절하는 파일이 생겼다. 이제는 모든 받기가 이 줄 하나를 지난다.
// - 동시에 받는 수는 [maxConcurrent] 개까지 (서비스 워커 설치 2개와 합쳐 6개 이하).
// - 지금 틀 소리(urgent)는 줄 맨 앞으로 끼어들고, 늘 한 칸은 비워 둔다.
// - 지금 놀이의 소리(game) 다음에, 나머지(background)는 [maxBackground] 개씩 천천히.
// - 실패(5xx·429·네트워크 오류·시간 초과)는 점점 길게 쉬었다가 [maxRetries] 번까지 다시 받는다.
//   4xx(없는 파일)는 다시 받지 않는다.
import 'dart:async';
import 'dart:collection';

/// 받기 우선순위 (앞일수록 먼저)
enum FetchPriority { urgent, game, background }

/// 받기 실패. [status]가 없으면 네트워크 오류·시간 초과.
class FetchFailure implements Exception {
  const FetchFailure([this.status]);
  final int? status;

  /// 다시 받아 볼 만한 실패인지 (서버가 바쁘거나 네트워크가 끊긴 경우)
  bool get retryable => status == null || status! >= 500 || status == 429;

  @override
  String toString() => 'FetchFailure(${status ?? 'network'})';
}

class _Job<T> {
  _Job(this.url, this.priority);
  final String url;
  FetchPriority priority;
  int attempts = 0;
  bool running = false;
  bool waiting = false; // 다시 받기 전에 쉬는 중
  final List<Completer<T?>> waiters = [];
}

class PrefetchQueue<T> {
  PrefetchQueue(
    this._fetch, {
    this.maxConcurrent = 4,
    this.maxBackground = 2,
    this.maxRetries = 3,
    this.backoff = const Duration(milliseconds: 600),
    this.backgroundGap = const Duration(milliseconds: 120),
    this.onDone,
    Future<void> Function(Duration)? sleep,
  }) : _sleep = sleep ?? ((d) => Future<void>.delayed(d));

  final Future<T> Function(String url) _fetch;

  /// 동시에 받는 최대 수. urgent 가 아니면 이보다 하나 적게 쓴다 (지금 틀 소리 자리).
  final int maxConcurrent;

  /// background 가 동시에 쓰는 최대 수
  final int maxBackground;

  /// 처음 받기가 실패한 뒤 다시 받는 최대 횟수
  final int maxRetries;

  /// 첫 번째 다시 받기 전에 쉬는 시간. 그 뒤로 두 배씩 (0.6초, 1.2초, 2.4초)
  final Duration backoff;

  /// background 하나를 받고 다음 것을 시작하기 전에 쉬는 시간 (놀이를 방해하지 않게 천천히)
  final Duration backgroundGap;

  /// 받기가 끝날 때마다 (기다리는 사람이 없어도) 결과를 알려 준다
  final void Function(String url, T value)? onDone;

  final Future<void> Function(Duration) _sleep;

  final Map<String, _Job<T>> _jobs = {};
  final Map<FetchPriority, Queue<_Job<T>>> _queues = {
    for (final p in FetchPriority.values) p: Queue<_Job<T>>(),
  };
  final Set<String> _done = {};
  final Set<String> _failed = {};
  int _running = 0;
  int _runningBackground = 0;
  int _peak = 0;

  /// 지금 받는 중인 수
  int get running => _running;

  /// 지금까지 동시에 받은 가장 큰 수 (진단·시험)
  int get peak => _peak;

  /// 받기를 마친 파일 수
  int get doneCount => _done.length;

  /// 끝내 받지 못한 파일 수 (다시 요청하면 또 받아 본다)
  int get failedCount => _failed.length;

  /// 줄에 남아 있는(받는 중 포함) 수
  int get pendingCount => _jobs.length;

  bool isDone(String url) => _done.contains(url);

  /// [url]을 받아 결과를 돌려준다 (끝내 실패하면 null). 이미 줄에 있으면 [priority]로 앞당긴다.
  /// 이미 받은 적이 있어도 다시 받는다 (결과를 따로 쥐고 있지 않으므로, 쥐는 것은 부르는 쪽 몫).
  Future<T?> get(String url, {FetchPriority priority = FetchPriority.urgent}) {
    final c = Completer<T?>();
    final job = _jobs[url];
    if (job != null) {
      job.waiters.add(c);
      _raise(job, priority);
    } else {
      _failed.remove(url);
      _add(url, priority).waiters.add(c);
    }
    _pump();
    return c.future;
  }

  /// 미리 받아 둘 파일들. 이미 받았거나 줄에 있으면(더 낮은 순위면 앞당긴다) 건너뛴다.
  /// 끝내 실패했던 파일은 다시 넣지 않는다 ([get]으로 요청할 때 다시 받는다).
  void prefetch(Iterable<String> urls, FetchPriority priority) {
    for (final url in urls) {
      final job = _jobs[url];
      if (job != null) {
        _raise(job, priority);
      } else if (!_done.contains(url) && !_failed.contains(url)) {
        _add(url, priority);
      }
    }
    _pump();
  }

  /// 아직 시작하지 않은 [priority] 받기를 모두 뺀다 (언어가 바뀌었을 때 등). 기다리는 사람이 있는 것은 둔다.
  void drop(FetchPriority priority) {
    final q = _queues[priority]!;
    q.removeWhere((j) {
      if (j.waiters.isNotEmpty) return false;
      _jobs.remove(j.url);
      return true;
    });
  }

  _Job<T> _add(String url, FetchPriority priority) {
    final job = _jobs[url] = _Job<T>(url, priority);
    _queues[priority]!.add(job);
    return job;
  }

  void _raise(_Job<T> job, FetchPriority priority) {
    if (priority.index >= job.priority.index) return;
    final queued = !job.running && !job.waiting;
    if (queued) _queues[job.priority]!.remove(job);
    job.priority = priority;
    if (queued) _queues[priority]!.addFirst(job);
  }

  bool _canStart(FetchPriority p) {
    if (_running >= maxConcurrent) return false;
    if (p == FetchPriority.urgent) return true;
    if (_running >= maxConcurrent - 1) return false; // 지금 틀 소리 자리
    if (p == FetchPriority.background && _runningBackground >= maxBackground) {
      return false;
    }
    return true;
  }

  void _pump() {
    for (final p in FetchPriority.values) {
      final q = _queues[p]!;
      while (q.isNotEmpty && _canStart(p)) {
        _start(q.removeFirst());
      }
      // 높은 순위가 남아 있으면 낮은 순위는 시작하지 않는다
      if (q.isNotEmpty) return;
    }
  }

  void _start(_Job<T> job) {
    job.running = true;
    job.attempts++;
    final background = job.priority == FetchPriority.background;
    _running++;
    if (background) _runningBackground++;
    if (_running > _peak) _peak = _running;
    _fetch(job.url).then(
      (value) => _finish(job, background, value: value, ok: true),
      onError: (Object e) => _finish(job, background, error: e),
    );
  }

  Future<void> _finish(
    _Job<T> job,
    bool background, {
    T? value,
    bool ok = false,
    Object? error,
  }) async {
    job.running = false;
    _running--;
    if (background) _runningBackground--;
    if (ok) {
      _jobs.remove(job.url);
      _done.add(job.url);
      onDone?.call(job.url, value as T);
      for (final w in job.waiters) {
        w.complete(value);
      }
      if (background && backgroundGap > Duration.zero) {
        _runningBackground++; // 쉬는 동안 자리를 잡아 둔다 (천천히)
        await _sleep(backgroundGap);
        _runningBackground--;
      }
      _pump();
      return;
    }
    final retryable = error is! FetchFailure || error.retryable;
    if (retryable && job.attempts <= maxRetries) {
      job.waiting = true;
      _pump(); // 쉬는 동안 다른 파일을 받는다
      await _sleep(backoff * (1 << (job.attempts - 1)));
      job.waiting = false;
      if (_jobs[job.url] != job) return;
      _queues[job.priority]!.addFirst(job);
      _pump();
      return;
    }
    _jobs.remove(job.url);
    _failed.add(job.url);
    for (final w in job.waiters) {
      w.complete(null);
    }
    _pump();
  }
}
