// 웹(특히 아이패드·아이폰 Safari)용 소리 엔진.
//
// Safari는 화면을 누른 직후가 아니면 <audio> 재생을 막아서, 녹음 조각을 하나씩 이어 틀면
// 두 번째 조각부터 막히거나 늦게 나왔다. Web Audio는 처음 한 번 터치로 "잠금 해제"하면
// 그 뒤로는 언제든 재생할 수 있고, 조각들을 정확한 시각에 예약해 끊김 없이 이어 붙일 수 있다.
import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'prefetch_queue.dart';
import 'web_offline.dart';

class WebAudioEngine {
  web.AudioContext? _ctx;
  web.GainNode? _voiceGain;
  web.GainNode? _musicGain;

  /// 받아 둔 소리 파일 (압축된 MP3 그대로). 서비스 워커가 이 화면을 맡으면 워커 캐시가 대신 쥐므로
  /// 여기에는 담지 않는다. 워커를 못 쓰는 브라우저에서만 쌓인다(한 언어 녹음 약 28MB).
  final Map<String, Uint8List> _bytes = {};

  /// 모든 소리 파일 받기는 이 줄 하나를 지난다 (동시에 4개까지, 지금 틀 소리가 먼저, 실패하면 다시)
  late final PrefetchQueue<Uint8List> _queue = PrefetchQueue<Uint8List>(
    _download,
    onDone: (url, bytes) {
      if (!WebOffline.controlled) _bytes[url] = bytes;
    },
  );

  /// 서비스 워커 캐시에 이미 있는 것으로 아는 녹음 (다시 미리 받지 않는다)
  final Set<String> _cached = {};

  /// 소리 하나를 틀 때 파일이 늦으면 이만큼까지만 기다리고 건너뛴다 (화면·놀이가 멈추지 않게)
  static const playWait = Duration(seconds: 5);

  /// 파일 하나를 받는 데 이보다 오래 걸리면 끊고 다시 받는다
  static const fetchTimeout = Duration(seconds: 20);

  /// 풀어 둔(디코딩한) 소리. 녹음 조각은 최근 [_maxDecodedVoice]개만 둔다:
  /// 1044개를 모두 풀어 두면 약 35분 분량의 PCM(약 400MB)이 메모리에 쌓여 렉·탭 새로고침이 난다.
  final Map<String, Future<web.AudioBuffer?>> _cache = {};
  static const _maxDecodedVoice = 48;
  final List<web.AudioBufferSourceNode> _voiceNodes = [];
  web.AudioBufferSourceNode? _musicNode;
  web.GainNode? _trackGain; // 곡마다 따로: 부드럽게 커지고 작아지기
  String? _musicUrl;
  double? _musicLoop;

  /// 곡 파일 -26 LUFS × 0.32 ≈ -36 LUFS (앱의 0.3과 거의 같다, 목소리는 -16 LUFS)
  final double _musicVolume = .32;
  bool _ducked = false;
  int _token = 0;
  Timer? _unduck;

  bool get supported => true;

  /// 첫 터치 때 오디오를 깨운다. 아이폰 무음 스위치와 상관없이 소리가 나게 한다(지원 기기만).
  void init() {
    try {
      final nav = web.window.navigator as JSObject;
      final session = nav.getProperty<JSAny?>('audioSession'.toJS);
      if (session != null) {
        (session as JSObject).setProperty('type'.toJS, 'playback'.toJS);
      }
    } catch (_) {}
    void unlock(web.Event _) => _unlock();
    for (final type in ['pointerdown', 'touchend', 'keydown', 'click']) {
      web.document.addEventListener(type, unlock.toJS, true.toJS);
    }
  }

  Future<void>? _resuming;

