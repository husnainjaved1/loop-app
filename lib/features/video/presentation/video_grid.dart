import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/video_post.dart';
import 'video_player_screen.dart';
import 'video_providers.dart';

/// Kisi user ki videos ka grid (apni profile + doosray user ki profile
/// + discover trending). Thumbnail abhi placeholder hai
/// (thumbnail_url ho to wo, warna gradient + play icon + caption) —
/// asal thumbnail generation baad mein. Tap par video chalti hai.
class VideoGrid extends ConsumerWidget {
  const VideoGrid({
    super.key,
    required this.userId,
    this.emptyText,
    this.isOwnProfile = false,
  });

  final String userId;
  final String? emptyText;

  /// Apni profile par long-press / menu se video delete ho sakti hai.
  final bool isOwnProfile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final videos = ref.watch(userVideosProvider(userId));
    return videos.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Text(
              'Videos load nahi huin.',
              style: TextStyle(color: Colors.white60),
            ),
            TextButton(
              onPressed: () => ref.invalidate(userVideosProvider(userId)),
              child: const Text('Dobara try karo'),
            ),
          ],
        ),
      ),
      data: (posts) => VideoGridPosts(
        posts: posts,
        canDelete: isOwnProfile,
        emptyText:
            emptyText ??
            'Abhi koi video nahi. Create (+) se pehli video upload karo!',
      ),
    );
  }
}

/// Tayyar posts ki list ka grid (discover trending/search ke liye).
class VideoGridPosts extends StatelessWidget {
  const VideoGridPosts({
    super.key,
    required this.posts,
    this.emptyText,
    this.canDelete = false,
  });

  final List<VideoPost> posts;
  final String? emptyText;
  final bool canDelete;

  @override
  Widget build(BuildContext context) {
    if (posts.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          emptyText ?? 'Abhi koi video nahi hai.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white54),
        ),
      );
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 2,
        crossAxisSpacing: 2,
        childAspectRatio: 0.75,
      ),
      itemCount: posts.length,
      itemBuilder: (context, index) =>
          VideoTile(post: posts[index], canDelete: canDelete),
    );
  }
}

class VideoTile extends ConsumerWidget {
  const VideoTile({super.key, required this.post, this.canDelete = false});

  final VideoPost post;
  final bool canDelete;

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Video delete karo?'),
        content: const Text(
          'Ye video hamesha ke liye delete ho jayegi. '
          'Ye wapas nahi aayegi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await ref.read(videoRepositoryProvider).deleteVideo(post);
      ref.invalidate(userVideosProvider(post.ownerId));
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Video delete ho gayi.')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Delete fail: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => VideoPlayerScreen(post: post)),
      ),
      onLongPress: canDelete ? () => _confirmDelete(context, ref) : null,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (post.thumbnailUrl != null && post.thumbnailUrl!.isNotEmpty)
            Image.network(
              post.thumbnailUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const _ThumbPlaceholder(),
            )
          else
            const _ThumbPlaceholder(),
          if (canDelete)
            Positioned(
              top: 0,
              right: 0,
              child: IconButton(
                icon: const Icon(
                  Icons.more_vert,
                  color: Colors.white,
                  size: 20,
                  shadows: [Shadow(blurRadius: 4, color: Colors.black)],
                ),
                tooltip: 'Video delete karo',
                onPressed: () => _confirmDelete(context, ref),
              ),
            ),
          Positioned(
            left: 6,
            right: 6,
            bottom: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (post.caption.isNotEmpty)
                  Text(
                    post.caption,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      shadows: [Shadow(blurRadius: 4, color: Colors.black)],
                    ),
                  ),
                Row(
                  children: [
                    const Icon(Icons.favorite, size: 12, color: Colors.white),
                    const SizedBox(width: 3),
                    Text(
                      '${post.likesCount}',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ThumbPlaceholder extends StatelessWidget {
  const _ThumbPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF241447), Color(0xFF16161A)],
        ),
      ),
      child: const Center(
        child: Icon(Icons.play_circle_outline, color: Colors.white38, size: 34),
      ),
    );
  }
}
