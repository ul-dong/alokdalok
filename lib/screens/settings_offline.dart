part of 'settings_screen.dart';

/// 부모님 화면: 웹에서 인터넷 없이 놀 준비가 얼마나 됐는지 (글자만, 소리 없음).
/// '부모님께' 고정 안내와 섞지 않고 그 아래 따로 한 줄로, 상태마다 아이콘·색이 다르다.
/// - 완료: "인터넷 없이도 놀 수 있어요." (초록 체크)
/// - 받는 중: "인터넷 없이 놀 준비 중이에요 (n%). 와이파이에서 앱을 잠시 열어 두세요." (파란 내려받기)
/// - 사용 불가: "이 브라우저에서는 인터넷이 연결돼 있을 때만 놀 수 있어요." (주황 와이파이)
/// 개발자 모드(?debug=1)면 마지막 서비스 워커 등록 오류를 아래에 작게 덧붙인다.
/// 앱(안드로이드·iOS)에서는 보이지 않는다. 열려 있는 동안 2초마다 새로 묻는다.
class OfflineStatusNote extends StatefulWidget {
  const OfflineStatusNote({super.key, this.read, this.web = kIsWeb});

  /// 상태 읽기 (없으면 [WebOffline.status], 시험에서는 가짜)
  final Future<OfflineStatus> Function(String locale)? read;

  /// 웹에서만 보인다
  final bool web;

  /// 상태별 아이콘과 색 (시험·미리보기에서 확인)
  static (IconData, Color) look(OfflineState s) => switch (s) {
    OfflineState.ready => (Icons.check_circle_rounded, const Color(0xFF2E9E6A)),
    OfflineState.loading => (Icons.downloading_rounded, Palette.info),
    OfflineState.unavailable => (Icons.wifi_rounded, const Color(0xFFD9822B)),
  };

  static const iconKey = ValueKey('offlineStatusIcon');
  static const debugKey = ValueKey('offlineStatusDebug');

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
    final (icon, color) = OfflineStatusNote.look(s.state);
    final text = switch (s.state) {
      OfflineState.ready => l.settings_offlineReady,
      OfflineState.loading => l.settings_offlineLoading(s.percent),
      OfflineState.unavailable => l.settings_offlineUnavailable,
    };
    final debug = s.debugError;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
      decoration: BoxDecoration(
        color: Color.lerp(Colors.white, color, .10),
        borderRadius: BorderRadius.circular(Radii.lg),
        border: Border.all(color: color.withValues(alpha: .55), width: 1.5),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, key: OfflineStatusNote.iconKey, color: color, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    text,
                    style: const TextStyle(
                      fontSize: TextSizes.small,
                      color: Palette.text,
                      height: 1.4,
                    ),
                  ),
                ),
                if (debug != null && debug.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    debug,
                    key: OfflineStatusNote.debugKey,
                    style: const TextStyle(
                      fontSize: TextSizes.caption,
                      color: Palette.textSoft,
                      height: 1.3,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
