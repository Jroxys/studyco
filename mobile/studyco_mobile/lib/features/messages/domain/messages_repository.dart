import 'package:flutter/foundation.dart';

class MessagesFailure implements Exception {
  const MessagesFailure(this.message);
  final String message;
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.body,
    required this.sentAt,
    this.readAt,
  });

  final String id;
  final String senderId;
  final String body;
  final DateTime sentAt;
  final DateTime? readAt;
}

/// One lesson's chat, opened by the server when a request is accepted.
class Conversation {
  const Conversation({
    required this.id,
    required this.requestId,
    required this.topic,
    required this.counterpartId,
    required this.counterpartName,
    this.lastMessage,
    this.unreadCount = 0,
  });

  final String id;
  final String requestId;
  final String topic;
  final String counterpartId;
  final String counterpartName;
  final ChatMessage? lastMessage;
  final int unreadCount;
}

class MessagePage {
  const MessagePage({required this.items, required this.nextCursor});

  /// Oldest first, ready to show top to bottom.
  final List<ChatMessage> items;

  /// Cursor for older messages, null when this is the beginning.
  final String? nextCursor;
}

/// Chats of the signed-in user.
abstract class MessagesRepository extends ChangeNotifier {
  String get userId;
  List<Conversation> get conversations;
  int get unreadCount =>
      conversations.fold(0, (sum, item) => sum + item.unreadCount);

  Conversation? byId(String id) =>
      conversations.where((item) => item.id == id).firstOrNull;

  Future<void> refresh();
  Future<MessagePage> fetchMessages(String conversationId, {String? cursor});
  Future<ChatMessage> send(String conversationId, String body);
  Future<void> markRead(String conversationId);
}
