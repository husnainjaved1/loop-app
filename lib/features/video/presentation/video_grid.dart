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
  const VideoGrid({super.key, required this.userId, this.emptyText});

  final String userId;
  final String? emptyText;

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
        emptyText:
            emptyText ??
            'Abhi koi video nahi. Create (+) se pehli video upload karo!',
      ),
    );
  }
}

/// Tayyar posts ki list ka grid (discover trending/search ke liye).
class VideoGridPosts extends StatelessWidget {
  const VideoGridPosts({super.key, required this.posts, this.emptyText});

  final List<VideoPost> posts;
  final String? emptyText;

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
      itemBuilder: (context, index) => VideoTile(post: posts[index]),
    );
  }
}

class VideoTile extends StatelessWidget {
  const VideoTile({super.key, required this.post});

  final VideoPost post;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => VideoPlayerScreen(post: post)),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (post.thumbnailUrl != null && post.thumbnailUrl!.isNotEmpty)
            Image.network(post.thumbnailUrl!, fit: BoxFit.cover)
          else
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF241447), Color(0xFF16161A)],
                ),
              ),
              child: const Center(
                child: Icon(
                  Icons.play_circle_outline,
                  color: Colors.white38,
                  size: 34,
                ),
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
