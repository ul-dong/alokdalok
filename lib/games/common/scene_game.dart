import 'dart:async' as async;
import 'dart:math';
import 'dart:ui' show Picture, PictureRecorder;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flame/particles.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/paper.dart';
import '../../core/slow_clock.dart';
import '../../l10n/phrases.dart';

/// 계절 테마. 배경 색과 떨어지는 것(꽃잎·낙엽·눈)이 바뀐다.
enum Season { spring, summer, autumn, winter }

Season seasonOf(DateTime d) => switch (d.month) {
  3 || 4 || 5 => Season.spring,
  6 || 7 || 8 => Season.summer,
  9 || 10 || 11 => Season.autumn,
  _ => Season.winter,
};

/// 단계마다 계절이 바뀐다: 1단계 봄 → 2단계 여름 → 3단계 가을 → 4단계 겨울 → 5단계 다시 봄 …
Season seasonForStage(int stageId) => Season.values[(stageId - 1) % 4];

/// 계절 음악 파일 이름 (assets/audio/music/)
extension SeasonMusic on Season {
  String get track => name;

  /// 계절 이름 (지금 언어)
  String get label => Phrases.current.season(this);
}

/// 계절 색종이: 하늘, 뒤쪽 큰 모양(숲·파도) 두 겹, 가운데 언덕, 앞 언덕
class SeasonLook {
  const SeasonLook({
    required this.sky,
    required this.sun,
    required this.back,
    required this.backDeep,
    required this.hill,
    required this.ground,
    this.falling,
  });

  final Color sky, sun, back, backDeep, hill, ground;

  /// 떨어지는 것 색 (null이면 없음)
  final Color? falling;

  /// 시안3: 모든 계절에 같은 맑은 파란 하늘 (위 진하게 → 아래 연하게)
  static const skyColors = [Color(0xFF5DB8F5), Color(0xFF8FD0FA), Color(0xFFCFEFFF)];

  static SeasonLook of(Season s) => switch (s) {
    // 분홍 벚꽃 숲
    Season.spring => const SeasonLook(
      sky: Color(0xFF8FD0FA),
      sun: Color(0xFFFFE25C),
      back: Color(0xFFFFC2D6),
      backDeep: Color(0xFFFFA3C2),
      hill: Color(0xFFBDEBA3),
      ground: Color(0xFF8FDE78),
      falling: Color(0xFFFFB3CB),
    ),
    // 바다 물결과 모래 언덕
    Season.summer => const SeasonLook(
      sky: Color(0xFF8FD0FA),
      sun: Color(0xFFFFE25C),
      back: Color(0xFF4FB3F2),
      backDeep: Color(0xFF3D9BEA),
      hill: Color(0xFFFFE49A),
      ground: Color(0xFF8FDE78),
    ),
    // 단풍 숲
    Season.autumn => const SeasonLook(
      sky: Color(0xFF8FD0FA),
      sun: Color(0xFFFFE25C),
      back: Color(0xFFFFB45E),
      backDeep: Color(0xFFFF9447),
      hill: Color(0xFFFFE07A),
      ground: Color(0xFFB5DC6A),
      falling: Color(0xFFFF9447),
    ),
    // 소나무 숲과 눈 언덕
    Season.winter => const SeasonLook(
      sky: Color(0xFF8FD0FA),
      sun: Color(0xFFFFE25C),
      back: Color(0xFF6CCB9E),
      backDeep: Color(0xFF4DB386),
      hill: Color(0xFFF7FBFF),
      ground: Color(0xFFE2F0FF),
      falling: Color(0xFFFFFFFF),
    ),
  };
}

/// 모든 화면 뒤에 깔리는 Flame 배경 장면: 색종이 하늘·해·구름, 계절 숲(여름은 바다), 언덕 두 겹.
/// 판 뒤로 삐져나오는 작은 물건은 두지 않고, 화면 너비를 덮는 큰 면으로만 계절을 알린다.
/// 움직임은 느리고 부드럽게만 (깜빡임·빠른 변화 없음).
class SceneGame extends FlameGame {
  SceneGame({
    this.season = Season.spring,
    this.groundLevel = .74,
    this.reduceMotion = false,
  });

  /// 기기 설정에서 '동작 줄이기'를 켰으면 떠다니는 장식(꽃잎, 눈)을 넣지 않는다
  final bool reduceMotion;

  final Season season;

  /// 잔디가 시작되는 높이 (화면 높이 비율). 캐릭터가 서 있는 땅.
  final double groundLevel;

  SeasonLook get look => SeasonLook.of(season);
  final _rng = Random(7);

