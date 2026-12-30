import '../../auth/domain/app_user.dart';

/// Week 4 DM models: `chats` + `chat_members` + `messages` tables.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.chatId,
    required this.senderId,
    required this.body,
    this.seen = false,
    this.createdAt,
  });

  final String id;
  final String chatId;
  final String senderId;
  final String body;
  final bool seen;
  final DateTime? createdAt;

  ChatMessage copyWith({bool? seen}) => ChatMessage(
    id: id,
    chatId: chatId,
    senderId: senderId,
    body: body,
    seen: seen ?? this.seen,
    createdAt: createdAt,
  );

  factory ChatMessage.fromRow(Map<String, dynamic> row) => ChatMessage(
    id: row['id'] as String,
    chatId: row['chat_id'] as String,
    senderId: row['sender_id'] as String,
    body: (row['body'] as String?) ?? '',
    seen: (row['seen'] as bool?) ?? false,
    createdAt: DateTime.tryParse((row['created_at'] as String?) ?? ''),
  );
}

/// Inbox messages list ki ek row: chat + doosra user + unread count.
class ChatSummary {
  const ChatSummary({
    required this.id,
    required this.otherUser,
    this.lastMessage,
    this.updatedAt,
    this.unreadCount = 0,
  });

  final String id;
  final AppUser otherUser;
  final String? lastMessage;
  final DateTime? updatedAt;
  final int unreadCount;

  ChatSummary copyWith({String? lastMessage, DateTime? updatedAt, int? unreadCount}) =>
      ChatSummary(
        id: id,
        otherUser: otherUser,
        lastMessage: lastMessage ?? this.lastMessage,
        updatedAt: updatedAt ?? this.updatedAt,
        unreadCount: unreadCount ?? this.unreadCount,
      );
}