  /// 오디오 상자만 만든다 (소리 파일을 미리 풀어 두는 데 필요, 터치 없이도 가능)
  web.AudioContext _context() {
    var ctx = _ctx;
    if (ctx == null) {
      ctx = web.AudioContext();
      _ctx = ctx;
      _voiceGain = ctx.createGain()..connect(ctx.destination);
      _musicGain = ctx.createGain()..connect(ctx.destination);
      _musicGain!.gain.value = _musicVolume;
    }
    return ctx;
  }

  /// 터치할 때: 오디오를 깨운다. 깨어나면 기다리던 음악을 튼다.
  void _unlock() {
    final ctx = _context();
    if (ctx.state == 'running') return;
    // iOS: 터치 안에서 아주 짧은 무음을 한 번 틀어야 완전히 열린다
    try {
      final silent = ctx.createBuffer(1, 1, 22050);
      final src = ctx.createBufferSource()..buffer = silent;
      src.connect(ctx.destination);
      src.start();
    } catch (_) {}
    _resuming ??= ctx.resume().toDart.then((_) {
      _resuming = null;
      final want = _musicUrl;
      if (want != null && _musicNode == null) {
        _musicUrl = null;
        playMusic(want, loopSeconds: _musicLoop);
      }
    }, onError: (_) => _resuming = null);
  }

  /// 지금 바로 소리를 낼 수 있으면 true. 막 깨우는 중이면 잠깐 기다린다.
  Future<bool> _ready() async {
    final ctx = _context();
    if (ctx.state == 'running') return true;
    final r = _resuming;
    if (r != null) {
      try {
        await r.timeout(const Duration(milliseconds: 600));
      } catch (_) {}
    }
    return ctx.state == 'running';
  }

  bool get unlocked => _ctx != null && _ctx!.state == 'running';

  /// 풀어 둔 소리 개수 (진단 칸)
  int get decodedCount => _cache.length;

  /// 받은 소리 파일 개수 (진단 칸)
  int get fileCount => _queue.doneCount;

  /// 받기 줄 (진단·시험)
  PrefetchQueue<Uint8List> get queue => _queue;

  Future<web.AudioBuffer?> _load(String url) {
    final hit = _cache.remove(url);
    if (hit != null) return _cache[url] = hit; // 최근에 쓴 것으로 옮긴다
    final made = _cache[url] = _decode(url);
    // 녹음 조각은 오래 안 쓴 것부터 놓는다 (음악은 몇 곡뿐이라 그대로 둔다)
    var voices = _cache.keys.where((k) => !k.contains('/music/')).length;
    for (final k in _cache.keys.toList()) {
      if (voices <= _maxDecodedVoice) break;
      if (k.contains('/music/') || k == url) continue;
      _cache.remove(k);
      voices--;
    }
    return made;
  }

  Future<web.AudioBuffer?> _decode(String url) async {
    final bytes = await _file(url);
    if (bytes == null) {
      _cache.remove(url);
      return null;
    }
    try {
      // decodeAudioData는 넘긴 버퍼를 비우므로 복사본을 넘긴다
      return await _context()
          .decodeAudioData(Uint8List.fromList(bytes).buffer.toJS)
          .toDart;
    } catch (_) {
      _cache.remove(url);
      return null;
    }
  }

  /// 지금 틀 소리: 받아 둔 것이 있으면 그것, 없으면 줄 맨 앞으로 끼어들어 받는다
  Future<Uint8List?> _file(String url) {
    final b = _bytes[url];
    if (b != null) return Future.value(b);
    return _queue.get(url, priority: FetchPriority.urgent);
  }

  /// 한 번 받아 보려 한 파일 (다시 받을 때는 브라우저에 남은 실패 응답을 믿지 않는다)
  final Set<String> _tried = {};

