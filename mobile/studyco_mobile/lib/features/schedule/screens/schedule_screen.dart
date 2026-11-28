import 'package:flutter/material.dart';

import '../../applications/screens/applications_screen.dart';
import '../../home/widgets/home_bottom_navigation.dart';
import '../../posts/domain/posts_repository.dart';
import '../../posts/models/post.dart';
import '../../profile/models/user_profile.dart';
import '../../profile/navigation/profile_navigation.dart';
import '../../profile/widgets/profile_repository_scope.dart';
import '../../search/screens/search_screen.dart';
import '../schedule_week.dart';
import '../widgets/add_slot_sheet.dart';
import '../widgets/schedule_day_section.dart';
import '../widgets/week_switcher.dart';

/// "Programım": the signed-in user's lesson slots for this week. Each slot
/// is published like a listing, so students find it in Home, Search and on
/// the teacher's schedule, and apply to it.
class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({
    super.key,
    required this.repository,
    required this.user,
    this.onHome,
    this.clock = DateTime.now,
  });

  final PostsRepository repository;
  final UserProfile user;
  final VoidCallback? onHome;
  final DateTime Function() clock;

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  bool _nextWeek = false;
  ScheduleWeek get _week {
    final current = ScheduleWeek.containing(widget.clock());
    return _nextWeek ? current.next : current;
  }

  List<Post> _slots = const [];
  bool _loading = true;
  String? _error;
  final Set<String> _busy = {};

  UserProfile get _user =>
      ProfileRepositoryScope.currentOf(context, widget.user);

  @override
  void initState() {
    super.initState();
    widget.repository.addListener(_fromSnapshot);
    _load();
  }

  @override
  void dispose() {
    widget.repository.removeListener(_fromSnapshot);
    super.dispose();
  }

  void _fromSnapshot() {
    if (!mounted || _loading) return;
    setState(() {
      _slots =
          widget.repository.posts
              .where(
                (post) =>
                    post.authorId == widget.user.postsOwnerId &&
                    _week.contains(post.startsAt),
              )
              .toList();
    });
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final slots = await widget.repository.fetchTeacherSchedule(
        widget.user.postsOwnerId,
        from: _week.start,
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

  void _message(String text) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _add(DateTime day) async {
    final slot = await AddSlotSheet.show(context, day: day, user: _user);
    if (!mounted || slot == null) return;
    try {
      await widget.repository.addPost(slot);
      if (!mounted) return;
      _message('Ders saati programına eklendi.');
      await _load();
    } catch (error) {
      if (!mounted) return;
      _message(
        error is StateError
            ? error.message
            : 'Ders saati eklenemedi. Bilgileri kontrol edip tekrar dene.',
      );
    }
  }

  Future<void> _remove(Post slot) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Ders saatini kaldır'),
            content: Text(
              '${dayLabel(slot.startsAt)} ${slotTimeLabel(slot)} • ${slot.title} programından kaldırılsın mı?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Vazgeç'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Kaldır'),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy.add(slot.id));
    try {
      await widget.repository.deletePost(
        slot.id,
        ownerId: widget.user.postsOwnerId,
      );
      if (!mounted) return;
      setState(
        () => _slots = _slots.where((item) => item.id != slot.id).toList(),
      );
      _message('Ders saati kaldırıldı.');
    } catch (error) {
      if (!mounted) return;
      _message(
        error is StateError ? error.message : 'Ders saati kaldırılamadı.',
      );
    } finally {
      if (mounted) setState(() => _busy.remove(slot.id));
    }
  }

  String _badge(Post slot) {
    if (slot.status == PostStatus.booked) {
      final total = slot.applicationCount ?? 0;
      return total > 1 ? 'Rezerve edildi • $total başvuru' : 'Rezerve edildi';
    }
    if (!slot.startsAt.isAfter(widget.clock())) return 'Geçti';
    final pending = slot.pendingApplicationCount ?? slot.applicationCount ?? 0;
    final total = slot.applicationCount ?? pending;
    if (pending > 0) return '$pending başvuru bekliyor';
    return total > 0 ? '$total başvuru' : 'Başvuruya açık';
  }

  /// Every request this slot received, so none disappear after an accept.
  void _openApplications(Post slot) => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder:
          (_) => ApplicationsScreen(
            postsRepository: widget.repository,
            repository: widget.repository.applicationsRepository,
            user: _user,
            incoming: true,
            postId: slot.id,
          ),
    ),
  );

  bool _removable(Post slot) =>
      slot.status == PostStatus.published &&
      (slot.applicationCount ?? 0) == 0 &&
      slot.startsAt.isAfter(widget.clock());

  void _navigate(int index) {
    if (index == 1) return;
    final navigator = Navigator.of(context);
    void home() {
      if (widget.onHome != null) {
        widget.onHome!();
      } else {
        navigator.pop();
      }
    }

    if (index == 0) {
      home();
    } else if (index == 2) {
      navigator.push<void>(
        MaterialPageRoute(
          builder:
              (_) => SearchScreen(
                repository: widget.repository,
                user: _user,
                onHome: () {
                  navigator.pop();
                  home();
                },
              ),
        ),
      );
    } else {
      ProfileNavigation.open(
        context,
        user: _user,
        repository: widget.repository,
        sourceIndex: 1,
        onHome: home,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final today = DateUtils.dateOnly(widget.clock());
    final byDay = _week.group(_slots);
    return Scaffold(
      appBar: AppBar(
        leading:
            Navigator.of(context).canPop()
                ? IconButton(
                  tooltip: 'Geri',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => Navigator.of(context).maybePop(),
                )
                : null,
        title: const Text('Haftalık Programım'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      bottomNavigationBar: HomeBottomNavigation(
        selectedIndex: 1,
        onSelected: _navigate,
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
              'Ders verebileceğin saatleri ekle. Öğrenciler bu saatleri Ana Sayfa, '
              'Ara ve senin programında görüp başvurur. Saatler tekrar etmez; '
              'her hafta için ayrı eklersin.',
              style: TextStyle(color: colors.onSurfaceVariant, height: 1.4),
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
            else
              for (var i = 0; i < 7; i++)
                ScheduleDaySection(
                  day: _week.days[i],
                  isToday: DateUtils.isSameDay(_week.days[i], today),
                  slots: byDay[i],
                  onAdd:
                      _week.days[i].isBefore(today)
                          ? null
                          : () => _add(_week.days[i]),
                  emptyText:
                      _week.days[i].isBefore(today)
                          ? 'Bu tarih geçti.'
                          : 'Henüz ders saati eklemedin.',
                  slotBuilder:
                      (slot) => ScheduleSlotTile(
                        slot: slot,
                        badge: _badge(slot),
                        onTap:
                            (slot.applicationCount ?? 0) > 0 &&
                                    widget.repository.applicationsRepository !=
                                        null
                                ? () => _openApplications(slot)
                                : null,
                        trailing:
                            _busy.contains(slot.id)
                                ? const Padding(
                                  padding: EdgeInsets.all(12),
                                  child: SizedBox.square(
                                    dimension: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                )
                                : _removable(slot)
                                ? IconButton(
                                  key: ValueKey('schedule-remove-${slot.id}'),
                                  tooltip: 'Kaldır',
                                  onPressed: () => _remove(slot),
                                  icon: Icon(
                                    Icons.delete_outline,
                                    color: colors.error,
                                  ),
                                )
                                : null,
                      ),
                ),
          ],
        ),
      ),
    );
  }
}
