import '../../../core/api/api_client.dart';
import '../domain/messages_repository.dart';

/// `/api/v1/conversations` for the signed-in user.
class RemoteMessagesRepository extends MessagesRepository {
  RemoteMessagesRepository({required this.api, required this.userId});

  final ApiClient api;
  @override
  final String userId;
  List<Conversation> _conversations = const [];
  bool _disposed = false;

  @override
  List<Conversation> get conversations => _conversations;

  @override
  Future<void> refresh() async {
    try {
      final rows = await fetchAllPages(api, '/conversations', maxPages: 5);
      _conversations = List.unmodifiable(rows.map(_conversation));
      _notify();
    } catch (error) {
      throw MessagesFailure(
        apiErrorMessage(error, fallback: 'Sohbetler yüklenemedi.'),
      );
    }
  }

  @override
  Future<MessagePage> fetchMessages(
    String conversationId, {
    String? cursor,
  }) async {
    try {
      final json =
          await api.get(
                '/conversations/$conversationId/messages',
                query: {'limit': 50, 'cursor': cursor},
              )
              as Map<String, dynamic>;
      final items =
          (json['items'] as List)
              .cast<Map<String, dynamic>>()
              .map(_message)
              .toList()
              .reversed
              .toList();
      return MessagePage(
        items: items,
        nextCursor: json['nextCursor'] as String?,
      );
    } catch (error) {
      throw MessagesFailure(
        apiErrorMessage(error, fallback: 'Mesajlar yüklenemedi.'),
      );
    }
  }

  @override
  Future<ChatMessage> send(String conversationId, String body) async {
    final text = body.trim();
    if (text.isEmpty) throw const MessagesFailure('Boş mesaj gönderilemez.');
    try {
      final json = await api.post(
        '/conversations/$conversationId/messages',
        body: {'body': text},
      );
      final message = _message(json as Map<String, dynamic>);
      _conversations = List.unmodifiable([
        for (final item in _conversations)
          item.id == conversationId ? _withLast(item, message) : item,
      ]);
      _notify();
      return message;
    } catch (error) {
      throw MessagesFailure(
        apiErrorMessage(error, fallback: 'Mesaj gönderilemedi.'),
      );
    }
  }

  @override
  Future<void> markRead(String conversationId) async {
    final current = byId(conversationId);
    if (current == null || current.unreadCount == 0) return;
    try {
      await api.post('/conversations/$conversationId/read');
    } catch (_) {
      return; // The badge stays until the next successful refresh.
    }
    _conversations = List.unmodifiable([
      for (final item in _conversations)
        item.id == conversationId ? _withLast(item, item.lastMessage, 0) : item,
    ]);
    _notify();
  }

  Conversation _withLast(Conversation item, ChatMessage? last, [int? unread]) =>
      Conversation(
        id: item.id,
        requestId: item.requestId,
        topic: item.topic,
        counterpartId: item.counterpartId,
        counterpartName: item.counterpartName,
        lastMessage: last,
        unreadCount: unread ?? item.unreadCount,
      );

  Conversation _conversation(Map<String, dynamic> json) {
    final person = json['counterpart'] as Map<String, dynamic>;
    final initial = (person['lastNameInitial'] as String? ?? '').trim();
    final last = json['lastMessage'];
    return Conversation(
      id: json['id'] as String,
      requestId: json['requestId'] as String,
      topic: (json['listing'] as Map<String, dynamic>)['topic'] as String,
      counterpartId: person['id'] as String,
      counterpartName:
          initial.isEmpty
              ? person['firstName'] as String
              : '${person['firstName']} $initial.',
      lastMessage: last is Map<String, dynamic> ? _message(last) : null,
      unreadCount: (json['unreadCount'] as num? ?? 0).toInt(),
    );
  }

  ChatMessage _message(Map<String, dynamic> json) => ChatMessage(
    id: json['id'] as String,
    senderId: json['senderId'] as String,
    body: json['body'] as String,
    sentAt: DateTime.parse(json['sentAt'] as String).toLocal(),
    readAt: DateTime.tryParse(json['readAt'] as String? ?? '')?.toLocal(),
  );

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
