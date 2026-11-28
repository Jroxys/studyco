import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Simple 24-hour time picker: an hour wheel (00–23) and a minute wheel
/// (5-minute steps). No dial and no AM/PM.
class TimeWheelSheet extends StatefulWidget {
  const TimeWheelSheet({super.key, required this.title, required this.initial});

  final String title;
  final TimeOfDay initial;

  static const minuteStep = 5;

  static Future<TimeOfDay?> show(
    BuildContext context, {
    required String title,
    required TimeOfDay initial,
  }) => showModalBottomSheet<TimeOfDay>(
    context: context,
    showDragHandle: true,
    builder: (_) => TimeWheelSheet(title: title, initial: initial),
  );

  @override
  State<TimeWheelSheet> createState() => _TimeWheelSheetState();
}

class _TimeWheelSheetState extends State<TimeWheelSheet> {
  late int _hour = widget.initial.hour;
  late int _minuteIndex =
      (widget.initial.minute / TimeWheelSheet.minuteStep).round() %
      (60 ~/ TimeWheelSheet.minuteStep);
  late final _hours = FixedExtentScrollController(initialItem: _hour);
  late final _minutes = FixedExtentScrollController(initialItem: _minuteIndex);

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    super.dispose();
  }

  Widget _wheel({
    required Key key,
    required FixedExtentScrollController controller,
    required int count,
    required String Function(int) label,
    required ValueChanged<int> onChanged,
  }) => SizedBox(
    width: 90,
    child: CupertinoPicker(
      key: key,
      scrollController: controller,
      itemExtent: 44,
      looping: true,
      selectionOverlay: const CupertinoPickerDefaultSelectionOverlay(),
      onSelectedItemChanged: (index) => onChanged(index % count),
      children: [
        for (var i = 0; i < count; i++)
          Center(
            child: Text(
              label(i),
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
            ),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 160,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _wheel(
                    key: const ValueKey('time-hour'),
                    controller: _hours,
                    count: 24,
                    label: (i) => i.toString().padLeft(2, '0'),
                    onChanged: (i) => _hour = i,
                  ),
                  const Text(
                    ':',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                  ),
                  _wheel(
                    key: const ValueKey('time-minute'),
                    controller: _minutes,
                    count: 60 ~/ TimeWheelSheet.minuteStep,
                    label:
                        (i) => (i * TimeWheelSheet.minuteStep)
                            .toString()
                            .padLeft(2, '0'),
                    onChanged: (i) => _minuteIndex = i,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('İptal'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    key: const ValueKey('time-confirm'),
                    onPressed:
                        () => Navigator.of(context).pop(
                          TimeOfDay(
                            hour: _hour,
                            minute: _minuteIndex * TimeWheelSheet.minuteStep,
                          ),
                        ),
                    child: const Text('Seç'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// "14:05": always 24-hour, independent of the device locale.
String hhmm(TimeOfDay time) =>
    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
