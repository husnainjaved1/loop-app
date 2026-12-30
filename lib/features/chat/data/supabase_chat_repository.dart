import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/domain/app_user.dart';
import '../domain/chat_models.dart';
import 'chat_repository.dart';

/// Real backend: Supabase `chats` / `chat_members` / `messages`
/// (RLS: sirf members parh/bhej sakte hain, receiver seen flip karta hai).
/// Realtime ke liye `messages` supabase_realtime publication mein hai
/// (schema.sql ka aakhri hissa) aur replica identity full hai taake
/// seen update ka poora row mile.
class SupabaseChatRepository implements ChatRepository {
  SupabaseChatRepository([SupabaseClient? client])
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  @override
  Future<List<ChatSummary>> fetchChats(String userId) async {
    final mine = await _client
        .from('chat_members')
        .select('chat_id')
        .eq('user_id', userId);
    final chatIds = mine.map((r) => r['chat_id'] as String).toList();
    if (chatIds.isEmpty) return const [];

    final chatRows = await _client
        .from('chats')
        .select()
        .inFilter('id', chatIds)
        .order('updated_at', ascending: false);

    // Har chat ka doosra member + us ki profile.
    final memberRows = await _client
        .from('chat_members')
        .select(
          'chat_id, profiles!chat_members_user_id_fkey'
          '(id, username, display_name, photo_url, bio, '
          'followers_count, following_count, likes_count)',
        )
        .inFilter('chat_id', chatIds)
        .neq('user_id', userId);
    final otherByChat = <String, AppUser>{};
    for (final row in memberRows) {
      final profile = row['profiles'] as Map<String, dynamic>?;
      if (profile != null) {
        otherByChat[row['chat_id'] as String] = AppUser.fromProfileRow(
          '',
          profile,
        );
      }
    }

    // Unread messages per chat.
    final unreadRows = await _client
        .from('messages')
        .select('chat_id')
        .inFilter('chat_id', chatIds)
        .neq('sender_id', userId)
        .eq('seen', false)
        .limit(500);
    final unreadByChat = <String, int>{};
    for (final row in unreadRows) {
      final id = row['chat_id'] as String;
      unreadByChat[id] = (unreadByChat[id] ?? 0) + 1;
    }

    return [
      for (final row in chatRows)
        if (otherByChat[row['id']] != null)
          ChatSummary(
            id: row['id'] as String,
            otherUser: otherByChat[row['id']]!,
            lastMessage: row['last_message'] as String?,
            updatedAt: DateTime.tryParse(
              (row['updated_at'] as String?) ?? '',
            ),
            unreadCount: unreadByChat[row['id']] ?? 0,
          ),
    ];
  }

  @override
  Future<ChatSummary> openChat({
    required AppUser me,
    required AppUser other,
  }) async {
    // Pehle maujooda 1-1 chat dhoondo taake duplicate na bane.
    final mine = await _client
        .from('chat_members')
        .select('chat_id')
        .eq('user_id', me.uid);
    final myChatIds = mine.map((r) => r['chat_id'] as String).toList();
    if (myChatIds.isNotEmpty) {
      final shared = await _client
          .from('chat_members')
          .select('chat_id')
          .eq('user_id', other.uid)
          .inFilter('chat_id', myChatIds)
          .limit(1);
      if (shared.isNotEmpty) {
        final chatId = shared.first['chat_id'] as String;
        final chat = await _client
            .from('chats')
            .select()
            .eq('id', chatId)
            .maybeSingle();
        return ChatSummary(
          id: chatId,
          otherUser: other,
          lastMessage: chat?['last_message'] as String?,
          updatedAt: DateTime.tryParse(
            (chat?['updated_at'] as String?) ?? '',
          ),
        );
      }
    }

    final chat = await _client
        .from('chats')
        .insert({'created_by': me.uid})
        .select()
        .single();
    final chatId = chat['id'] as String;
    await _client.from('chat_members').insert([
      {'chat_id': chatId, 'user_id': me.uid},
      {'chat_id': chatId, 'user_id': other.uid},
    ]);
    return ChatSummary(id: chatId, otherUser: other);
  }

  @override
  Future<List<ChatMessage>> fetchMessages(
    String chatId, {
    int limit = 100,
  }) async {
    final rows = await _client
        .from('messages')
        .select()
        .eq('chat_id', chatId)
        .order('created_at', ascending: false)
        .limit(limit);
    return rows.map(ChatMessage.fromRow).toList().reversed.toList();
  }

  @override
  Future<ChatMessage> sendMessage({
    required String chatId,
    required String senderId,
    required String body,
  }) async {
    final text = body.trim();
    final row = await _client
        .from('messages')
        .insert({'chat_id': chatId, 'sender_id': senderId, 'body': text})
        .select()
        .single();
    // Inbox list ke liye last_message (fail ho to message phir bhi gaya).
    try {
      await _client
          .from('chats')
          .update({'last_message': text})
          .eq('id', chatId);
    } catch (_) {}
    return ChatMessage.fromRow(row);
  }

  @override
  Future<void> markSeen({
    required String chatId,
    required String userId,
  }) async {
    await _client
        .from('messages')
        .update({'seen': true})
        .eq('chat_id', chatId)
        .neq('sender_id', userId)
        .eq('seen', false);
  }

  @override
  Future<int> unreadMessageCount(String userId) async {
    // RLS ki wajah se sirf meri chats ke messages milte hain.
    final rows = await _client
        .from('messages')
        .select('id')
        .neq('sender_id', userId)
        .eq('seen', false)
        .limit(100);
    return rows.length;
  }

  @override
  Stream<ChatMessage> watchMessages(String chatId) {
    late StreamController<ChatMessage> controller;
    RealtimeChannel? channel;
    controller = StreamController<ChatMessage>(
      onListen: () {
        channel = _client
            .channel('chat-$chatId')
            .onPostgresChanges(
              event: PostgresChangeEvent.insert,
              schema: 'public',
              table: 'messages',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'chat_id',
                value: chatId,
              ),
              callback: (payload) {
                if (!controller.isClosed &&
                    payload.newRecord.isNotEmpty) {
                  controller.add(ChatMessage.fromRow(payload.newRecord));
                }
              },
            )
            .onPostgresChanges(
              event: PostgresChangeEvent.update,
              schema: 'public',
              table: 'messages',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'chat_id',
                value: chatId,
              ),
              callback: (payload) {
                // Seen tick ke liye update bhi bhejo (replica identity
                // full hai, is liye poora row milta hai).
                if (!controller.isClosed &&
                    payload.newRecord['body'] != null) {
                  controller.add(ChatMessage.fromRow(payload.newRecord));
                }
              },
            )
            .subscribe();
      },
      onCancel: () async {
        final ch = channel;
        if (ch != null) await _client.removeChannel(ch);
      },
    );
    return controller.stream;
  }
}