  /// 네트워크(또는 서비스 워커 캐시)에서 파일 하나. 실패하면 [FetchFailure]를 던져 줄이 다시 받게 한다.
  Future<Uint8List> _download(String url) async {
    final retry = !_tried.add(url);
    final abort = web.AbortController();
    final timer = Timer(fetchTimeout, () => abort.abort());
    try {
      final web.Response res;
      try {
        res = await web.window
            .fetch(
              url.toJS,
              web.RequestInit(
                signal: abort.signal,
                cache: retry ? 'no-cache' : 'default',
              ),
            )
            .toDart;
      } catch (_) {
        throw const FetchFailure(); // 네트워크 오류·시간 초과
      }
      if (!res.ok) throw FetchFailure(res.status);
      _tried.remove(url);
      try {
        final ab = await res.arrayBuffer().toDart;
        return ab.toDart.asUint8List();
      } catch (_) {
        throw const FetchFailure();
      }
    } finally {
      timer.cancel();
    }
  }

  int _preloadToken = 0;

  /// 지금 언어의 녹음 조각을 뒤에서 천천히 받아 둔다 (풀어 두지는 않는다).
  /// 서비스 워커가 이 화면을 맡을 때까지 기다렸다가(첫 방문이면 설치가 끝난 뒤), 워커 캐시에 없는 것만 받는다.
  /// 다른 언어의 녹음은 받지 않는다 (필요할 때 [playClips]가 받는다).
  Future<void> preload(List<String> urls, {String locale = 'ko'}) async {
    final token = ++_preloadToken;
    _queue.drop(FetchPriority.background);
    await WebOffline.settled();
    if (token != _preloadToken) return; // 그 사이 언어가 바뀌었다
    var want = urls;
    final st = await WebOffline.status(locale);
    if (token != _preloadToken) return;
    final missing = st.missing;
    if (st.controlled && missing != null) {
      final need = missing.toSet();
      _cached.addAll(urls.where((u) => !need.contains(u)));
      want = urls.where(need.contains).toList();
    }
    _queue.prefetch(
      want.where((u) => !_bytes.containsKey(u)),
      FetchPriority.background,
    );
  }

  /// 지금 들어간 놀이의 녹음을 먼저 받는다 (뒤에서 받던 것보다 앞에)
  void prefetchGame(List<String> urls) {
    _queue.prefetch(
      urls.where((u) => !_bytes.containsKey(u) && !_cached.contains(u)),
      FetchPriority.game,
    );
  }

  /// 조각들을 [pauses] 간격으로 이어 재생한다. 하나라도 못 불러오면 false.
  Future<bool> playClips(List<String> urls, List<double> pauses) async {
    final token = ++_token;
    stopVoice(keepToken: true);
    final ctx = _context();
    // 아직 한 번도 터치하지 않아 소리가 잠겨 있으면 미뤄 두지 않고 건너뛴다
    // (미뤄 두면 한참 뒤 엉뚱한 때에 나온다)
    if (!await _ready()) return true;
    // 파일이 아직 없으면 바로 받되, 오래 걸리면 이번 말은 건너뛴다 (받은 것은 다음에 쓴다)
    final List<web.AudioBuffer?> buffers;
    try {
      buffers = await Future.wait(urls.map(_load)).timeout(playWait);
    } on TimeoutException {
      return true;
    }
    if (token != _token) return true; // 그 사이 다른 말이 시작됨
    if (buffers.any((b) => b == null)) return false;
    if (ctx.state != 'running') return true;
    var t = ctx.currentTime + .03;
    for (var i = 0; i < buffers.length; i++) {
      t += pauses[i];
      final src = ctx.createBufferSource()..buffer = buffers[i];
      src.connect(_voiceGain!);
      src.start(t);
      _voiceNodes.add(src);
      t += buffers[i]!.duration;
    }
    duck(true);
    _unduck?.cancel();
    final left = Duration(
      milliseconds: ((t - ctx.currentTime) * 1000).round() + 150,
    );
    _unduck = Timer(left, () => duck(false));
    // 말이 다 끝날 때까지 기다린다 (그래야 다음 화면이 말을 끊지 않는다)
    await Future<void>.delayed(left);
    return true;
  }

