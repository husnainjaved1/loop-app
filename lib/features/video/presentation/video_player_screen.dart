import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../domain/video_post.dart';

/// Ek video full-screen chalane ke liye (profile grid se tap).
class VideoPlayerScreen extends StatefulWidget {
  const VideoPlayerScreen({super.key, required this.post});

  final VideoPost post;

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  VideoPlayerController? _controller;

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
