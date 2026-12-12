import 'package:flutter/material.dart';

import '../../messages/screens/chat_screen.dart';
import '../../messages/widgets/messages_repository_scope.dart';
import '../../posts/models/post.dart';
import '../../profile/models/user_profile.dart';
import '../domain/applications_repository.dart';
import '../models/application.dart';
import '../widgets/lesson_completion_card.dart';

/// The students who requested one of my lessons: every request, whatever
/// happened to it, with accept / reject for the ones still waiting.
class LessonRequestsScreen extends StatefulWidget {
  const LessonRequestsScreen({
    super.key,
    required this.post,
    required this.repository,
    required this.user,
  });

  final Post post;
  final ApplicationsRepository repository;
  final UserProfile user;

  @override
  State<LessonRequestsScreen> createState() => _LessonRequestsScreenState();
}

class _LessonRequestsScreenState extends State<LessonRequestsScreen> {
  bool _loading = true;
  String? _error;
  final _busy = <String>{};

  String get _ownerId => widget.user.postsOwnerId;
  String? get _completionUserId =>
      widget.repository.isLocal ? _ownerId : widget.user.id;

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
      await widget.repository.refreshIncoming(ownerId: _ownerId);
    } on ApplicationFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Talepler yüklenemedi.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Application> get _requests {
    final items = widget.repository
        .forOwner(_ownerId)
        .where((item) => item.postId == widget.post.id)
        .toList();
    // Waiting requests first, then the newest.
    items.sort((a, b) {
      if (a.isPending != b.isPending) return a.isPending ? -1 : 1;
      final at = a.createdAt, bt = b.createdAt;
      return at == null || bt == null ? 0 : bt.compareTo(at);
    });
    return items;
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _respond(Application request, bool accept) async {
    final name = request.applicant?.displayName ?? 'Bu öğrenci';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(accept ? 'Talebi kabul et' : 'Talebi reddet'),
        content: Text(
          accept
              ? '$name ile ders yapmayı kabul ediyor musun? Bu derse gelen '
                    'diğer bekleyen talepler otomatik iptal edilir.'
              : '$name adlı öğrencinin talebini reddetmek istiyor musun?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(accept ? 'Kabul et' : 'Reddet'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy.add(request.id));
    try {
      if (accept) {
        await widget.repository.accept(request.id, ownerId: _ownerId);
      } else {
        await widget.repository.reject(request.id, ownerId: _ownerId);
      }
      if (mounted) _snack(accept ? 'Talep kabul edildi.' : 'Talep reddedildi.');
    } on ApplicationFailure catch (failure) {
      if (mounted) _snack(failure.message);
    } catch (_) {
      if (mounted) _snack('İşlem tamamlanamadı. Tekrar dene.');
    } finally {
      if (mounted) setState(() => _busy.remove(request.id));
    }
  }

  Future<void> _confirmLesson(Application request) async {
    final userId = _completionUserId;
    if (userId == null || userId.trim().isEmpty || !_busy.add(request.id)) {
      return;
    }
    setState(() {});
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Dersi Tamamla'),
          content: const Text(
            'Bu dersin gerçekleştiğini ve tamamlandığını onaylıyor musun?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Vazgeç'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Onayla'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      await widget.repository.confirmLesson(request.id, userId: userId);
    } on ApplicationFailure catch (failure) {
      if (mounted) _snack(failure.message);
    } catch (_) {
      if (mounted) _snack('Ders onayı kaydedilemedi. Lütfen tekrar dene.');
    } finally {
      _busy.remove(request.id);
      if (mounted) setState(() {});
    }
  }

  Future<void> _refreshLesson() async {
    try {
      await widget.repository.refreshIncoming(ownerId: _ownerId);
    } catch (_) {
      if (mounted) _snack('Ders durumu yenilenemedi. Lütfen tekrar dene.');
    }
  }

  void _chat(Application request) {
    final messages = MessagesRepositoryScope.maybeOf(context);
    if (messages == null || request.conversationId == null) return;
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          repository: messages,
          conversationId: request.conversationId!,
          title: request.applicant?.displayName ?? 'Sohbet',
          subtitle: widget.post.title,
        ),
      ),
    );
  }

  String _status(Application request) => switch (request.status) {
    ApplicationStatus.pending => 'Beklemede',
    ApplicationStatus.accepted => 'Kabul edildi',
    ApplicationStatus.rejected => 'Reddedildi',
    ApplicationStatus.autoCancelled => 'Otomatik iptal',
    ApplicationStatus.unknown => 'Bilinmiyor',
  };

  Color _statusColor(Application request, ColorScheme colors) =>
      switch (request.status) {
        ApplicationStatus.pending => colors.tertiary,
        ApplicationStatus.accepted => colors.secondary,
        ApplicationStatus.rejected => colors.error,
        _ => colors.onSurfaceVariant,
      };

  Widget _row(Application request, ColorScheme colors) {
    final name = request.applicant?.displayName ?? 'Öğrenci';
    final busy = _busy.contains(request.id);
    final canDecide =
        widget.repository.canAccept(request, ownerId: _ownerId) ||
        widget.repository.canReject(request, ownerId: _ownerId);
    final canChat =
        request.status == ApplicationStatus.accepted &&
        request.conversationId != null &&
        MessagesRepositoryScope.maybeOf(context) != null;
    final statusColor = _statusColor(request, colors);
    return Container(
      key: ValueKey('lesson-request-${request.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: colors.secondary.withValues(alpha: 0.18),
                child: Text(name.characters.first.toUpperCase()),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _status(request),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          if (request.status == ApplicationStatus.accepted &&
              !request.isLocallyCancelled) ...[
            const SizedBox(height: 12),
            LessonCompletionCard(
              application: request,
              userId: _completionUserId,
              busy: busy,
              onConfirm: () => _confirmLesson(request),
              onRefresh: widget.repository.isLocal ? null : _refreshLesson,
            ),
          ],
          if (canDecide) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: ValueKey('lesson-request-reject-${request.id}'),
                    onPressed: busy ? null : () => _respond(request, false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.error,
                    ),
                    child: const Text('Reddet'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    key: ValueKey('lesson-request-accept-${request.id}'),
                    onPressed: busy ? null : () => _respond(request, true),
                    child: const Text('Kabul et'),
                  ),
                ),
              ],
            ),
          ],
          if (canChat) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: ValueKey('lesson-request-chat-${request.id}'),
              onPressed: () => _chat(request),
              icon: const Icon(Icons.chat_bubble_outline),
              label: const Text('Mesaj gönder'),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final post = widget.post;
    String hm(DateTime t) =>
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Geri',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('Talep Edenler'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: widget.repository,
        builder: (context, _) {
          final requests = _requests;
          return RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Text(
                  post.title,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${post.startsAt.day.toString().padLeft(2, '0')}.'
                  '${post.startsAt.month.toString().padLeft(2, '0')}.'
                  '${post.startsAt.year} • ${hm(post.startsAt)}–${hm(post.endsAt)}'
                  ' • ${post.location}',
                  style: TextStyle(color: colors.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                if (_loading && requests.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_error != null && requests.isEmpty)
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
                else if (requests.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Bu derse henüz talep gelmedi.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colors.onSurfaceVariant),
                    ),
                  )
                else ...[
                  Text(
                    '${requests.length} öğrenci talep gönderdi',
                    key: const ValueKey('lesson-requests-count'),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 10),
                  for (final request in requests) _row(request, colors),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
