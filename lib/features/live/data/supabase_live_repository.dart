import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/domain/app_user.dart';
import '../domain/live_models.dart';
import 'live_repository.dart';

/// Real backend: Supabase `live_rooms` / `live_chat_messages` (RLS:
/// public read, host apni room control karta hai, chat apne naam se).
/// LiveKit token Edge Function `livekit-token` se aata hai — API
/// secret sirf wahan env mein hai, app mein kabhi nahi.
/// Realtime ke liye `live_chat_messages` supabase_realtime publication
/// mein hona chahiye (schema.sql ka Week 5 hissa).
class SupabaseLiveRepository implements LiveRepository {
  SupabaseLiveRepository([SupabaseClient? client])
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  static const _roomSelect =
      '*, profiles!live_rooms_host_id_fkey'
      '(username, display_name, photo_url)';
  static const _chatSelect =
      '*, profiles!live_chat_messages_user_id_fkey(username)';

  @override
  Future<List<LiveRoomInfo>> fetchLiveRooms() async {
    final rows = await _client
        .from('live_rooms')
        .select(_roomSelect)
        .eq('status', 'live')
        .order('started_at', ascending: false)
        .limit(50);
    return rows.map(LiveRoomInfo.fromRow).toList();
  }

  @override
  Future<LiveRoomInfo> createRoom({
    required AppUser host,
    required String title,
  }) async {
    final row = await _client
        .from('live_rooms')
        .insert({'host_id': host.uid, 'title': title.trim()})
        .select(_roomSelect)
        .single();
    return LiveRoomInfo.fromRow(row);
  }

  @override
  Future<void> endRoom(String roomId) async {
    await _client
        .from('live_rooms')
        .update({
          'status': 'ended',
          'ended_at': DateTime.now().toUtc().toIso8601String(),
          'viewer_count': 0,
        })
        .eq('id', roomId);
  }

  @override
  Future<String> fetchToken({
    required String roomName,
    required String role,
  }) async {
    // Edge Function Authorization header se user verify karke token
    // banata hai; session JWT supabase_flutter khud bhejta hai.
    final response = await _client.functions.invoke(
      'livekit-token',
      body: {'room': roomName, 'role': role},
    );
    final data = response.data;
    if (data is Map && data['token'] is String) {
      return data['token'] as String;
    }
    throw Exception('Live token nahi mila. Thodi der baad try karo.');
  }

  @override
  Future<void> adjustViewerCount(String roomId, int delta) async {
    // RPC (security definer) kyun ke live_rooms update RLS sirf host ko
    // deti hai. RPC live na ho to best effort: chup chaap ignore.
    try {
      await _client.rpc(
        'adjust_viewer_count',
        params: {'p_room': roomId, 'p_delta': delta},
      );
    } catch (_) {}
  }

  @override
  Future<List<LiveChatMessage>> fetchChat(String roomId) async {
    final rows = await _client
        .from('live_chat_messages')
        .select(_chatSelect)
        .eq('room_id', roomId)
        .order('created_at', ascending: false)
        .limit(100);
    return rows.map(LiveChatMessage.fromRow).toList().reversed.toList();
  }

  @override
  Future<LiveChatMessage> sendChat({
    required String roomId,
    required AppUser me,
    required String body,
  }) async {
    final row = await _client
        .from('live_chat_messages')
        .insert({'room_id': roomId, 'user_id': me.uid, 'body': body.trim()})
        .select(_chatSelect)
        .single();
    return LiveChatMessage.fromRow(row);
  }

  @override
  Stream<LiveChatMessage> watchChat(String roomId) {
    late StreamController<LiveChatMessage> controller;
    RealtimeChannel? channel;
    controller = StreamController<LiveChatMessage>(
      onListen: () {
        channel = _client
            .channel('live-chat-$roomId')
            .onPostgresChanges(
              event: PostgresChangeEvent.insert,
              schema: 'public',
              table: 'live_chat_messages',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'room_id',
                value: roomId,
              ),
              callback: (payload) async {
                if (controller.isClosed || payload.newRecord.isEmpty) {
                  return;
                }
                var message = LiveChatMessage.fromRow(payload.newRecord);
                // Realtime row mein profile join nahi hota; username
                // alag se le lo (fail ho to bina naam ke dikha do).
                if (message.username == null) {
                  try {
                    final profile = await _client
                        .from('profiles')
                        .select('username')
                        .eq('id', message.userId)
                        .maybeSingle();
                    message = LiveChatMessage(
                      id: message.id,
                      roomId: message.roomId,
                      userId: message.userId,
                      body: message.body,
                      username: profile?['username'] as String?,
                      createdAt: message.createdAt,
                    );
                  } catch (_) {}
                }
                if (!controller.isClosed) controller.add(message);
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
