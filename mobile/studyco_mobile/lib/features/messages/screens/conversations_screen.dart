import 'package:flutter/material.dart';

import '../domain/messages_repository.dart';
import 'chat_screen.dart';

/// All lesson chats; one opens automatically for each accepted request.
class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({super.key, required this.repository});

  final MessagesRepository repository;

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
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
      await widget.repository.refresh();
    } on MessagesFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(Conversation item) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder:
            (_) => ChatScreen(
              repository: widget.repository,
              conversationId: item.id,
              title: item.counterpartName,
              subtitle: item.topic,
            ),
      ),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Geri',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('Mesajlar'),
      ),
      body: ListenableBuilder(
        listenable: widget.repository,
        builder: (context, _) {
          final items = widget.repository.conversations;
          if (_loading && items.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_error != null && items.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error!),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _load,
                    child: const Text('Tekrar dene'),
                  ),
                ],
              ),
            );
          }
          if (items.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Henüz sohbetin yok. Bir ders talebi kabul edildiğinde '
                  'karşı tarafla sohbet burada açılır.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colors.onSurfaceVariant),
                ),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: _load,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: items.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final item = items[index];
                final last = item.lastMessage;
                final mine = last?.senderId == widget.repository.userId;
                return ListTile(
                  key: ValueKey('conversation-${item.id}'),
                  onTap: () => _open(item),
                  leading: CircleAvatar(
                    backgroundColor: colors.secondary.withValues(alpha: 0.2),
                    child: Text(
                      item.counterpartName.characters.first.toUpperCase(),
                    ),
                  ),
                  title: Text(
                    item.counterpartName,
                    style: TextStyle(
                      fontWeight:
                          item.unreadCount > 0
                              ? FontWeight.w700
                              : FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    last == null
                        ? item.topic
                        : '${mine ? 'Sen: ' : ''}${last.body}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing:
                      item.unreadCount > 0
                          ? CircleAvatar(
                            radius: 11,
                            backgroundColor: colors.secondary,
                            child: Text(
                              '${item.unreadCount}',
                              style: TextStyle(
                                fontSize: 11,
                                color: colors.onSecondary,
                              ),
                            ),
                          )
                          : const Icon(Icons.chevron_right),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
