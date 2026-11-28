import '../posts/models/post.dart';

/// One calendar week (Monday 00:00 to next Monday 00:00, local time).
/// Slots do not repeat: the schedule shows this week and the next one, and
/// each week's slots are added separately.
class ScheduleWeek {
  ScheduleWeek._(this.start);

  factory ScheduleWeek.containing(DateTime moment) => ScheduleWeek._(
    DateTime(moment.year, moment.month, moment.day - (moment.weekday - 1)),
  );

  final DateTime start;

  /// The following calendar week.
  ScheduleWeek get next => ScheduleWeek._(end);

  /// Exclusive end: the next Monday at 00:00.
  DateTime get end => DateTime(start.year, start.month, start.day + 7);

  List<DateTime> get days => [
    for (var i = 0; i < 7; i++)
      DateTime(start.year, start.month, start.day + i),
  ];

  bool contains(DateTime moment) =>
      !moment.isBefore(start) && moment.isBefore(end);

  /// Slots grouped by weekday (index 0 = Monday), each day sorted by time.
  List<List<Post>> group(Iterable<Post> slots) {
    final result = List.generate(7, (_) => <Post>[]);
    for (final slot in slots) {
      if (!contains(slot.startsAt)) continue;
      result[slot.startsAt.weekday - 1].add(slot);
    }
    for (final day in result) {
      day.sort((a, b) => a.startsAt.compareTo(b.startsAt));
    }
    return result;
  }

  String get label =>
      '${_date(start)} – ${_date(DateTime(start.year, start.month, start.day + 6))}';
}

const weekdayNames = [
  'Pazartesi',
  'Salı',
  'Çarşamba',
  'Perşembe',
  'Cuma',
  'Cumartesi',
  'Pazar',
];

const _months = [
  'Ocak',
  'Şubat',
  'Mart',
  'Nisan',
  'Mayıs',
  'Haziran',
  'Temmuz',
  'Ağustos',
  'Eylül',
  'Ekim',
  'Kasım',
  'Aralık',
];

String _date(DateTime day) => '${day.day} ${_months[day.month - 1]}';

String dayLabel(DateTime day) =>
    '${weekdayNames[day.weekday - 1]}, ${_date(day)}';

String clock(DateTime time) =>
    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

String slotTimeLabel(Post slot) =>
    '${clock(slot.startsAt)} – ${clock(slot.endsAt)}';
