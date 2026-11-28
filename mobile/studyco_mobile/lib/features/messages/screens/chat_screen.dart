import 'dart:async';

import 'package:flutter/material.dart';

import '../domain/messages_repository.dart';

/// One lesson chat. New messages are fetched every few seconds while open.
class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.repository,
    required this.conversationId,
    required this.title,
    this.subtitle,
    this.pollInterval = const Duration(seconds: 5),
  });

  final MessagesRepository repository;
  final String conversationId;
  final String title;
  final String? subtitle;
  final Duration pollInterval;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  List<ChatMessage> _messages = const [];
  String? _olderCursor;
  bool _loading = true;
  bool _sending = false;
  bool _loadingOlder = false;
  String? _error;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _load();
    _poll = Timer.periodic(widget.pollInterval, (_) => _load(quiet: true));
  }

  @override
  void dispose() {
    _poll?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    if (!quiet) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final page = await widget.repository.fetchMessages(widget.conversationId);
      if (!mounted) return;
      final grew =
          page.items.length != _messages.length ||
          (page.items.isNotEmpty &&
              _messages.isNotEmpty &&
              page.items.last.id != _messages.last.id);
      // Keep older pages that were loaded on demand.
      final latestIds = page.items.map((m) => m.id).toSet();
      final older = _messages.where(
        (m) =>
            !latestIds.contains(m.id) &&
            (page.items.isEmpty || m.sentAt.isBefore(page.items.first.sentAt)),
      );
      setState(() {
        _messages = [...older, ...page.items];
        if (_olderCursor == null || !quiet) _olderCursor = page.nextCursor;
        _error = null;
      });
      if (grew || !quiet) {
        unawaited(widget.repository.markRead(widget.conversationId));
        _scrollToEnd();
      }
    } on MessagesFailure catch (failure) {
      if (!mounted || quiet) return;
      setState(() => _error = failure.message);
    } finally {
      if (mounted && !quiet) setState(() => _loading = false);
    }
  }

  Future<void> _loadOlder() async {
    final cursor = _olderCursor;
    if (cursor == null || _loadingOlder) return;
    setState(() => _loadingOlder = true);
    try {
      final page = await widget.repository.fetchMessages(
        widget.conversationId,
        cursor: cursor,
      );
      if (!mounted) return;
      setState(() {
        _messages = [...page.items, ..._messages];
        _olderCursor = page.nextCursor;
      });
    } on MessagesFailure catch (failure) {
      if (mounted) _snack(failure.message);
    } finally {
      if (mounted) setState(() => _loadingOlder = false);
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final message = await widget.repository.send(widget.conversationId, text);
      if (!mounted) return;
      _input.clear();
      setState(() => _messages = [..._messages, message]);
      _scrollToEnd();
    } on MessagesFailure catch (failure) {
      if (mounted) _snack(failure.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  String _time(DateTime at) {
    final now = DateTime.now();
    final hm =
        '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
    return DateUtils.isSameDay(at, now)
        ? hm
        : '${at.day.toString().padLeft(2, '0')}.${at.month.toString().padLeft(2, '0')} $hm';
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final me = widget.repository.userId;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Geri',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title),
            if (widget.subtitle != null)
              Text(
                widget.subtitle!,
                style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
              ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child:
                  _loading
                      ? const Center(child: CircularProgressIndicator())
                      : _error != null
                      ? Center(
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
                      )
                      : _messages.isEmpty
                      ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'Henüz mesaj yok. Dersin saatini ve yerini '
                            'netleştirmek için ilk mesajı gönder.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: colors.onSurfaceVariant),
                          ),
                        ),
                      )
                      : ListView.builder(
                        key: const ValueKey('chat-messages'),
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                        itemCount:
                            _messages.length + (_olderCursor != null ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (_olderCursor != null && index == 0) {
                            return Center(
                              child: TextButton(
                                onPressed: _loadingOlder ? null : _loadOlder,
                                child: const Text('Önceki mesajlar'),
                              ),
                            );
                          }
                          final message =
                              _messages[index - (_olderCursor != null ? 1 : 0)];
                          final mine = message.senderId == me;
                          return Align(
                            alignment:
                                mine
                                    ? Alignment.centerRight
                                    : Alignment.centerLeft,
                            child: Container(
                              key: ValueKey('chat-message-${message.id}'),
                              constraints: const BoxConstraints(maxWidth: 300),
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                              decoration: BoxDecoration(
                                color:
                                    mine
                                        ? colors.primary
                                        : colors.secondary.withValues(
                                          alpha: 0.14,
                                        ),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Column(
                                crossAxisAlignment:
                                    mine
                                        ? CrossAxisAlignment.end
                                        : CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    message.body,
                                    style: TextStyle(
                                      color:
                                          mine
                                              ? colors.onPrimary
                                              : colors.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _time(message.sentAt),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: (mine
                                              ? colors.onPrimary
                                              : colors.onSurfaceVariant)
                                          .withValues(alpha: 0.8),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const ValueKey('chat-input'),
                      controller: _input,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 2000,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Mesaj yaz',
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton.filled(
                    key: const ValueKey('chat-send'),
                    tooltip: 'Gönder',
                    onPressed: _sending ? null : _send,
                    icon:
                        _sending
                            ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                            : const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
