import '../../auth/domain/app_user.dart';
import '../../video/domain/video_post.dart';
import '../domain/social_models.dart';

/// Week 3 social contract: follow, search, comments, notifications.
/// Two implementations: Supabase (asal) + Demo (keys na hon to local).
abstract class SocialRepository {
  /// Kisi user ki public profile (doosray user ki profile screen).
  Future<AppUser?> fetchProfile(String userId);

  /// Username / display name se users search.
  Future<List<AppUser>> searchUsers(String query);

  /// Caption se videos search.
  Future<List<VideoPost>> searchVideos(String query);

  /// Main kin users ko follow karta hoon (feed ke + button ke liye).
  Future<Set<String>> followingIds(String userId);

  /// Follow/unfollow toggle. Returns new following state.
  /// Follow par notification bhi banti hai (fail ho to ignore).
  Future<bool> toggleFollow({
    required String userId,
    required String targetId,
    required bool currentlyFollowing,
  });

  Future<List<VideoComment>> fetchComments(String videoId);

  /// Comment post + video owner ko notification (khud ko nahi).
  Future<VideoComment> addComment({
    required VideoPost video,
    required AppUser me,
    required String body,
  });

  Future<void> deleteComment(String commentId);

  Future<List<AppNotification>> fetchNotifications(String userId);

  Future<int> unreadNotificationCount(String userId);

  Future<void> markNotificationRead(String notificationId);
}
