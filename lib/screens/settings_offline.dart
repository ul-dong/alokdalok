part of 'settings_screen.dart';

/// 부모님 화면: 웹에서 오프라인으로 쓸 준비가 얼마나 됐는지 (글자만, 소리 없음).
/// "오프라인 사용 준비: 완료 / 받는 중 n% / 사용 불가". 앱(안드로이드·iOS)에서는 보이지 않는다.
/// 열려 있는 동안 2초마다 새로 묻는다.
class OfflineStatusNote extends StatefulWidget {
  const OfflineStatusNote({super.key, this.read, this.web = kIsWeb});

  /// 상태 읽기 (없으면 [WebOffline.status], 시험에서는 가짜)
  final Future<OfflineStatus> Function(String locale)? read;

  /// 웹에서만 보인다
  final bool web;

  @override
  State<OfflineStatusNote> createState() => _OfflineStatusNoteState();
}

class _OfflineStatusNoteState extends State<OfflineStatusNote> {
  OfflineStatus? _status;
  Timer? _timer;
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    if (!widget.web) return;
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _ask());
    WidgetsBinding.instance.addPostFrameCallback((_) => _ask());
  }

  Future<void> _ask() async {
    if (_asking || !mounted) return;
    _asking = true;
    try {
      final locale = AppScope.read(context).audio.locale;
      final s = await (widget.read ?? WebOffline.status)(locale);
      if (mounted) setState(() => _status = s);
    } finally {
      _asking = false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = _status;
    if (!widget.web || s == null) return const SizedBox.shrink();
    final l = context.l10n;
    return _Bullets([
      switch (s.state) {
        OfflineState.ready => l.settings_offlineReady,
        OfflineState.loading => l.settings_offlineLoading(s.percent),
        OfflineState.unavailable => l.settings_offlineUnavailable,
      },
    ]);
  }
}
