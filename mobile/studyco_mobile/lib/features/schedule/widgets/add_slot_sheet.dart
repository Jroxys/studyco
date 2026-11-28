import 'package:flutter/material.dart';

import '../../../core/widgets/academic_catalog_scope.dart';
import '../../posts/data/department_courses.dart';
import '../../posts/models/post.dart';
import '../../posts/widgets/location_catalog_scope.dart';
import '../../profile/models/user_profile.dart';
import '../schedule_week.dart';
import 'time_wheel_sheet.dart';

/// Form for one lesson slot on [day]. Pops with the new slot as a [Post],
/// or null when cancelled. Saving is done by the caller.
class AddSlotSheet extends StatefulWidget {
  const AddSlotSheet({super.key, required this.day, required this.user});

  final DateTime day;
  final UserProfile user;

  static Future<Post?> show(
    BuildContext context, {
    required DateTime day,
    required UserProfile user,
  }) => showModalBottomSheet<Post>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => AddSlotSheet(day: day, user: user),
  );

  @override
  State<AddSlotSheet> createState() => _AddSlotSheetState();
}

class _AddSlotSheetState extends State<AddSlotSheet> {
  final _topic = TextEditingController();
  String? _department;
  DepartmentCourse? _course;
  String? _location;
  TimeOfDay? _start;
  TimeOfDay? _end;
  int _price = 1;
  String? _error;

  /// Lessons are offered only in the teacher's own department.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final catalog = AcademicCatalogScope.of(context);
    final byId = catalog.departments.where(
      (item) => item.id != null && item.id == widget.user.departmentId,
    );
    final next =
        byId.isNotEmpty
            ? byId.first.name
            : catalog.findDepartment(widget.user.department)?.name;
    if (next != _department) {
      _department = next;
      _course = null;
    }
  }

  @override
  void dispose() {
    _topic.dispose();
    super.dispose();
  }

  DateTime? _at(TimeOfDay? time) =>
      time == null
          ? null
          : DateTime(
            widget.day.year,
            widget.day.month,
            widget.day.day,
            time.hour,
            time.minute,
          );

  Future<void> _pick(bool start) async {
    final picked = await TimeWheelSheet.show(
      context,
      title: start ? 'Başlangıç saati' : 'Bitiş saati',
      initial:
          (start ? _start : _end) ??
          (start
              ? const TimeOfDay(hour: 14, minute: 0)
              : TimeOfDay(
                hour: ((_start?.hour ?? 14) + 1) % 24,
                minute: _start?.minute ?? 0,
              )),
    );
    if (!mounted || picked == null) return;
    setState(() {
      if (start) {
        _start = picked;
        _end ??= TimeOfDay(hour: (picked.hour + 1) % 24, minute: picked.minute);
      } else {
        _end = picked;
      }
      _error = null;
    });
  }

  void _save() {
    final start = _at(_start);
    final end = _at(_end);
    final String? error;
    if (_course == null) {
      error = 'Bir ders seç.';
    } else if (_location == null) {
      error = 'Buluşma yerini seç.';
    } else if (start == null || end == null) {
      error = 'Başlangıç ve bitiş saatini seç.';
    } else if (!end.isAfter(start)) {
      error = 'Bitiş saati başlangıçtan sonra olmalı.';
    } else if (end.difference(start) > const Duration(hours: 8)) {
      error = 'Bir ders en fazla 8 saat sürebilir.';
    } else if (!start.isAfter(DateTime.now())) {
      error = 'Geçmiş bir saate ders eklenemez.';
    } else {
      error = null;
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    final topic = _topic.text.trim();
    Navigator.of(context).pop(
      Post(
        id: 'new-slot',
        authorId: widget.user.postsOwnerId,
        authorName: widget.user.firstName,
        title: _course!.title,
        department: _department,
        topic: topic.isEmpty ? _course!.title : topic,
        createdAt: DateTime.now(),
        startsAt: start!,
        endsAt: end!,
        location: _location!,
        type: PostType.tutoring,
        subject: _course!.subject,
        offer: _price == 0 ? PostOffer.free : PostOffer.coffee,
        coffeeCount: _price,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final academic = AcademicCatalogScope.of(context);
    final locations = LocationCatalogScope.of(context);
    final courses = academic.coursesFor(_department);
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Ders saati ekle',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: colors.primary,
              ),
            ),
            Text(dayLabel(widget.day)),
            const SizedBox(height: 16),
            Row(
              key: const ValueKey('slot-department'),
              children: [
                Icon(Icons.school_outlined, size: 20, color: colors.secondary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _department == null
                        ? 'Bölüm bilgin bulunamadı. Profilinden bölümünü kontrol et.'
                        : '$_department dersleri',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color:
                          _department == null ? colors.error : colors.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<DepartmentCourse>(
              key: const ValueKey('slot-course'),
              value: _course,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Ders'),
              items: [
                for (final course in courses)
                  DropdownMenuItem(
                    value: course,
                    child: Text(course.title, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged:
                  (value) => setState(() {
                    _course = value;
                    _error = null;
                  }),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const ValueKey('slot-start'),
                    onPressed: () => _pick(true),
                    icon: const Icon(Icons.schedule),
                    label: Text(_start == null ? 'Başlangıç' : hhmm(_start!)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const ValueKey('slot-end'),
                    onPressed: () => _pick(false),
                    icon: const Icon(Icons.schedule_outlined),
                    label: Text(_end == null ? 'Bitiş' : hhmm(_end!)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: const ValueKey('slot-location'),
              value: _location,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Buluşma yeri'),
              items: [
                for (final name in locations.names)
                  DropdownMenuItem(value: name, child: Text(name)),
              ],
              onChanged:
                  (value) => setState(() {
                    _location = value;
                    _error = null;
                  }),
            ),
            const SizedBox(height: 16),
            const Text('Ücret', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                for (var count = 0; count <= 3; count++)
                  ChoiceChip(
                    key: ValueKey('slot-price-$count'),
                    label: Text(count == 0 ? 'Ücretsiz' : '$count Kahve'),
                    selected: _price == count,
                    onSelected: (_) => setState(() => _price = count),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('slot-topic'),
              controller: _topic,
              maxLength: 160,
              decoration: const InputDecoration(
                labelText: 'Konu (isteğe bağlı)',
                hintText: 'Örn. Vize tekrarı, özyineleme',
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(_error!, style: TextStyle(color: colors.error)),
              ),
            FilledButton(
              key: const ValueKey('slot-save'),
              onPressed: _save,
              child: const Text('Programa ekle'),
            ),
          ],
        ),
      ),
    );
  }
}
