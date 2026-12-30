import '../../auth/domain/app_user.dart';
import '../domain/live_models.dart';

/// Week 5 LIVE contract. Do implementations: Supabase (asal) + Demo.
/// LiveKit token hamesha server (Supabase Edge Function) se aata hai —
/// API secret app mein kabhi nahi hota.
abstract class LiveRepository {
  /// Chal rahi live rooms (status = live), nayi pehle.
  Future<List<LiveRoomInfo>> fetchLiveRooms();

  /// Host ke liye live_rooms row banao.
  Future<LiveRoomInfo> createRoom({
    required AppUser host,
    required String title,
  });

  /// Live khatam: status = ended, ended_at set.
  Future<void> endRoom(String roomId);

  /// LiveKit join token. role: 'host' (publish) | 'viewer' (sirf dekho).
  Future<String> fetchToken({required String roomName, required String role});

  /// Viewer count +1/-1 (best effort; fail ho to live nahi rukti).
  Future<void> adjustViewerCount(String roomId, int delta);

  Future<List<LiveChatMessage>> fetchChat(String roomId);

  Future<LiveChatMessage> sendChat({
    required String roomId,
    required AppUser me,
    required String body,
  });

  /// Naye live chat messages realtime.
  Stream<LiveChatMessage> watchChat(String roomId);
}
