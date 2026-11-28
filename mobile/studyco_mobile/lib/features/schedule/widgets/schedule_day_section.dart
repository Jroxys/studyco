import 'package:flutter/material.dart';

import '../../posts/models/post.dart';
import '../schedule_week.dart';

/// One weekday of the weekly schedule with its lesson slots.
class ScheduleDaySection extends StatelessWidget {
  const ScheduleDaySection({
    super.key,
    required this.day,
    required this.slots,
    required this.slotBuilder,
    this.onAdd,
    this.emptyText = 'Ders saati yok.',
    this.isToday = false,
  });

  /// Decided by the screen, which owns the clock.
  final bool isToday;

  final DateTime day;
  final List<Post> slots;
  final Widget Function(Post slot) slotBuilder;

  /// Shown as "Ders ekle" when the day can still take new slots.
  final VoidCallback? onAdd;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final today = isToday;
    return Container(
      key: ValueKey('schedule-day-${day.weekday}'),
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: today ? colors.secondary : colors.outlineVariant,
          width: today ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        dayLabel(day),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: colors.primary,
                        ),
                      ),
                    ),
                    if (today) ...[
                      const SizedBox(width: 8),
                      Container(
                        key: const ValueKey('schedule-today'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colors.secondary,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'Bugün',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: colors.onSecondary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (onAdd != null)
                TextButton.icon(
                  key: ValueKey('schedule-add-${day.weekday}'),
                  onPressed: onAdd,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Ders ekle'),
                ),
            ],
          ),
          if (slots.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 4),
              child: Text(
                emptyText,
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
            )
          else
            for (final slot in slots)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: slotBuilder(slot),
              ),
        ],
      ),
    );
  }
}

/// A single lesson slot: time, course, place and price.
class ScheduleSlotTile extends StatelessWidget {
  const ScheduleSlotTile({
    super.key,
    required this.slot,
    this.badge,
    this.trailing,
    this.onTap,
  });

  final Post slot;
  final String? badge;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: Color.alphaBlend(
        colors.secondary.withValues(alpha: 0.08),
        colors.surface,
      ),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: ValueKey('schedule-slot-${slot.id}'),
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          child: Row(
            children: [
              SizedBox(
                width: 58,
                child: Column(
                  children: [
                    Text(
                      clock(slot.startsAt),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: colors.primary,
                      ),
                    ),
                    Text(
                      clock(slot.endsAt),
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      slot.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${slot.location} • ${slot.offerLabel}',
                      style: TextStyle(
                        fontSize: 13,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    if (badge != null) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colors.secondary.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          badge!,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: colors.primary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
        ),
      ),
    );
  }
}
