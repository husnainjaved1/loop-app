import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../domain/video_post.dart';
import 'share_video.dart';
import 'video_providers.dart';

/// Ek video full-screen chalane ke liye (profile grid se tap).
class VideoPlayerScreen extends ConsumerStatefulWidget {
  const VideoPlayerScreen({super.key, required this.post});

  final VideoPost post;

  @override
  ConsumerState<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends ConsumerState<VideoPlayerScreen> {
  VideoPlayerController? _controller;
  late int _sharesCount = widget.post.sharesCount;

  Future<void> _share() async {
    final shared = await shareVideoPost(context, widget.post);
    if (!shared || !mounted) return;
    setState(() => _sharesCount++);
    ref
        .read(videoRepositoryProvider)
        .incrementShareCount(widget.post.id)
        .catchError((_) {});
  }

  @override
  void initState() {
    super.initState();
    final post = widget.post;
    if (post.isDemo || post.videoUrl.isEmpty) return;
    final controller = VideoPlayerController.networkUrl(
      Uri.parse(post.videoUrl),
    );
    _controller = controller;
    controller
        .initialize()
        .then((_) {
          if (!mounted) return;
          controller.setLooping(true);
          controller.play();
          setState(() {});
        })
        .catchError((_) {
          if (mounted) setState(() {});
        });
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    final post = widget.post;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text('@${post.username ?? 'loop_user'}'),
        actions: [
          IconButton(
            onPressed: _share,
            icon: const Icon(Icons.share),
            tooltip: 'Share karo',
          ),
          if (_sharesCount > 0)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Text(
                  '$_sharesCount',
                  style: const TextStyle(color: Colors.white70),
                ),
              ),
            ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (post.isDemo || post.videoUrl.isEmpty)
            const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.play_circle_fill, size: 84, color: Colors.white24),
                  SizedBox(height: 12),
                  Chip(label: Text('DEMO VIDEO')),
                ],
              ),
            )
          else if (c != null && c.value.isInitialized)
            GestureDetector(
              onTap: () => setState(() {
                c.value.isPlaying ? c.pause() : c.play();
              }),
              child: FittedBox(
                fit: BoxFit.cover,
                clipBehavior: Clip.hardEdge,
                child: SizedBox(
                  width: c.value.size.width,
                  height: c.value.size.height,
                  child: VideoPlayer(c),
                ),
              ),
            )
          else if (c != null && c.value.hasError)
            const Center(
              child: Text(
                'Video load nahi hui',
                style: TextStyle(color: Colors.white60),
              ),
            )
          else
            const Center(child: CircularProgressIndicator()),
          if (post.caption.isNotEmpty)
            Positioned(
              left: 12,
              right: 12,
              bottom: 20,
              child: Text(
                post.caption,
                style: const TextStyle(
                  fontSize: 14,
                  shadows: [Shadow(blurRadius: 6, color: Colors.black)],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
