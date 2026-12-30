/// Safety (report/block) failure Roman Urdu message ke saath —
/// UI seedha ye message dikha sakta hai.
class SafetyFailure implements Exception {
  const SafetyFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Week 3 social models: comments + notifications (Supabase tables
/// `comments` / `notifications`, profiles joined for username/photo).
class VideoComment {
  const VideoComment({
    required this.id,
    required this.videoId,
    required this.userId,
    required this.body,
    this.username,
    this.displayName = '',
    this.photoUrl,
    this.createdAt,
  });

  final String id;
  final String videoId;
  final String userId;
  final String body;
  final String? username;
  final String displayName;
  final String? photoUrl;
  final DateTime? createdAt;

  factory VideoComment.fromRow(Map<String, dynamic> row) {
    final profile = row['profiles'] as Map<String, dynamic>?;
    return VideoComment(
      id: row['id'] as String,
      videoId: row['video_id'] as String,
      userId: row['user_id'] as String,
      body: (row['body'] as String?) ?? '',
      username: profile?['username'] as String?,
      displayName: (profile?['display_name'] as String?) ?? '',
      photoUrl: profile?['photo_url'] as String?,
      createdAt: DateTime.tryParse((row['created_at'] as String?) ?? ''),
    );
  }
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.fromUserId,
    this.fromUsername,
    this.fromDisplayName = '',
    this.fromPhotoUrl,
    this.videoId,
    this.isRead = false,
    this.createdAt,
  });

  final String id;

  /// like | comment | follow | mention | live
  final String type;
  final String fromUserId;
  final String? fromUsername;
  final String fromDisplayName;
  final String? fromPhotoUrl;
  final String? videoId;
  final bool isRead;
  final DateTime? createdAt;

  AppNotification copyWith({bool? isRead}) => AppNotification(
    id: id,
    type: type,
    fromUserId: fromUserId,
    fromUsername: fromUsername,
    fromDisplayName: fromDisplayName,
    fromPhotoUrl: fromPhotoUrl,
    videoId: videoId,
    isRead: isRead ?? this.isRead,
    createdAt: createdAt,
  );

  /// Roman Urdu line for the inbox list.
  String get message {
    final who = '@${fromUsername ?? 'loop_user'}';
    return switch (type) {
      'follow' => '$who ne tumhein follow kiya',
      'like' => '$who ne tumhari video like ki',
      'comment' => '$who ne tumhari video par comment kiya',
      'live' => '$who LIVE hai',
      _ => '$who ne tumhein mention kiya',
    };
  }

  factory AppNotification.fromRow(Map<String, dynamic> row) {
    final profile = row['profiles'] as Map<String, dynamic>?;
    return AppNotification(
      id: row['id'] as String,
      type: (row['type'] as String?) ?? '',
      fromUserId: row['from_user_id'] as String,
      fromUsername: profile?['username'] as String?,
      fromDisplayName: (profile?['display_name'] as String?) ?? '',
      fromPhotoUrl: profile?['photo_url'] as String?,
      videoId: row['video_id'] as String?,
      isRead: (row['is_read'] as bool?) ?? false,
      createdAt: DateTime.tryParse((row['created_at'] as String?) ?? ''),
    );
  }
}

/// "abhi / 5 minute pehle / 2 ghante pehle / 3 din pehle"
String relativeTime(DateTime? time) {
  if (time == null) return '';
  final diff = DateTime.now().difference(time.toLocal());
  if (diff.inMinutes < 1) return 'abhi';
  if (diff.inMinutes < 60) return '${diff.inMinutes} minute pehle';
  if (diff.inHours < 24) return '${diff.inHours} ghante pehle';
  if (diff.inDays < 7) return '${diff.inDays} din pehle';
  return '${diff.inDays ~/ 7} haftay pehle';
}
