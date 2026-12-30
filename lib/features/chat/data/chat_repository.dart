import '../../auth/domain/app_user.dart';
import '../domain/chat_models.dart';

/// Week 4 DM contract. Two implementations: Supabase (asal, realtime
/// subscription ke saath) + Demo (keys na hon to local + auto reply).
abstract class ChatRepository {
  /// Meri saari 1-1 chats, taaza pehle.
  Future<List<ChatSummary>> fetchChats(String userId);

  /// Doosray user ke saath maujooda chat dhoondo, na ho to banao.
  /// Duplicate chat na bane is liye pehle dono members wali chat check hoti hai.
  Future<ChatSummary> openChat({
    required AppUser me,
    required AppUser other,
  });

  /// Chat ke aakhri [limit] messages, purane se naye ki tartib mein.
  Future<List<ChatMessage>> fetchMessages(String chatId, {int limit = 100});

  /// Message bhejo + chats.last_message update karo.
  Future<ChatMessage> sendMessage({
    required String chatId,
    required String senderId,
    required String body,
  });

  /// Doosray ke bheje hue messages seen kar do (chat khulne par).
  Future<void> markSeen({required String chatId, required String userId});

  /// Inbox badge ke liye kul unread messages.
  Future<int> unreadMessageCount(String userId);

  /// Naye messages + seen updates realtime. UI id se upsert karti hai.
  Stream<ChatMessage> watchMessages(String chatId);
}
