/// Week 5 LIVE models (Supabase `live_rooms` / `live_chat_messages`,
/// host profile joined for username/photo).
class LiveRoomInfo {
  const LiveRoomInfo({
    required this.id,
    required this.hostId,
    this.title = '',
    this.status = 'live',
    this.viewerCount = 0,
    this.hostUsername,
    this.hostDisplayName = '',
    this.hostPhotoUrl,
    this.startedAt,
  });

  final String id;
  final String hostId;
  final String title;

  /// live | ended
  final String status;
  final int viewerCount;
  final String? hostUsername;
  final String hostDisplayName;
  final String? hostPhotoUrl;
  final DateTime? startedAt;

  bool get isLive => status == 'live';

  /// LiveKit room ka naam = live_rooms.id (unique, guess nahi hota).
  String get livekitRoomName => id;

  LiveRoomInfo copyWith({int? viewerCount, String? status}) => LiveRoomInfo(
    id: id,
    hostId: hostId,
    title: title,
    status: status ?? this.status,
    viewerCount: viewerCount ?? this.viewerCount,
    hostUsername: hostUsername,
    hostDisplayName: hostDisplayName,
    hostPhotoUrl: hostPhotoUrl,
    startedAt: startedAt,
  );

  factory LiveRoomInfo.fromRow(Map<String, dynamic> row) {
    final profile = row['profiles'] as Map<String, dynamic>?;
    return LiveRoomInfo(
      id: row['id'] as String,
      hostId: row['host_id'] as String,
      title: (row['title'] as String?) ?? '',
      status: (row['status'] as String?) ?? 'live',
      viewerCount: (row['viewer_count'] as num?)?.toInt() ?? 0,
      hostUsername: profile?['username'] as String?,
      hostDisplayName: (profile?['display_name'] as String?) ?? '',
      hostPhotoUrl: profile?['photo_url'] as String?,
      startedAt: DateTime.tryParse((row['started_at'] as String?) ?? ''),
    );
  }
}

class LiveChatMessage {
  const LiveChatMessage({
    required this.id,
    required this.roomId,
    required this.userId,
    required this.body,
    this.username,
    this.createdAt,
  });

  final String id;
  final String roomId;
  final String userId;
  final String body;
  final String? username;
  final DateTime? createdAt;

  factory LiveChatMessage.fromRow(Map<String, dynamic> row) {
    final profile = row['profiles'] as Map<String, dynamic>?;
    return LiveChatMessage(
      id: row['id'] as String,
      roomId: row['room_id'] as String,
      userId: row['user_id'] as String,
      body: (row['body'] as String?) ?? '',
      username: profile?['username'] as String?,
      createdAt: DateTime.tryParse((row['created_at'] as String?) ?? ''),
    );
  }
}
