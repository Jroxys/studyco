import 'package:flutter/material.dart';

import '../data/assistant_client.dart';

/// Chat with the StudyCo help assistant: topic and question boxes, free-text
/// questions and "go to that screen" buttons.
class AssistantScreen extends StatefulWidget {
  const AssistantScreen({
    super.key,
    required this.client,
    this.openableScreens = const {},
    this.onOpenScreen,
    this.closeClientOnDispose = false,
  });

  final AssistantClient client;

  /// `action.screen` keys this app can open; other buttons stay hidden.
  final Set<String> openableScreens;
  final ValueChanged<String>? onOpenScreen;
  final bool closeClientOnDispose;

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

sealed class _Entry {}

class _UserEntry extends _Entry {
  _UserEntry(this.text);
  final String text;
}

class _BotEntry extends _Entry {
  _BotEntry(this.reply);
  final AssistantReply reply;
}

class _ErrorEntry extends _Entry {
  _ErrorEntry(this.message, this.retry);
  final String message;
  final Future<AssistantReply> Function() retry;
}

class _AssistantScreenState extends State<AssistantScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _entries = <_Entry>[];
  final _sessionId = AssistantClient.newSessionId();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _ask(null, widget.client.menu);
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    if (widget.closeClientOnDispose) widget.client.close();
    super.dispose();
  }

  /// Shows [userText] (if any) as the user's bubble, then the answer.
  Future<void> _ask(
    String? userText,
    Future<AssistantReply> Function() call,
  ) async {
    if (_busy) return;
    setState(() {
      _entries.removeWhere((e) => e is _ErrorEntry);
      if (userText != null) _entries.add(_UserEntry(userText));
      _busy = true;
    });
    _scrollToEnd();
    try {
      final reply = await call();
      if (!mounted) return;
      setState(() => _entries.add(_BotEntry(reply)));
    } on AssistantFailure catch (failure) {
      if (!mounted) return;
      setState(() => _entries.add(_ErrorEntry(failure.message, call)));
    } finally {
      if (mounted) setState(() => _busy = false);
      _scrollToEnd();
    }
  }

  void _send() {
    final text = _input.text.trim();
    if (text.isEmpty || _busy) return;
    _input.clear();
    _ask(text, () => widget.client.chat(text, sessionId: _sessionId));
  }

  void _choose(AssistantOption option) =>
      _ask(option.title, () => widget.client.open(option));

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Widget _bubble({
    required bool mine,
    required Widget child,
    required ColorScheme colors,
    Key? key,
  }) => Align(
    alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
    child: Container(
      key: key,
      constraints: const BoxConstraints(maxWidth: 320),
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: mine ? colors.primary : colors.secondary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: child,
    ),
  );

  Widget _reply(AssistantReply reply, int index, ColorScheme colors) {
    final action = reply.action;
    final canOpen =
        action != null &&
        widget.onOpenScreen != null &&
        widget.openableScreens.contains(action.screen);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _bubble(
          key: ValueKey('assistant-reply-$index'),
          mine: false,
          colors: colors,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(reply.text, style: const TextStyle(height: 1.4)),
              if (canOpen) ...[
                const SizedBox(height: 10),
                FilledButton.tonalIcon(
                  key: ValueKey('assistant-action-${action.screen}'),
                  onPressed: () => widget.onOpenScreen!(action.screen),
                  icon: const Icon(Icons.arrow_forward, size: 18),
                  label: Text(action.label),
                ),
              ],
            ],
          ),
        ),
        if (reply.options.isNotEmpty) ...[
          if (reply.optionsTitle != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 4, 2),
              child: Text(
                reply.optionsTitle!,
                style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 6),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final option in reply.options)
                  // Long questions wrap instead of being cut off.
                  OutlinedButton.icon(
                    key: ValueKey('assistant-option-${option.id}'),
                    style: OutlinedButton.styleFrom(
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      textStyle: const TextStyle(fontSize: 14),
                    ),
                    icon: Icon(
                      option.isCategory
                          ? Icons.folder_outlined
                          : Icons.help_outline,
                      size: 18,
                    ),
                    label: Text(option.title, softWrap: true),
                    onPressed: _busy ? null : () => _choose(option),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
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
        title: const Text('StudyCo Asistanı'),
        actions: [
          IconButton(
            key: const ValueKey('assistant-menu'),
            tooltip: 'Ana Menü',
            onPressed: _busy ? null : () => _ask(null, widget.client.menu),
            icon: const Icon(Icons.home_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                key: const ValueKey('assistant-messages'),
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                children: [
                  for (final (index, entry) in _entries.indexed)
                    switch (entry) {
                      _UserEntry(:final text) => _bubble(
                        mine: true,
                        colors: colors,
                        child: Text(
                          text,
                          style: TextStyle(color: colors.onPrimary),
                        ),
                      ),
                      _BotEntry(:final reply) => _reply(reply, index, colors),
                      _ErrorEntry(:final message, :final retry) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Column(
                          children: [
                            Text(
                              message,
                              key: const ValueKey('assistant-error'),
                              textAlign: TextAlign.center,
                              style: TextStyle(color: colors.error),
                            ),
                            const SizedBox(height: 6),
                            OutlinedButton(
                              onPressed: _busy ? null : () => _ask(null, retry),
                              child: const Text('Tekrar dene'),
                            ),
                          ],
                        ),
                      ),
                    },
                  if (_busy)
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const ValueKey('assistant-input'),
                      controller: _input,
                      minLines: 1,
                      maxLines: 3,
                      maxLength: 500,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Sorunu yaz',
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton.filled(
                    key: const ValueKey('assistant-send'),
                    tooltip: 'Gönder',
                    onPressed: _busy ? null : _send,
                    icon: const Icon(Icons.send),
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
