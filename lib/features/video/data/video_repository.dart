import 'package:image_picker/image_picker.dart';

import '../domain/video_post.dart';

/// Video feed + upload contract. Two implementations:
/// - SupabaseVideoRepository (real backend; storage bucket `loop-videos`)
/// - DemoVideoRepository (keys na hon to mock cards, kuch upload nahi hota)
///
/// Storage note: abhi Supabase Storage hai kyun ke Cloudflare R2 card
/// mangta hai. Baad mein R2 par shift sirf is repository ki upload
/// implementation badal kar hoga, screens nahi badlengi.
abstract class VideoRepository {
  /// For You feed page. Simple ranking: zyada likes pehle, phir nayi
  /// videos (likes_count desc, created_at desc). [offset] pagination.
  Future<List<VideoPost>> fetchFeed({
    required int offset,
    int limit = VideoLimits.feedPageSize,
    String? currentUserId,
  });

  /// Kisi user ki apni videos (profile grid), nayi pehle.
  Future<List<VideoPost>> fetchUserVideos(String ownerId);

  /// Like toggle. Returns the new liked state.
  /// [ownerId] video ke owner ko like notification bhejne ke liye.
  Future<bool> toggleLike({
    required String videoId,
    required String userId,
    required bool currentlyLiked,
    String? ownerId,
  });

  /// Share count +1 (Hafta 6 RPC). Fail ho to caller ignore karta
  /// hai — link copy phir bhi ho jata hai.
  Future<void> incrementShareCount(String videoId);

  /// Apni video delete karo (storage file + row). Sirf owner kar sakta
  /// hai — RLS doosray user ko rok degi.
  Future<void> deleteVideo(VideoPost post);

  /// Aaj (local date) user ne kitni videos upload ki hain — roz ki
  /// limit check ke liye.
  Future<int> todayUploadCount(String userId);

  /// Video file storage par upload karke `videos` table mein row banata
  /// hai. [onProgress] 0.0–1.0 upload progress deta hai.
  Future<VideoPost> uploadVideo({
    required String userId,
    required XFile file,
    required String caption,
    int? durationSec,
    void Function(double progress)? onProgress,
  });
}
