import 'package:flutter/material.dart';

import '../schedule_week.dart';

/// "Bu hafta / Gelecek hafta" toggle with the selected week's date range.
class WeekSwitcher extends StatelessWidget {
  const WeekSwitcher({
    super.key,
    required this.week,
    required this.nextWeek,
    required this.onChanged,
  });

  final ScheduleWeek week;
  final bool nextWeek;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<bool>(
          key: const ValueKey('schedule-week-switch'),
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: false, label: Text('Bu hafta')),
            ButtonSegment(value: true, label: Text('Gelecek hafta')),
          ],
          selected: {nextWeek},
          onSelectionChanged:
              onChanged == null ? null : (value) => onChanged!(value.first),
        ),
        const SizedBox(height: 10),
        Text(
          week.label,
          key: const ValueKey('schedule-week-label'),
          style: TextStyle(fontWeight: FontWeight.w700, color: colors.primary),
        ),
      ],
    );
  }
}
