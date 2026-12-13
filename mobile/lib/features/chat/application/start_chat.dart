import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/feedback.dart';
import '../data/chat_repository.dart';
import 'chat_controllers.dart';

/// Opens (or creates) the conversation with [userId] and navigates to it.
Future<void> openChatWith(BuildContext context, WidgetRef ref, int userId, {String subject = ''}) async {
  try {
    final conversation = await ref.read(chatRepositoryProvider).start(userId, subject: subject);
    ref.invalidate(conversationsProvider);
    if (context.mounted) context.push('/chats/${conversation.id}');
  } catch (error) {
    if (context.mounted) showMessage(context, error.toString(), error: true);
  }
}