  // ---------- 발열 줄이기 ----------
  // 배경(구름·꽃잎)은 천천히 움직이므로 초당 20번만 그린다.
  // 정답 반짝이가 터질 때만 잠깐 초당 60번으로 부드럽게.
  // (모든 장식이 같은 시계(SlowClock)에 맞춰 한꺼번에 그려진다)
  final _clock = Stopwatch();
  int _lastUs = 0;
  bool _foreground = true;
  bool _onSlow = false;
  async.Timer? _fast;

  bool _attached = false;
  bool _frozen = false;

  /// 멈춤·결과 화면이나 덮개가 장면을 가리는 동안은 움직임을 멈추고 다시 그리지 않는다
  bool get frozen => _frozen;
  set frozen(bool on) {
    if (_frozen == on) return;
    _frozen = on;
    // Flame 기본 루프는 늘 멈춰(paused) 두고 공용 시계로만 한 장씩 그린다.
    // 멈추면(덮개·멈춤 화면) 그 시계에서도 빠져서 한 장도 그리지 않는다.
    if (on) paused = true;
    _listenSlow(_attached && !on);
  }

  void _listenSlow(bool on) {
    if (on == _onSlow) return;
    _onSlow = on;
    if (on) {
      _lastUs = _clock.elapsedMicroseconds; // 멈춘 동안의 시간은 건너뛴다
      SlowClock.instance.addListener(_tick);
    } else {
      SlowClock.instance.removeListener(_tick);
      _fast?.cancel();
      _fast = null;
    }
  }

  @override
  void onAttach() {
    super.onAttach();
    paused = true; // 기본 60fps 루프 대신 공용 느린 시계에 맞춰 한 장씩 그린다
    _clock
      ..reset()
      ..start();
    _lastUs = 0;
    _attached = true;
    _listenSlow(!_frozen);
  }

  @override
  void onDetach() {
    _attached = false;
    _listenSlow(false);
    _fast?.cancel();
    _fast = null;
    super.onDetach();
  }

  @override
  void lifecycleStateChange(AppLifecycleState state) {
    super.lifecycleStateChange(state);
    _foreground = state == AppLifecycleState.resumed;
  }

  void _tick() {
    final now = _clock.elapsedMicroseconds;
    final dt = (now - _lastUs) / 1e6;
    _lastUs = now;
    if (!_foreground || dt <= 0) return;
    stepEngine(stepTime: min(dt, .1));
  }

  /// 반짝이가 터지는 동안만 60fps로
  void _boostFrames() {
    _fast?.cancel();
    var left = 100; // 약 1.6초
    _fast = async.Timer.periodic(const Duration(milliseconds: 16), (t) {
      if (--left <= 0 || !_onSlow) {
        t.cancel();
        return;
      }
      _tick();
    });
  }

  @override
  Color backgroundColor() => look.sky;

  @override
  Future<void> onLoad() async {
    add(_Landscape(this));
    for (var i = 0; i < 3; i++) {
      add(_Cloud(this, i));
    }
    if (reduceMotion) return;
    if (look.falling != null) {
      for (var i = 0; i < 9; i++) {
        add(_Falling(this, _rng.nextDouble()));
      }
    }
  }

  /// 한 번에 맞혀서 큰 금별을 더 터뜨린 횟수 (테스트 확인용)
  int sparkleBursts = 0;

  /// 정답일 때 부드러운 반짝이 별을 터뜨린다. [at]은 화면 좌표 (없으면 가운데).
  /// [sparkle]이면(한 번에 맞힘) 둘레로 천천히 퍼지는 큰 금별 고리를 더한다.
  void celebrate([Offset? at]) => celebrateWith(at: at);

