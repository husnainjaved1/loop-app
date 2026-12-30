import 'dart:async';

import '../../auth/domain/app_user.dart';
import '../domain/chat_models.dart';
import 'chat_repository.dart';

/// DEMO MODE chat — local state, demo users ke saath 2 chats pehle se
/// hain. Message bhejne par 1.5 second baad canned Roman Urdu reply
/// aata hai taake demo zinda lage. Kuch backend par nahi jata.
class DemoChatRepository implements ChatRepository {
  static const _creator = AppUser(
    uid: 'demo-creator',
    email: '',
    username: 'loop_creator',
    displayName: 'Loop Creator',
  );
  static const _foodie = AppUser(
    uid: 'demo-foodie',
    email: '',
    username: 'foodie_pk',
    displayName: 'Foodie PK',
  );

  final Map<String, AppUser> _others = {
    'demo-chat-1': _creator,
    'demo-chat-2': _foodie,
  };

  final Map<String, List<ChatMessage>> _messages = {
    'demo-chat-1': [
      ChatMessage(
        id: 'demo-m1',
        chatId: 'demo-chat-1',
        senderId: 'demo-creator',
        body: 'Assalam o Alaikum! Loop app kaisi lag rahi hai?',
        seen: true,
        createdAt: DateTime.now().subtract(const Duration(hours: 2)),
      ),
      ChatMessage(
        id: 'demo-m2',
        chatId: 'demo-chat-1',
        senderId: 'demo-user',
        body: 'Wa Alaikum Assalam! Bohat achi ban rahi hai.',
        seen: true,
        createdAt: DateTime.now().subtract(const Duration(hours: 1)),
      ),
      ChatMessage(
        id: 'demo-m3',
        chatId: 'demo-chat-1',
        senderId: 'demo-creator',
        body: 'Demo chat hai ye — asal messages Supabase par jayenge.',
        createdAt: DateTime.now().subtract(const Duration(minutes: 20)),
      ),
    ],
    'demo-chat-2': [
      ChatMessage(
        id: 'demo-m4',
        chatId: 'demo-chat-2',
        senderId: 'demo-foodie',
        body: 'Aaj ki demo video dekhi tum ne?',
        seen: true,
        createdAt: DateTime.now().subtract(const Duration(days: 1)),
      ),
    ],
  };

  final _controller = StreamController<ChatMessage>.broadcast();
  int _seq = 100;
  int _replyIndex = 0;

  static const _replies = [
    'Demo reply hai yar, asal chat Supabase connect honay par chalegi.',
    'Theek hai, samajh gaya!',
    'Haha sahi hai, aur batao kya scene hai?',
    'Loop par pehli video kab dal rahe ho?',
  ];

  ChatSummary _summary(String chatId, String userId) {
    final messages = _messages[chatId] ?? const <ChatMessage>[];
    final last = messages.isEmpty ? null : messages.last;
    return ChatSummary(
      id: chatId,
      otherUser: _others[chatId]!,
      lastMessage: last?.body,
      updatedAt: last?.createdAt,
      unreadCount: messages
          .where((m) => m.senderId != userId && !m.seen)
          .length,
    );
  }

  @override
  Future<List<ChatSummary>> fetchChats(String userId) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final chats = _others.keys.map((id) => _summary(id, userId)).toList()
      ..sort(
        (a, b) => (b.updatedAt ?? DateTime(0)).compareTo(
          a.updatedAt ?? DateTime(0),
        ),
      );
    return chats;
  }

  @override
  Future<ChatSummary> openChat({
    required AppUser me,
    required AppUser other,
  }) async {
    for (final entry in _others.entries) {
      if (entry.value.uid == other.uid) return _summary(entry.key, me.uid);
    }
    final chatId = 'demo-chat-${_seq++}';
    _others[chatId] = other;
    _messages[chatId] = [];
    return _summary(chatId, me.uid);
  }

  @override
  Future<List<ChatMessage>> fetchMessages(
    String chatId, {
    int limit = 100,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final all = _messages[chatId] ?? const <ChatMessage>[];
    return all.length <= limit ? [...all] : all.sublist(all.length - limit);
  }

  @override
  Future<ChatMessage> sendMessage({
    required String chatId,
    required String senderId,
    required String body,
  }) async {
    final message = ChatMessage(
      id: 'demo-m${_seq++}',
      chatId: chatId,
      senderId: senderId,
      body: body.trim(),
      createdAt: DateTime.now(),
    );
    (_messages[chatId] ??= []).add(message);
    _scheduleReply(chatId, senderId);
    return message;
  }

  void _scheduleReply(String chatId, String myId) {
    final other = _others[chatId];
    if (other == null) return;
    Timer(const Duration(milliseconds: 1500), () {
      // Pehle mere messages seen, phir reply — seen tick bhi nazar aaye.
      for (var i = 0; i < (_messages[chatId]?.length ?? 0); i++) {
        final m = _messages[chatId]![i];
        if (m.senderId == myId && !m.seen) {
          _messages[chatId]![i] = m.copyWith(seen: true);
          _controller.add(_messages[chatId]![i]);
        }
      }
      final reply = ChatMessage(
        id: 'demo-m${_seq++}',
        chatId: chatId,
        senderId: other.uid,
        body: _replies[_replyIndex++ % _replies.length],
        createdAt: DateTime.now(),
      );
      (_messages[chatId] ??= []).add(reply);
      _controller.add(reply);
    });
  }

  @override
  Future<void> markSeen({
    required String chatId,
    required String userId,
  }) async {
    final list = _messages[chatId];
    if (list == null) return;
    for (var i = 0; i < list.length; i++) {
      if (list[i].senderId != userId && !list[i].seen) {
        list[i] = list[i].copyWith(seen: true);
      }
    }
  }

  @override
  Future<int> unreadMessageCount(String userId) async {
    var count = 0;
    for (final list in _messages.values) {
      count += list.where((m) => m.senderId != userId && !m.seen).length;
    }
    return count;
  }

  @override
  Stream<ChatMessage> watchMessages(String chatId) =>
      _controller.stream.where((m) => m.chatId == chatId);
}
