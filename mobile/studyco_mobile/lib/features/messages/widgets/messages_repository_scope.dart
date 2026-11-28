import 'package:flutter/widgets.dart';

import '../domain/messages_repository.dart';

/// Above the Navigator so Home, requests and chats share one source.
class MessagesRepositoryScope extends InheritedNotifier<MessagesRepository> {
  const MessagesRepositoryScope({
    super.key,
    required MessagesRepository? repository,
    required super.child,
  }) : super(notifier: repository);

  static MessagesRepository? maybeOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<MessagesRepositoryScope>()
          ?.notifier;
}
