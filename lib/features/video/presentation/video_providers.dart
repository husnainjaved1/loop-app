import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../data/demo_video_repository.dart';
import '../data/supabase_video_repository.dart';
import '../data/video_repository.dart';
import '../domain/video_post.dart';

/// Auth ki tarah: keys hon to asal Supabase repository, warna demo.
final videoRepositoryProvider = Provider<VideoRepository>((ref) {
  if (AppConfig.supabaseConfigured) {
    return SupabaseVideoRepository();
  }
  return DemoVideoRepository();
});

/// Profile grid ke liye kisi user ki videos.
final userVideosProvider = FutureProvider.family<List<VideoPost>, String>((
  ref,
  ownerId,
) {
  return ref.watch(videoRepositoryProvider).fetchUserVideos(ownerId);
});
