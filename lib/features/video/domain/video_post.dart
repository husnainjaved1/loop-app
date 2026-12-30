/// One row of the Supabase `videos` table + the owner's public profile
/// fields (joined from `profiles`). Backend-agnostic like [AppUser]: if
/// storage later moves to Cloudflare R2, only the repository changes.
class VideoPost {
  const VideoPost({
    required this.id,
    required this.ownerId,
    required this.videoUrl,
    this.username,
    this.displayName = '',
    this.photoUrl,
    this.thumbnailUrl,
    this.caption = '',
    this.durationSec,
    this.likesCount = 0,
    this.commentsCount = 0,
    this.sharesCount = 0,
    this.createdAt,
    this.likedByMe = false,
    this.isDemo = false,
  });

  final String id;
  final String ownerId;
  final String videoUrl;
  final String? username;
  final String displayName;
  final String? photoUrl;
  final String? thumbnailUrl;
  final String caption;
  final int? durationSec;
  final int likesCount;
  final int commentsCount;
  final int sharesCount;
  final DateTime? createdAt;
  final bool likedByMe;

  /// True for demo-mode cards (no real video file behind them).
  final bool isDemo;

  VideoPost copyWith({
    int? likesCount,
    int? commentsCount,
    int? sharesCount,
    bool? likedByMe,
  }) {
    return VideoPost(
      id: id,
      ownerId: ownerId,
      videoUrl: videoUrl,
      username: username,
      displayName: displayName,
      photoUrl: photoUrl,
      thumbnailUrl: thumbnailUrl,
      caption: caption,
      durationSec: durationSec,
      likesCount: likesCount ?? this.likesCount,
      commentsCount: commentsCount ?? this.commentsCount,
      sharesCount: sharesCount ?? this.sharesCount,
      createdAt: createdAt,
      likedByMe: likedByMe ?? this.likedByMe,
      isDemo: isDemo,
    );
  }

  factory VideoPost.fromRow(Map<String, dynamic> row) {
    final profile = row['profiles'] as Map<String, dynamic>?;
    return VideoPost(
      id: row['id'] as String,
      ownerId: row['owner_id'] as String,
      videoUrl: (row['video_url'] as String?) ?? '',
      username: profile?['username'] as String?,
      displayName: (profile?['display_name'] as String?) ?? '',
      photoUrl: profile?['photo_url'] as String?,
      thumbnailUrl: row['thumbnail_url'] as String?,
      caption: (row['caption'] as String?) ?? '',
      durationSec: (row['duration_sec'] as num?)?.toInt(),
      likesCount: (row['likes_count'] as num?)?.toInt() ?? 0,
      commentsCount: (row['comments_count'] as num?)?.toInt() ?? 0,
      sharesCount: (row['shares_count'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.tryParse((row['created_at'] as String?) ?? ''),
    );
  }
}

/// User-facing upload/feed failure with a Roman Urdu message.
class VideoFailure implements Exception {
  const VideoFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Quota-protection limits (free tier): keep in one place.
class VideoLimits {
  VideoLimits._();
  static const int maxDurationSec = 60;
  static const int maxSizeBytes = 50 * 1024 * 1024; // 50 MB
  static const int maxUploadsPerDay = 5;
  static const int feedPageSize = 10;
}
