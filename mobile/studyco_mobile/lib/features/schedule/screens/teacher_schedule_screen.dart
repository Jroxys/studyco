import 'package:flutter/material.dart';

import '../../posts/domain/posts_repository.dart';
import '../../posts/models/post.dart';
import '../../posts/screens/post_details_screen.dart';
import '../../profile/models/user_profile.dart';
import '../schedule_week.dart';
import '../widgets/schedule_day_section.dart';
import '../widgets/week_switcher.dart';

/// Another teacher's open slots this week. Tapping a slot opens its details,
/// where the student can apply.
class TeacherScheduleScreen extends StatefulWidget {
  const TeacherScheduleScreen({
    super.key,
    required this.teacherId,
    required this.teacherName,
    required this.repository,
    this.user,
    this.clock = DateTime.now,
  });

  final String teacherId;
  final String teacherName;
  final PostsRepository repository;
  final UserProfile? user;
  final DateTime Function() clock;

  @override
  State<TeacherScheduleScreen> createState() => _TeacherScheduleScreenState();
}

class _TeacherScheduleScreenState extends State<TeacherScheduleScreen> {
  bool _nextWeek = false;
  ScheduleWeek get _week {
    final current = ScheduleWeek.containing(widget.clock());
    return _nextWeek ? current.next : current;
  }

  List<Post> _slots = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final now = widget.clock();
      final slots = await widget.repository.fetchTeacherSchedule(
        widget.teacherId,
        from: now.isAfter(_week.start) ? now : _week.start,
        to: _week.end,
      );
      if (!mounted) return;
      setState(() => _slots = slots);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Program yüklenemedi. Yenilemeyi dene.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final today = DateUtils.dateOnly(widget.clock());
    final byDay = _week.group(_slots);
    final upcoming = [
      for (var i = 0; i < 7; i++)
        if (!_week.days[i].isBefore(today)) i,
    ];
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Geri',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text('${widget.teacherName} • Program'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            WeekSwitcher(
              week: _week,
              nextWeek: _nextWeek,
              onChanged:
                  _loading
                      ? null
                      : (next) {
                        setState(() => _nextWeek = next);
                        _load();
                      },
            ),
            const SizedBox(height: 4),
            Text(
              'Başvurmak istediğin ders saatine dokun.',
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(_error!),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: _load,
                      child: const Text('Tekrar dene'),
                    ),
                  ],
                ),
              )
            else if (_slots.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  '${widget.teacherName} ${_nextWeek ? 'gelecek hafta' : 'bu hafta'} için açık ders saati eklememiş.',
                  textAlign: TextAlign.center,
                ),
              )
            else
              for (final i in upcoming)
                ScheduleDaySection(
                  day: _week.days[i],
                  isToday: DateUtils.isSameDay(_week.days[i], today),
                  slots: byDay[i],
                  emptyText: 'Açık ders saati yok.',
                  slotBuilder:
                      (slot) => ScheduleSlotTile(
                        slot: slot,
                        trailing: const Padding(
                          padding: EdgeInsets.only(right: 8),
                          child: Icon(Icons.chevron_right),
                        ),
                        onTap:
                            () => Navigator.of(context).push<void>(
                              MaterialPageRoute(
                                builder:
                                    (_) => PostDetailsScreen(
                                      post: slot,
                                      repository: widget.repository,
                                      user: widget.user,
                                    ),
                              ),
                            ),
                      ),
                ),
          ],
        ),
      ),
    );
  }
}
