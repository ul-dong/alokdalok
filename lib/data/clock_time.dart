/// 시계 놀이의 시각: 몇 시(정각) 또는 몇 시 반
class ClockTime {
  const ClockTime(this.hour, {this.half = false});

  /// 1~12
  final int hour;
  final bool half;

  int get minute => half ? 30 : 0;

  static final all = [
    for (var h = 1; h <= 12; h++) ...[ClockTime(h), ClockTime(h, half: true)],
  ];

  @override
  bool operator ==(Object other) =>
      other is ClockTime && other.hour == hour && other.half == half;
  @override
  int get hashCode => Object.hash(hour, half);
  @override
  String toString() => '$hour:${half ? '30' : '00'}';
}