  void stopVoice({bool keepToken = false}) {
    if (!keepToken) {
      _token++;
      // 말을 멈추면 줄여 둔 음악도 바로 돌려놓는다
      _unduck?.cancel();
      if (_ducked) duck(false);
    }
    for (final n in _voiceNodes) {
      try {
        n.stop();
      } catch (_) {}
    }
    _voiceNodes.clear();
  }

  // ---------------- 배경 음악 ----------------

  /// [loopSeconds]: 곡 한 바퀴의 정확한 길이. MP3는 앞뒤에 아주 짧은 빈 소리가 붙을 수 있는데,
  /// 브라우저가 이것을 지우지 않으면 반복할 때마다 '툭' 끊긴다. 그럴 때만 반복 구간을 잘라 맞춘다.
  Future<void> playMusic(String url, {double? loopSeconds}) async {
    if (_musicUrl == url && _musicNode != null) return;
    stopMusic();
    _musicUrl = url;
    _musicLoop = loopSeconds;
    final ctx = _context();
    final buf = await _load(url);
    if (buf == null || _musicUrl != url) return;
    if (ctx.state != 'running') return; // 터치해서 깨어나면 그때 튼다 (_unlock)
    final src = ctx.createBufferSource()
      ..buffer = buf
      ..loop = true;
    if (loopSeconds != null) _fitLoop(src, buf, loopSeconds);
    final gain = ctx.createGain()..connect(_musicGain!);
    src.connect(gain);
    // 부드럽게 커지기 (목소리 때문에 줄이는 것은 _musicGain이 따로 맡는다)
    final now = ctx.currentTime;
    gain.gain.setValueAtTime(0, now);
    gain.gain.linearRampToValueAtTime(1, now + 1.5);
    src.start();
    _musicNode = src;
    _trackGain = gain;
  }

  /// 디코딩된 곡이 원래 길이보다 길면(브라우저가 MP3 앞뒤의 빈 소리를 지우지 않은 경우),
  /// 앞의 빈 소리(LAME 표준: 인코더 576 + 디코더 529 = 1105샘플)를 건너뛰고 정확한 길이만 반복한다.
  static void _fitLoop(
    web.AudioBufferSourceNode src,
    web.AudioBuffer buf,
    double loopSeconds,
  ) {
    final extra = buf.duration - loopSeconds;
    if (extra < .002 || extra > .2) return;
    const mp3Delay = 1105 / 44100;
    final lead = extra >= mp3Delay ? mp3Delay : 0.0;
    src
      ..loopStart = lead
      ..loopEnd = lead + loopSeconds;
  }

  /// 음악을 부드럽게 줄이며 끈다 (곡을 바꿀 때도 앞 곡이 스르르 사라진다)
  void stopMusic() {
    _musicUrl = null;
    final node = _musicNode;
    final gain = _trackGain;
    _musicNode = null;
    _trackGain = null;
    if (node == null) return;
    final ctx = _ctx;
    if (ctx == null || gain == null || ctx.state != 'running') {
      try {
        node.stop();
      } catch (_) {}
      return;
    }
    final now = ctx.currentTime;
    final g = gain.gain;
    g.cancelScheduledValues(now);
    g.setValueAtTime(g.value, now);
    g.linearRampToValueAtTime(0, now + .6);
    try {
      node.stop(now + .65);
    } catch (_) {}
  }

  double get _target => _ducked ? _musicVolume * .35 : _musicVolume;

  /// 말할 때는 음악을 작게 (녹음 조각은 자동, 기기 음성은 AudioService가 부른다)
  void duck(bool on) {
    _ducked = on;
    final ctx = _ctx;
    if (ctx == null || _musicGain == null) return;
    final g = _musicGain!.gain;
    final now = ctx.currentTime;
    g.cancelScheduledValues(now);
    g.setValueAtTime(g.value, now);
    g.linearRampToValueAtTime(_target, now + (on ? .25 : .6));
  }
}
