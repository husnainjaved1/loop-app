import 'package:image_picker/image_picker.dart';

import '../domain/video_post.dart';
import 'video_repository.dart';

/// DEMO MODE repository — mock feed cards, kuch upload nahi hota.
/// Supabase keys milte hi asal repository lag jati hai.
class DemoVideoRepository implements VideoRepository {
  final List<VideoPost> _posts = [
    const VideoPost(
      id: 'demo-1',
      ownerId: 'demo-user',
      videoUrl: '',
      username: 'demo_user',
      displayName: 'Demo User',
      caption: 'Demo video 1 — asal videos Supabase connect honay par aayengi',
      likesCount: 128,
      commentsCount: 12,
      sharesCount: 3,
      isDemo: true,
    ),
    const VideoPost(
      id: 'demo-2',
      ownerId: 'demo-creator',
      videoUrl: '',
      username: 'loop_creator',
      displayName: 'Loop Creator',
      caption: 'Demo video 2 — Create tab se apni video ka flow test karo',
      likesCount: 64,
      commentsCount: 5,
      sharesCount: 1,
      isDemo: true,
    ),
    const VideoPost(
      id: 'demo-3',
      ownerId: 'demo-creator',
      videoUrl: '',
      username: 'loop_creator',
      displayName: 'Loop Creator',
      caption: 'Demo video 3 — like button yahan bhi kaam karta hai',
      likesCount: 32,
      commentsCount: 2,
      sharesCount: 0,
      isDemo: true,
    ),
  ];

  final Set<String> _liked = {};

  List<VideoPost> _withLikes(List<VideoPost> posts) => [
    for (final p in posts) p.copyWith(likedByMe: _liked.contains(p.id)),
  ];

  @override
  Future<List<VideoPost>> fetchFeed({
    required int offset,
    int limit = VideoLimits.feedPageSize,
    String? currentUserId,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (offset >= _posts.length) return const [];
    return _withLikes(_posts.skip(offset).take(limit).toList());
  }

  @override
  Future<List<VideoPost>> fetchUserVideos(String ownerId) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return _withLikes(_posts.where((p) => p.ownerId == ownerId).toList());
  }

  @override
  Future<bool> toggleLike({
    required String videoId,
    required String userId,
    required bool currentlyLiked,
    String? ownerId,
  }) async {
    if (currentlyLiked) {
      _liked.remove(videoId);
      return false;
    }
    _liked.add(videoId);
    return true;
  }

  @override
  Future<void> incrementShareCount(String videoId) async {
    final i = _posts.indexWhere((p) => p.id == videoId);
    if (i >= 0) {
      _posts[i] = _posts[i].copyWith(sharesCount: _posts[i].sharesCount + 1);
    }
  }

  @override
  Future<void> deleteVideo(VideoPost post) async {
    _posts.removeWhere((p) => p.id == post.id);
    _liked.remove(post.id);
  }

  @override
  Future<int> todayUploadCount(String userId) async => 0;

  @override
  Future<VideoPost> uploadVideo({
    required String userId,
    required XFile file,
    required String caption,
    int? durationSec,
    void Function(double progress)? onProgress,
  }) async {
    throw const VideoFailure(
      'Demo mode mein upload nahi hota. Supabase keys ke saath app chalao '
      'to asal upload hoga.',
    );
  }
}
