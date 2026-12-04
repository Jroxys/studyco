import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:studyco_mobile/features/assistant/data/assistant_client.dart';
import 'package:studyco_mobile/features/assistant/screens/assistant_screen.dart';

/// Minimal ai-service: one topic, one question with a screen action.
class AssistantServer {
  final List<String> calls = [];
  final List<Map<String, dynamic>> chats = [];
  bool online = true;

  http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  static const answer = {
    'type': 'answer',
    'reply': 'Programım ekranında "Ders ekle"ye dokun.',
    'question_id': 'ilan_nasil_acilir',
    'category_id': 'ilan_acmak',
    'action': {
      'screen': 'schedule',
      'screen_title': 'Programım',
      'label': "Programım'a git",
    },
    'suggestions_title': 'Bunlar da işine yarayabilir:',
    'suggestions': [
      {
        'type': 'question',
        'id': 'ilan_ucreti',
        'title': 'Kaç token isteyebilirim?',
      },
    ],
  };

  late final AssistantClient client = AssistantClient(
    baseUrl: 'http://ai.test',
    httpClient: MockClient((request) async {
      final key = '${request.method} ${request.url.path}';
      calls.add(key);
      if (!online) throw http.ClientException('offline');
      switch (key) {
        case 'GET /faq':
          return _json({
            'welcome': 'Merhaba! Ben StudyCo Asistanı.',
            'categories': [
              {
                'id': 'ilan_acmak',
                'title': 'Ders Vermek için İlan Açmak',
                'question_count': 1,
              },
            ],
          });
        case 'GET /faq/categories/ilan_acmak':
          return _json({
            'id': 'ilan_acmak',
            'title': 'Ders Vermek için İlan Açmak',
            'intro': 'Ders vermekle ilgili sorular:',
            'questions': [
              {
                'type': 'question',
                'id': 'ilan_nasil_acilir',
                'title': 'İlan nasıl açılır?',
              },
            ],
          });
        case 'GET /faq/questions/ilan_nasil_acilir':
          return _json(answer);
        case 'POST /chat':
          chats.add(jsonDecode(request.body) as Map<String, dynamic>);
          return _json(answer);
      }
      return _json({'detail': 'yok'}, 404);
    }),
  );
}

Future<AssistantServer> open(
  WidgetTester tester, {
  List<String>? opened,
  bool online = true,
}) async {
  final server = AssistantServer()..online = online;
  await tester.pumpWidget(
    MaterialApp(
      home: AssistantScreen(
        client: server.client,
        openableScreens: const {'schedule'},
        onOpenScreen: opened?.add,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return server;
}

void main() {
  test('replies map menu, topic and answer payloads', () async {
    final client = AssistantServer().client;
    final menu = await client.menu();
    expect(menu.text, contains('StudyCo Asistanı'));
    expect(menu.options.single.isCategory, isTrue);
    final topic = await client.open(menu.options.single);
    expect(topic.options.single.id, 'ilan_nasil_acilir');
    final answer = await client.open(topic.options.single);
    expect(answer.action!.screen, 'schedule');
    expect(answer.options.single.title, 'Kaç token isteyebilirim?');
    await expectLater(
      client.question('missing'),
      throwsA(isA<AssistantFailure>()),
    );
  });

  testWidgets('topics, questions and the screen button work', (tester) async {
    final opened = <String>[];
    final server = await open(tester, opened: opened);
    expect(find.text('Merhaba! Ben StudyCo Asistanı.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('assistant-option-ilan_acmak')));
    await tester.pumpAndSettle();
    expect(find.text('Ders vermekle ilgili sorular:'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('assistant-option-ilan_nasil_acilir')),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Programım ekranında "Ders ekle"ye dokun.'),
      findsOneWidget,
    );
    expect(find.text('İlan nasıl açılır?'), findsWidgets); // user's bubble

    await tester.tap(find.byKey(const ValueKey('assistant-action-schedule')));
    expect(opened, ['schedule']);
    expect(server.calls, contains('GET /faq/questions/ilan_nasil_acilir'));
  });

  testWidgets('typed questions go to /chat with a session id', (tester) async {
    final server = await open(tester);
    await tester.enterText(
      find.byKey(const ValueKey('assistant-input')),
      '  ilan nasıl açarım  ',
    );
    await tester.tap(find.byKey(const ValueKey('assistant-send')));
    await tester.pumpAndSettle();
    expect(server.chats.single['message'], 'ilan nasıl açarım');
    expect(server.chats.single['session_id'], matches(r'^[A-Za-z0-9]{24}$'));
    expect(find.text('ilan nasıl açarım'), findsOneWidget);
    expect(
      find.text('Programım ekranında "Ders ekle"ye dokun.'),
      findsOneWidget,
    );
  });

  testWidgets('unknown screens hide the button', (tester) async {
    final server = AssistantServer();
    await tester.pumpWidget(
      MaterialApp(
        home: AssistantScreen(client: server.client, onOpenScreen: (_) {}),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('assistant-input')),
      'ilan',
    );
    await tester.tap(find.byKey(const ValueKey('assistant-send')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('assistant-action-schedule')),
      findsNothing,
    );
  });

  testWidgets('offline service shows an error with retry', (tester) async {
    final server = await open(tester, online: false);
    expect(find.byKey(const ValueKey('assistant-error')), findsOneWidget);
    expect(find.textContaining('Asistana ulaşılamadı'), findsOneWidget);

    server.online = true;
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('assistant-error')), findsNothing);
    expect(find.text('Merhaba! Ben StudyCo Asistanı.'), findsOneWidget);
  });
}
