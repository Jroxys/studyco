import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// StudyCo Asistanı (ai-service) base URL. Override with
/// `--dart-define=AI_BASE_URL=http://host:8000`.
/// The Android emulator reaches the host machine through 10.0.2.2.
String defaultAssistantBaseUrl() {
  const configured = String.fromEnvironment('AI_BASE_URL');
  if (configured.isNotEmpty) return configured;
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return 'http://10.0.2.2:8000';
  }
  return 'http://127.0.0.1:8000';
}

class AssistantFailure implements Exception {
  const AssistantFailure(this.message);
  final String message;
  @override
  String toString() => 'AssistantFailure($message)';
}

/// A tappable box: a question or a whole topic.
class AssistantOption {
  const AssistantOption({
    required this.type,
    required this.id,
    required this.title,
  });
  final String type; // 'question' | 'category'
  final String id;
  final String title;

  bool get isCategory => type == 'category';

  factory AssistantOption.fromJson(Map<String, dynamic> json) =>
      AssistantOption(
        type: json['type'] as String? ?? 'question',
        id: json['id'] as String,
        title: json['title'] as String,
      );
}

/// "Go to that screen" button attached to an answer.
class AssistantAction {
  const AssistantAction({
    required this.screen,
    required this.screenTitle,
    required this.label,
  });
  final String screen;
  final String screenTitle;
  final String label;
}

/// One assistant turn: text, an optional screen button and option boxes.
class AssistantReply {
  const AssistantReply({
    required this.type,
    required this.text,
    this.action,
    this.optionsTitle,
    this.options = const [],
  });
  final String type;
  final String text;
  final AssistantAction? action;
  final String? optionsTitle;
  final List<AssistantOption> options;

  factory AssistantReply.fromChat(Map<String, dynamic> json) {
    final action = json['action'];
    return AssistantReply(
      type: json['type'] as String? ?? 'answer',
      text: json['reply'] as String? ?? '',
      action:
          action is Map<String, dynamic>
              ? AssistantAction(
                screen: action['screen'] as String,
                screenTitle: action['screen_title'] as String? ?? '',
                label: action['label'] as String? ?? 'Ekrana git',
              )
              : null,
      optionsTitle: json['suggestions_title'] as String?,
      options: [
        for (final item in json['suggestions'] as List? ?? const [])
          AssistantOption.fromJson(item as Map<String, dynamic>),
      ],
    );
  }

  /// `GET /faq`: welcome text and the main topics.
  factory AssistantReply.fromMenu(Map<String, dynamic> json) => AssistantReply(
    type: 'menu',
    text: json['welcome'] as String? ?? '',
    options: [
      for (final item in json['categories'] as List? ?? const [])
        AssistantOption(
          type: 'category',
          id: (item as Map<String, dynamic>)['id'] as String,
          title: item['title'] as String,
        ),
    ],
  );

  /// `GET /faq/categories/{id}`: intro and the topic's questions.
  factory AssistantReply.fromCategory(Map<String, dynamic> json) =>
      AssistantReply(
        type: 'category',
        text: json['intro'] as String? ?? json['title'] as String? ?? '',
        options: [
          for (final item in json['questions'] as List? ?? const [])
            AssistantOption.fromJson(item as Map<String, dynamic>),
        ],
      );
}

/// Talks to the rule-based help service. It needs no sign-in and keeps no
/// personal data; `session_id` is a random string for this chat only.
class AssistantClient {
  AssistantClient({
    String? baseUrl,
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 10),
  }) : baseUrl = baseUrl ?? defaultAssistantBaseUrl(),
       _http = httpClient ?? http.Client();

  final String baseUrl;
  final Duration timeout;
  final http.Client _http;

  static String newSessionId() {
    const chars =
        'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = Random.secure();
    return List.generate(24, (_) => chars[random.nextInt(chars.length)]).join();
  }

  Future<AssistantReply> menu() async =>
      AssistantReply.fromMenu(await _send('GET', '/faq'));

  Future<AssistantReply> category(String id) async =>
      AssistantReply.fromCategory(
        await _send('GET', '/faq/categories/${Uri.encodeComponent(id)}'),
      );

  Future<AssistantReply> question(String id) async => AssistantReply.fromChat(
    await _send('GET', '/faq/questions/${Uri.encodeComponent(id)}'),
  );

  Future<AssistantReply> chat(String message, {String? sessionId}) async =>
      AssistantReply.fromChat(
        await _send('POST', '/chat', {
          'message': message,
          if (sessionId != null) 'session_id': sessionId,
        }),
      );

  Future<AssistantReply> open(AssistantOption option) =>
      option.isCategory ? category(option.id) : question(option.id);

  Future<Map<String, dynamic>> _send(
    String method,
    String path, [
    Object? body,
  ]) async {
    final uri = Uri.parse('$baseUrl$path');
    final http.Response response;
    try {
      response = await (method == 'POST'
              ? _http.post(
                uri,
                headers: {'content-type': 'application/json'},
                body: jsonEncode(body),
              )
              : _http.get(uri))
          .timeout(timeout);
    } on TimeoutException {
      throw const AssistantFailure('Asistan zamanında yanıt vermedi.');
    } catch (_) {
      throw const AssistantFailure(
        'Asistana ulaşılamadı. Asistan servisi çalışıyor mu?',
      );
    }
    if (response.statusCode == 404) {
      throw const AssistantFailure('Bu konu artık mevcut değil.');
    }
    if (response.statusCode == 422) {
      throw const AssistantFailure('Mesaj çok uzun. Daha kısa yazmayı dene.');
    }
    if (response.statusCode >= 400) {
      throw const AssistantFailure('Asistan şu an cevap veremiyor.');
    }
    try {
      return jsonDecode(utf8.decode(response.bodyBytes))
          as Map<String, dynamic>;
    } catch (_) {
      throw const AssistantFailure('Asistanın cevabı okunamadı.');
    }
  }

  void close() => _http.close();
}
