import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:studyco_mobile/core/api/api_client.dart';
import 'package:studyco_mobile/features/messages/data/remote_messages_repository.dart';
import 'package:studyco_mobile/features/messages/screens/chat_screen.dart';
import 'package:studyco_mobile/features/messages/screens/conversations_screen.dart';

const me = '44444444-4444-4444-8444-444444444444';
const teacher = '55555555-5555-4555-8555-555555555555';
const conversationId = '99999999-9999-4999-8999-999999999999';

/// Minimal chat server: one conversation, messages kept in memory.
class ChatServer {
  final List<Map<String, dynamic>> messages = [
    _msg('m1', teacher, 'Merhaba, yarın görüşürüz', '2030-01-02T10:00:00Z'),
    _msg('m2', me, 'Tamam, Espressolab olur mu?', '2030-01-02T10:05:00Z'),
  ];
  int unread = 1;
  final List<String> calls = [];

  static Map<String, dynamic> _msg(
    String id,
    String sender,
    String body,
    String at,
  ) => {
    'id': id,
    'senderId': sender,
    'body': body,
    'sentAt': at,
    'readAt': null,
  };

  http.Response _json(Object? body, [int status = 200]) => http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  late final ApiClient api = ApiClient(
    baseUrl: 'http://api.test',
    httpClient: MockClient((request) async {
      final key =
          '${request.method} ${request.url.path.replaceFirst('/api/v1', '')}';
      calls.add(key);
      switch (key) {
        case 'GET /conversations':
          return _json({
            'items': [
              {
                'id': conversationId,
                'requestId': '88888888-8888-4888-8888-888888888888',
                'listing': {'id': 'l', 'topic': 'Döngüler'},
                'counterpart': {
                  'id': teacher,
                  'firstName': 'Mehmet',
                  'lastNameInitial': 'K',
                  'departmentId': teacher,
                },
                'lastMessage': messages.last,
                'unreadCount': unread,
              },
            ],
            'nextCursor': null,
          });
        case 'GET /conversations/$conversationId/messages':
          // Newest first, like the backend.
          return _json({
            'items': messages.reversed.toList(),
            'nextCursor': null,
          });
        case 'POST /conversations/$conversationId/messages':
          final body = (jsonDecode(request.body) as Map)['body'] as String;
          final created = _msg(
            'm${messages.length + 1}',
            me,
            body,
            '2030-01-02T11:00:00Z',
          );
          messages.add(created);
          return _json(created, 201);
        case 'POST /conversations/$conversationId/read':
          unread = 0;
          return http.Response('', 204);
      }
      return _json({
        'error': {'code': 'NOT_FOUND', 'message': ''},
      }, 404);
    }),
  );
}

void main() {
  test('conversations, ordering, sending and read state', () async {
    final server = ChatServer();
    final repo = RemoteMessagesRepository(api: server.api, userId: me);
    addTearDown(repo.dispose);

    await repo.refresh();
    expect(repo.conversations.single.counterpartName, 'Mehmet K.');
    expect(repo.conversations.single.topic, 'Döngüler');
    expect(repo.unreadCount, 1);

    final page = await repo.fetchMessages(conversationId);
    // Oldest first for display.
    expect(page.items.map((m) => m.id), ['m1', 'm2']);

    final sent = await repo.send(conversationId, '  Saat 14 uygun  ');
    expect(sent.body, 'Saat 14 uygun');
    expect(repo.conversations.single.lastMessage!.body, 'Saat 14 uygun');

    await repo.markRead(conversationId);
    expect(repo.unreadCount, 0);
    expect(server.calls, contains('POST /conversations/$conversationId/read'));
  });

  testWidgets('chat list opens a chat where messages can be sent', (
    tester,
  ) async {
    final server = ChatServer();
    final repo = RemoteMessagesRepository(api: server.api, userId: me);
    addTearDown(repo.dispose);
    await tester.pumpWidget(
      MaterialApp(home: ConversationsScreen(repository: repo)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mehmet K.'), findsOneWidget);
    expect(find.text('Sen: Tamam, Espressolab olur mu?'), findsOneWidget);
    expect(find.text('1'), findsOneWidget); // unread badge

    await tester.tap(find.text('Mehmet K.'));
    await tester.pumpAndSettle();
    expect(find.byType(ChatScreen), findsOneWidget);
    expect(find.text('Merhaba, yarın görüşürüz'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('chat-input')),
      'Görüşürüz',
    );
    await tester.tap(find.byKey(const ValueKey('chat-send')));
    await tester.pumpAndSettle();
    expect(find.text('Görüşürüz'), findsOneWidget);
    expect(server.messages.last['body'], 'Görüşürüz');

    // Leave the chat so its polling timer is cancelled.
    await tester.tap(find.byTooltip('Geri'));
    await tester.pumpAndSettle();
    expect(repo.unreadCount, 0);
  });
}
