import '../../auth/domain/app_user.dart';
import '../../video/data/demo_video_repository.dart';
import '../../video/domain/video_post.dart';
import '../domain/social_models.dart';
import 'social_repository.dart';

/// DEMO MODE social repository — local state, kuch backend par nahi
/// jata. Demo users/videos ke saath follow, search, comments aur
/// notifications sab chalte hain taake flow test ho sake.
class DemoSocialRepository implements SocialRepository {
  final _demoVideos = DemoVideoRepository();

  final List<AppUser> _users = const [
    AppUser(
      uid: 'demo-user',
      email: '',
      username: 'demo_user',
      displayName: 'Demo User',
      bio: 'Demo mode — Supabase abhi connect nahi hua.',
      followersCount: 128,
      followingCount: 64,
      likesCount: 1024,
    ),
    AppUser(
      uid: 'demo-creator',
      email: '',
      username: 'loop_creator',
      displayName: 'Loop Creator',
      bio: 'Demo creator — asal users Supabase connect honay par aayenge.',
      followersCount: 5400,
      followingCount: 120,
      likesCount: 45200,
    ),
    AppUser(
      uid: 'demo-foodie',
      email: '',
      username: 'foodie_pk',
      displayName: 'Foodie PK',
      bio: 'Demo khana peena',
      followersCount: 890,
      followingCount: 210,
      likesCount: 6700,
    ),
  ];

  final Set<String> _following = {};
  final Set<String> _blocked = {};

  /// Demo reports sirf yahan jama hoti hain (test ke liye).
  final List<Map<String, String>> _reports = [];
  int _seq = 100;

  final Map<String, List<VideoComment>> _comments = {
    'demo-1': [
      VideoComment(
        id: 'demo-c1',
        videoId: 'demo-1',
        userId: 'demo-creator',
        username: 'loop_creator',
        displayName: 'Loop Creator',
        body: 'Demo comment — asal comments Supabase par save honge',
        createdAt: DateTime.now().subtract(const Duration(hours: 2)),
      ),
    ],
    'demo-2': [
      VideoComment(
        id: 'demo-c2',
        videoId: 'demo-2',
        userId: 'demo-foodie',
        username: 'foodie_pk',
        displayName: 'Foodie PK',
        body: 'Zabardast demo video!',
        createdAt: DateTime.now().subtract(const Duration(minutes: 40)),
      ),
    ],
  };

  final List<AppNotification> _notifications = [
    AppNotification(
      id: 'demo-n1',
      type: 'follow',
      fromUserId: 'demo-creator',
      fromUsername: 'loop_creator',
      fromDisplayName: 'Loop Creator',
      createdAt: DateTime.now().subtract(const Duration(hours: 1)),
    ),
    AppNotification(
      id: 'demo-n2',
      type: 'like',
      fromUserId: 'demo-foodie',
      fromUsername: 'foodie_pk',
      fromDisplayName: 'Foodie PK',
      videoId: 'demo-1',
      createdAt: DateTime.now().subtract(const Duration(hours: 3)),
    ),
    AppNotification(
      id: 'demo-n3',
      type: 'comment',
      fromUserId: 'demo-creator',
      fromUsername: 'loop_creator',
      fromDisplayName: 'Loop Creator',
      videoId: 'demo-1',
      isRead: true,
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
    ),
  ];

  @override
  Future<AppUser?> fetchProfile(String userId) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    for (final u in _users) {
      if (u.uid == userId) {
        return u.copyWith(
          followersCount:
              u.followersCount + (_following.contains(u.uid) ? 1 : 0),
        );
      }
    }
    return null;
  }

  @override
  Future<List<AppUser>> searchUsers(String query) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final q = query.toLowerCase();
    return _users
        .where(
          (u) =>
              !_blocked.contains(u.uid) &&
              ((u.username ?? '').toLowerCase().contains(q) ||
                  u.displayName.toLowerCase().contains(q)),
        )
        .toList();
  }

  @override
  Future<List<VideoPost>> searchVideos(String query) async {
    final all = await _demoVideos.fetchFeed(offset: 0, limit: 30);
    final q = query.toLowerCase();
    return all
        .where(
          (p) =>
              !_blocked.contains(p.ownerId) &&
              p.caption.toLowerCase().contains(q),
        )
        .toList();
  }

  @override
  Future<Set<String>> followingIds(String userId) async => {..._following};

  @override
  Future<bool> toggleFollow({
    required String userId,
    required String targetId,
    required bool currentlyFollowing,
  }) async {
    if (userId == targetId) return false;
    if (currentlyFollowing) {
      _following.remove(targetId);
      return false;
    }
    _following.add(targetId);
    return true;
  }

  @override
  Future<List<VideoComment>> fetchComments(String videoId) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return [...?_comments[videoId]];
  }

  @override
  Future<VideoComment> addComment({
    required VideoPost video,
    required AppUser me,
    required String body,
  }) async {
    final comment = VideoComment(
      id: 'demo-c${_seq++}',
      videoId: video.id,
      userId: me.uid,
      username: me.username,
      displayName: me.displayName,
      photoUrl: me.photoUrl,
      body: body.trim(),
      createdAt: DateTime.now(),
    );
    (_comments[video.id] ??= []).add(comment);
    return comment;
  }

  @override
  Future<void> deleteComment(String commentId) async {
    for (final list in _comments.values) {
      list.removeWhere((c) => c.id == commentId);
    }
  }

  @override
  Future<List<AppNotification>> fetchNotifications(String userId) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return [..._notifications];
  }

  @override
  Future<int> unreadNotificationCount(String userId) async =>
      _notifications.where((n) => !n.isRead).length;

  @override
  Future<void> markNotificationRead(String notificationId) async {
    final i = _notifications.indexWhere((n) => n.id == notificationId);
    if (i >= 0) {
      _notifications[i] = _notifications[i].copyWith(isRead: true);
    }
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
    _reports.add({
      'reporter_id': reporterId,
      'target_type': targetType,
      'target_id': targetId,
      'reason': reason,
    });
  }

  @override
  Future<Set<String>> blockedIds(String userId) async => {..._blocked};

  @override
  Future<List<AppUser>> blockedUsers(String userId) async =>
      _users.where((u) => _blocked.contains(u.uid)).toList();

  @override
  Future<void> blockUser({
    required String userId,
    required String targetId,
  }) async {
    if (userId == targetId) {
      throw const SafetyFailure('Khud ko block nahi kar sakte.');
    }
    _blocked.add(targetId);
    _following.remove(targetId);
  }

  @override
  Future<void> unblockUser({
    required String userId,
    required String targetId,
  }) async {
    _blocked.remove(targetId);
  }
}
