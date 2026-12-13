import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/paginated.dart';
import '../../../core/utils/json.dart';
import '../../auth/data/app_user.dart';

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.body,
    required this.isRead,
    this.attachment,
    this.createdAt,
  });

  final int id;
  final int conversationId;
  final int senderId;
  final String body;
  final String? attachment;
  final bool isRead;
  final DateTime? createdAt;

  factory ChatMessage.fromJson(JsonMap json) => ChatMessage(
        id: json['id'] as int,
        conversationId: json['conversation'] as int,
        senderId: json['sender'] as int,
        body: json['body'] as String? ?? '',
        attachment: json['attachment'] as String?,
        isRead: json['is_read'] as bool? ?? false,
        createdAt: dateFromJson(json['created_at']),
      );
}

class Conversation {
  const Conversation({
    required this.id,
    required this.subject,
    required this.participants,
    required this.unreadCount,
    this.lastMessage,
    this.updatedAt,
  });

  final int id;
  final String subject;
  final List<PublicUser> participants;
  final ChatMessage? lastMessage;
  final int unreadCount;
  final DateTime? updatedAt;

  PublicUser otherParticipant(int myId) =>
      participants.firstWhere((p) => p.id != myId, orElse: () => participants.first);

  factory Conversation.fromJson(JsonMap json) => Conversation(
        id: json['id'] as int,
        subject: json['subject'] as String? ?? '',
        participants: (json['participants'] as List).cast<JsonMap>().map(PublicUser.fromJson).toList(),
        lastMessage: json['last_message'] == null ? null : ChatMessage.fromJson(json['last_message'] as JsonMap),
        unreadCount: json['unread_count'] as int? ?? 0,
        updatedAt: dateFromJson(json['updated_at']),
      );
}

class ChatRepository {
  ChatRepository(this._dio);

  final Dio _dio;

  Future<List<Conversation>> conversations() => guardApi(() async {
        final response = await _dio.get<Object>('chat/conversations/', queryParameters: {'page_size': 50});
        return Paginated.fromJson(response.data, Conversation.fromJson).results;
      });

  Future<Conversation> conversation(int id) => guardApi(() async {
        final response = await _dio.get<JsonMap>('chat/conversations/$id/');
        return Conversation.fromJson(response.data!);
      });

  Future<Conversation> start(int participantId, {String subject = ''}) => guardApi(() async {
        final response = await _dio.post<JsonMap>(
          'chat/conversations/',
          data: {'participant': participantId, 'subject': subject},
        );
        return Conversation.fromJson(response.data!);
      });

  /// Newest first.
  Future<List<ChatMessage>> messages(int conversationId) => guardApi(() async {
        final response = await _dio.get<Object>(
          'chat/conversations/$conversationId/messages/',
          queryParameters: {'page_size': 100},
        );
        return Paginated.fromJson(response.data, ChatMessage.fromJson).results;
      });

  Future<ChatMessage> send(int conversationId, {String body = '', XFile? image}) => guardApi(() async {
        final data = FormData.fromMap({
          'body': body,
          if (image != null) 'attachment': MultipartFile.fromBytes(await image.readAsBytes(), filename: image.name),
        });
        final response = await _dio.post<JsonMap>('chat/conversations/$conversationId/messages/', data: data);
        return ChatMessage.fromJson(response.data!);
      });

  Future<void> markRead(int conversationId) =>
      guardApi(() => _dio.post<void>('chat/conversations/$conversationId/read/'));
}

final chatRepositoryProvider = Provider<ChatRepository>((ref) => ChatRepository(ref.watch(dioProvider)));