  /// [celebrate]에 한 번에 맞힘 반짝이([sparkle])를 고를 수 있는 판
  void celebrateWith({Offset? at, bool sparkle = false}) {
    if (!isLoaded) return;
    if (sparkle) _goldRing(at != null ? Vector2(at.dx, at.dy) : size / 2);
    _boostFrames();
    final origin = at != null ? Vector2(at.dx, at.dy) : size / 2;
    const colors = [
      Color(0xFFFFD45C),
      Color(0xFFF59AB5),
      Color(0xFF8ED6B5),
      Color(0xFF9FD3F2),
      Color(0xFFFFFFFF),
    ];
    add(
      ParticleSystemComponent(
        position: origin,
        particle: Particle.generate(
          count: 22,
          lifespan: 1.2,
          generator: (i) {
            final a = _rng.nextDouble() * 2 * pi;
            final speed = 120 + _rng.nextDouble() * 160;
            final color = colors[i % colors.length];
            final r = 6 + _rng.nextDouble() * 7;
            return AcceleratedParticle(
              speed: Vector2(cos(a), sin(a) - .4) * speed,
              acceleration: Vector2(0, 260),
              child: ComputedParticle(
                renderer: (canvas, p) {
                  final alpha = (1 - p.progress).clamp(0.0, 1.0);
                  _drawStar(
                    canvas,
                    r * (1 - p.progress * .4),
                    color.withValues(alpha: alpha),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }

  /// 한 번에 맞혔을 때: 큰 금별 8개가 둥글게 퍼지며 천천히 사라진다
  void _goldRing(Vector2 origin) {
    sparkleBursts++;
    add(
      ParticleSystemComponent(
        position: origin,
        particle: Particle.generate(
          count: 8,
          lifespan: 1.4,
          generator: (i) {
            final a = -pi / 2 + i * pi / 4;
            return MovingParticle(
              from: Vector2.zero(),
              to: Vector2(cos(a), sin(a)) * 120,
              curve: Curves.easeOutCubic,
              child: ComputedParticle(
                renderer: (canvas, p) {
                  final alpha = (1 - p.progress * p.progress).clamp(0.0, 1.0);
                  final r = 15 * (.6 + .4 * sin(p.progress * pi));
                  _drawStar(
                    canvas,
                    r + 3,
                    const Color(0xFFE3AC28).withValues(alpha: alpha),
                  );
                  _drawStar(
                    canvas,
                    r,
                    const Color(0xFFFFE27A).withValues(alpha: alpha),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }

  static void _drawStar(Canvas c, double r, Color color) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final a = -pi / 2 + i * pi / 5;
      final rr = i.isEven ? r : r * .48;
      i == 0
          ? p.moveTo(cos(a) * rr, sin(a) * rr)
          : p.lineTo(cos(a) * rr, sin(a) * rr);
    }
    c.drawPath(p..close(), Paint()..color = color);
  }
}

/// 움직이지 않는 풍경. 화면 크기마다 한 번만 그림(Picture)으로 떠 두고 다시 쓴다.
class _Landscape extends Component {
  _Landscape(this.game);
  final SceneGame game;

  Picture? _cache;
  Size? _cacheSize;

  @override
  void onRemove() {
    _cache?.dispose();
    _cache = null;
    super.onRemove();
  }

  @override
  void render(Canvas canvas) {
    final size = Size(game.size.x, game.size.y);
    if (size.isEmpty) return;
    if (_cacheSize != size) {
      _cache?.dispose();
      _cache = null;
      _cacheSize = size;
    }
    final pic = _cache ??= () {
      final r = PictureRecorder();
      _draw(Canvas(r), size);
      return r.endRecording();
    }();
    canvas.drawPicture(pic);
  }

  void _draw(Canvas c, Size s) {
    final look = game.look;
    final w = s.width, h = s.height;
    final ground = h * game.groundLevel;
    // 맑은 파란 하늘 (시안3)
    c.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: SeasonLook.skyColors,
          stops: const [0, .45, 1],
        ).createShader(Offset.zero & Size(w, ground)),
    );
    // 해: 왼쪽 위 모서리에 걸린 동그라미 + 옅은 햇무리
    final sun = Offset(w * .05, h * .04);
    c.drawCircle(
      sun,
      h * .4,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFFBE0).withValues(alpha: .9),
            const Color(0xFFFFF6C4).withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: sun, radius: h * .4)),
    );
    c.drawCircle(sun, h * .2, paper(const Color(0xFFF5B800)));
    c.drawCircle(sun, h * .2 - 2.5, paper(look.sun));

    final top = ground - h * .2;
    switch (game.season) {
      case Season.spring || Season.autumn:
        _crowns(c, s, top - h * .04, h * .13, look.backDeep, .35);
        _crowns(c, s, top + h * .05, h * .115, look.back, 0);
      case Season.summer:
        _waves(c, s, top - h * .02, h * .045, look.back, 0);
        _waves(c, s, top + h * .05, h * .045, look.backDeep, .5);
      case Season.winter:
        _pines(c, s, top + h * .1, h * .3, look.backDeep, .5);
        _pines(c, s, top + h * .14, h * .24, look.back, 0);
    }
    paperHill(
      c,
      s,
      top: ground - h * .05,
      amp: h * .035,
      phase: 2.6,
      color: look.hill,
    );
    paperHill(
      c,
      s,
      top: ground + h * .03,
      amp: h * .04,
      phase: .5,
      color: look.ground,
    );
  }

  /// 둥근 나무가 이어진 숲 (크고 작은 동그라미)
  void _crowns(Canvas c, Size s, double y, double r, Color color, double off) {
    final p = paper(color);
    final step = r * 1.45;
    var i = 0;
    for (var x = -off * step; x < s.width + r; x += step, i++) {
      final k = const [1.0, .78, 1.12, .86][i % 4];
      c.drawCircle(Offset(x, y + r * (1 - k)), r * k, p);
    }
    c.drawRect(Rect.fromLTRB(0, y, s.width, s.height), p);
  }

  /// 둥근 물결 한 겹
  void _waves(Canvas c, Size s, double y, double r, Color color, double off) {
    final p = paper(color);
    final step = r * 1.9;
    for (var x = -off * step; x < s.width + r; x += step) {
      c.drawCircle(Offset(x, y), r, p);
    }
    c.drawRect(Rect.fromLTRB(0, y, s.width, s.height), p);
  }

  /// 뾰족한 소나무가 이어진 숲
  void _pines(Canvas c, Size s, double y, double t, Color color, double off) {
    final p = paper(color);
    final step = t * .52;
    var i = 0;
    for (var x = -off * step; x < s.width + step; x += step, i++) {
      final k = const [1.0, .74, .9][i % 3];
      c.drawPath(
        Path()
          ..moveTo(x - step * .62, y)
          ..lineTo(x, y - t * k)
          ..lineTo(x + step * .62, y)
          ..close(),
        p,
      );
    }
    c.drawRect(Rect.fromLTRB(0, y - 1, s.width, s.height), p);
  }
}

class _Cloud extends Component {
  _Cloud(this.game, this.index);
  final SceneGame game;
  final int index;
  double x = -1;

  @override
  void update(double dt) {
    final w = game.size.x;
    if (w <= 0) return;
    if (x < 0) x = w * (.15 + index * .35);
    x += dt * (8 + index * 3);
    if (x > w + 120) x = -120;
  }

  @override
  void render(Canvas canvas) {
    final w = game.size.x, h = game.size.y;
    if (w <= 0) return;
    final u = min(w, h * .62) / 400;
    final y = h * (.09 + (index % 2) * .04);
    // 흰 판·이름표와 겹쳐도 구분되게 하늘색이 조금 섞인 흰색
    paperCloud(
      canvas,
      Offset(x, y),
      (index == 1 ? 34 : 26) * u,
      Colors.white,
    );
  }
}

/// 꽃잎·낙엽·눈. 천천히 흔들리며 떨어진다.
class _Falling extends Component {
  _Falling(this.game, this.seed);
  final SceneGame game;
  final double seed;
  double y = -1;
  double t = 0;

  @override
  void update(double dt) {
    final h = game.size.y;
    if (h <= 0) return;
    t += dt;
    if (y < 0) y = h * seed;
    y += dt * (18 + seed * 14);
    if (y > h) y = -10;
  }

  @override
  void render(Canvas canvas) {
    final w = game.size.x;
    if (w <= 0) return;
    final color = game.look.falling!;
    final x = w * ((seed * 7.3) % 1) + sin(t * .9 + seed * 6) * 18;
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(sin(t + seed * 5) * .8);
    if (game.season == Season.winter) {
      canvas.drawCircle(Offset.zero, 5, paper(color));
    } else {
      canvas.drawOval(const Rect.fromLTWH(-8, -4.5, 16, 9), paper(color));
    }
    canvas.restore();
  }
}

/// 배경 장면 위젯
class SceneBackground extends StatefulWidget {
  const SceneBackground({
    super.key,
    this.season,
    this.groundLevel = .74,
    this.onReady,
  });

  /// null이면 기기 날짜의 계절
  final Season? season;
  final double groundLevel;
  final ValueChanged<SceneGame>? onReady;

  @override
  State<SceneBackground> createState() => _SceneBackgroundState();
}

class _SceneBackgroundState extends State<SceneBackground> {
  late SceneGame game = _make();

  /// 위에서 TickerMode(enabled: false)로 가리면(멈춤·덮개) 장면을 멈춘다
  ValueListenable<TickerModeData>? _tickerOn;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final n = TickerMode.getValuesNotifier(context);
    if (!identical(n, _tickerOn)) {
      _tickerOn?.removeListener(_syncFrozen);
      _tickerOn = n..addListener(_syncFrozen);
    }
    _syncFrozen();
  }

  void _syncFrozen() => game.frozen = !(_tickerOn?.value.enabled ?? true);

  @override
  void dispose() {
    _tickerOn?.removeListener(_syncFrozen);
    super.dispose();
  }

  SceneGame _make() => SceneGame(
    season: widget.season ?? seasonOf(DateTime.now()),
    groundLevel: widget.groundLevel,
    reduceMotion: WidgetsBinding
        .instance
        .platformDispatcher
        .accessibilityFeatures
        .disableAnimations,
  );

  @override
  void initState() {
    super.initState();
    widget.onReady?.call(game);
  }

  @override
  void didUpdateWidget(SceneBackground old) {
    super.didUpdateWidget(old);
    if (old.season != widget.season || old.groundLevel != widget.groundLevel) {
      game = _make();
      _syncFrozen();
      widget.onReady?.call(game);
    }
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: IgnorePointer(child: GameWidget(game: game)),
  );
}
