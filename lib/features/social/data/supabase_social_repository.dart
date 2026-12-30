import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/domain/app_user.dart';
import '../../video/domain/video_post.dart';
import '../domain/social_models.dart';
import 'social_repository.dart';

/// Real backend: Supabase `profiles` / `follows` / `comments` /
/// `notifications` tables (RLS live hai, counters triggers se).
///
/// Embed hints zaroori hain (PostgREST ambiguity):
/// - videos -> profiles: profiles!videos_owner_id_fkey
/// - comments -> profiles: profiles!comments_user_id_fkey
/// - notifications -> profiles: profiles!notifications_from_user_id_fkey
class SupabaseSocialRepository implements SocialRepository {
  SupabaseSocialRepository([SupabaseClient? client])
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  static const String _videoSelect =
      '*, profiles!videos_owner_id_fkey(username, display_name, photo_url)';
  static const String _commentSelect =
      '*, profiles!comments_user_id_fkey(username, display_name, photo_url)';
  static const String _notificationSelect =
      '*, profiles!notifications_from_user_id_fkey(username, display_name, photo_url)';

  /// PostgREST `or` filter ke special characters hata do.
  String _sanitize(String query) =>
      query.replaceAll(RegExp(r'[%,()*\\]'), ' ').trim();

  @override
  Future<AppUser?> fetchProfile(String userId) async {
    final row = await _client
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();
    if (row == null) return null;
    return AppUser.fromProfileRow('', row);
  }

  @override
  Future<List<AppUser>> searchUsers(String query) async {
    final q = _sanitize(query);
    if (q.isEmpty) return const [];
    final rows = await _client
        .from('profiles')
        .select()
        .or('username.ilike.%$q%,display_name.ilike.%$q%')
        .not('username', 'is', null)
        .order('followers_count', ascending: false)
        .limit(20);
    return rows.map((r) => AppUser.fromProfileRow('', r)).toList();
  }

  @override
  Future<List<VideoPost>> searchVideos(String query) async {
    final q = _sanitize(query);
    if (q.isEmpty) return const [];
    final rows = await _client
        .from('videos')
        .select(_videoSelect)
        .eq('status', 'active')
        .ilike('caption', '%$q%')
        .order('likes_count', ascending: false)
        .limit(30);
    return rows.map(VideoPost.fromRow).toList();
  }

  @override
  Future<Set<String>> followingIds(String userId) async {
    final rows = await _client
        .from('follows')
        .select('following_id')
        .eq('follower_id', userId);
    return rows.map((r) => r['following_id'] as String).toSet();
  }

  @override
  Future<bool> toggleFollow({
    required String userId,
    required String targetId,
    required bool currentlyFollowing,
  }) async {
    if (userId == targetId) return false;
    if (currentlyFollowing) {
      await _client
          .from('follows')
          .delete()
          .eq('follower_id', userId)
          .eq('following_id', targetId);
      return false;
    }
    await _client.from('follows').insert({
      'follower_id': userId,
      'following_id': targetId,
    });
    await _notify(userId: targetId, fromUserId: userId, type: 'follow');
    return true;
  }

  @override
  Future<List<VideoComment>> fetchComments(String videoId) async {
    final rows = await _client
        .from('comments')
        .select(_commentSelect)
        .eq('video_id', videoId)
        .order('created_at', ascending: true)
        .limit(100);
    return rows.map(VideoComment.fromRow).toList();
  }

  @override
  Future<VideoComment> addComment({
    required VideoPost video,
    required AppUser me,
    required String body,
  }) async {
    final row = await _client
        .from('comments')
        .insert({'video_id': video.id, 'user_id': me.uid, 'body': body.trim()})
        .select(_commentSelect)
        .single();
    if (video.ownerId != me.uid) {
      await _notify(
        userId: video.ownerId,
        fromUserId: me.uid,
        type: 'comment',
        videoId: video.id,
      );
    }
    return VideoComment.fromRow(row);
  }

  @override
  Future<void> deleteComment(String commentId) async {
    await _client.from('comments').delete().eq('id', commentId);
  }

  @override
  Future<List<AppNotification>> fetchNotifications(String userId) async {
    final rows = await _client
        .from('notifications')
        .select(_notificationSelect)
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(50);
    return rows.map(AppNotification.fromRow).toList();
  }

  @override
  Future<int> unreadNotificationCount(String userId) async {
    final rows = await _client
        .from('notifications')
        .select('id')
        .eq('user_id', userId)
        .eq('is_read', false)
        .limit(100);
    return rows.length;
  }

  @override
  Future<void> markNotificationRead(String notificationId) async {
    await _client
        .from('notifications')
        .update({'is_read': true})
        .eq('id', notificationId);
  }

  @override
  Future<void> submitReport({
    required String reporterId,
    required String targetType,
    required String targetId,
    required String reason,
  }) async {
    if (targetType == 'user' && targetId == reporterId) {
      throw const SafetyFailure('Apni profile report nahi kar sakte.');
    }
    try {
      await _client.from('reports').insert({
        'reporter_id': reporterId,
        'target_type': targetType,
        'target_id': targetId,
        'reason': reason.trim(),
      });
    } catch (_) {
      throw const SafetyFailure(
        'Report nahi gayi. Internet check karke dobara try karo.',
      );
    }
  }

  @override
  Future<Set<String>> blockedIds(String userId) async {
    try {
      final rows = await _client
          .from('blocks')
          .select('blocked_id')
          .eq('blocker_id', userId);
      return rows.map((r) => r['blocked_id'] as String).toSet();
    } catch (_) {
      // blocks table abhi live nahi hui to feed chalti rahe.
      return const {};
    }
  }

  @override
  Future<List<AppUser>> blockedUsers(String userId) async {
    try {
      final rows = await _client
          .from('blocks')
          .select(
            'blocked_id, profiles!blocks_blocked_id_fkey'
            '(id, username, display_name, photo_url, bio, '
            'followers_count, following_count, likes_count)',
          )
          .eq('blocker_id', userId)
          .order('created_at', ascending: false);
      return [
        for (final r in rows)
          if (r['profiles'] is Map<String, dynamic>)
            AppUser.fromProfileRow('', r['profiles'] as Map<String, dynamic>),
      ];
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> blockUser({
    required String userId,
    required String targetId,
  }) async {
    if (userId == targetId) {
      throw const SafetyFailure('Khud ko block nahi kar sakte.');
    }
    try {
      await _client.from('blocks').upsert({
        'blocker_id': userId,
        'blocked_id': targetId,
      });
    } catch (_) {
      throw const SafetyFailure(
        'Block nahi hua. Ho sakta hai block wala setup abhi live na '
        'hua ho — thodi dair baad dobara try karo.',
      );
    }
  }

  @override
  Future<void> unblockUser({
    required String userId,
    required String targetId,
  }) async {
    try {
      await _client
          .from('blocks')
          .delete()
          .eq('blocker_id', userId)
          .eq('blocked_id', targetId);
    } catch (_) {
      throw const SafetyFailure('Unblock nahi hua, dobara try karo.');
    }
  }

  /// Notification best-effort hai: fail ho jaye to asal action
  /// (follow/comment/like) rollback nahi hota.
  Future<void> _notify({
    required String userId,
    required String fromUserId,
    required String type,
    String? videoId,
  }) async {
    try {
      await _client.from('notifications').insert({
        'user_id': userId,
        'from_user_id': fromUserId,
        'type': type,
        'video_id': ?videoId,
      });
    } catch (_) {
      // Ignore — notification na bane to bhi kaam ho gaya hai.
    }
  }
}
