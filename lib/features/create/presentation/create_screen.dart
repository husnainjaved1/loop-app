import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../../core/config/app_config.dart';
import '../../../core/widgets/demo_banner.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../video/domain/video_post.dart';
import '../../video/presentation/picked_video_controller.dart';
import '../../video/presentation/video_providers.dart';
import 'record_screen.dart';

/// Create (+) — gallery se video pick ya camera se record, preview,
/// caption, Supabase Storage `loop-videos/{user_id}/...` par upload
/// progress ke saath, phir `videos` table mein row. Limits: 60 sec,
/// 50MB, roz 5 uploads (free-tier quota protection).
class CreateScreen extends ConsumerStatefulWidget {
  const CreateScreen({super.key});

  @override
  ConsumerState<CreateScreen> createState() => _CreateScreenState();
}

class _CreateScreenState extends ConsumerState<CreateScreen> {
  final _captionController = TextEditingController();
  XFile? _picked;
  VideoPlayerController? _preview;
  int? _durationSec;
  int? _sizeBytes;
  bool _picking = false;
  bool _uploading = false;
  double _progress = 0;
  String? _error;

  @override
  void dispose() {
    _captionController.dispose();
    _preview?.dispose();
    super.dispose();
  }

  Future<void> _pickVideo() async {
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final file = await ImagePicker().pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(seconds: VideoLimits.maxDurationSec),
      );
      if (file == null) return;
      await _setPicked(file);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Video khul nahi saki. Doosri video try karo.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  /// Camera se record karo — RecordScreen XFile wapas deti hai,
  /// phir wahi preview + upload flow jo gallery ka hai.
  Future<void> _recordVideo() async {
    final file = await Navigator.push<XFile>(
      context,
      MaterialPageRoute(builder: (_) => const RecordScreen()),
    );
    if (file == null || !mounted) return;
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      await _setPicked(file);
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _error = 'Record ki hui video khul nahi saki. Dobara try karo.',
      );
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _setPicked(XFile file) async {
    final size = await file.length();
    final controller = pickedVideoController(file);
    await controller.initialize();
    await controller.setLooping(true);
    await controller.play();
    if (!mounted) {
      controller.dispose();
      return;
    }
    final duration = controller.value.duration.inSeconds;
    await _preview?.dispose();
    setState(() {
      _picked = file;
      _preview = controller;
      _sizeBytes = size;
      _durationSec = duration;
      if (duration > VideoLimits.maxDurationSec) {
        _error =
            'Video $duration second ki hai — zyada se zyada '
            '${VideoLimits.maxDurationSec} second ki video upload ho '
            'sakti hai. Short video chuno.';
      } else if (size > VideoLimits.maxSizeBytes) {
        _error =
            'Video ${(size / (1024 * 1024)).toStringAsFixed(1)}MB ki '
            'hai — zyada se zyada 50MB upload ho sakti hai. Chhoti '
            'video chuno ya compress karo.';
      }
    });
  }

  bool get _canUpload =>
      _picked != null && _error == null && !_uploading && !_picking;

  Future<void> _upload() async {
    final user = ref.read(authStateProvider).value;
    final file = _picked;
    if (user == null || file == null) return;

    if (AppConfig.demoMode) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Demo mode mein upload nahi hota. Supabase keys ke saath '
            'app chalao to asal upload hoga.',
          ),
        ),
      );
      return;
    }

    setState(() {
      _uploading = true;
      _progress = 0;
      _error = null;
    });
    try {
      final repo = ref.read(videoRepositoryProvider);
      final today = await repo.todayUploadCount(user.uid);
      if (today >= VideoLimits.maxUploadsPerDay) {
        throw const VideoFailure(
          'Aaj ki 5 videos ki limit poori ho gayi hai. Kal dobara '
          'upload karna (free storage bachane ke liye limit hai).',
        );
      }
      await repo.uploadVideo(
        userId: user.uid,
        file: file,
        caption: _captionController.text,
        durationSec: _durationSec,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      if (!mounted) return;
      ref.invalidate(userVideosProvider(user.uid));
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Video upload ho gayi! 🎉')));
      setState(() {
        _picked = null;
        _durationSec = null;
        _sizeBytes = null;
        _captionController.clear();
      });
      await _preview?.dispose();
      _preview = null;
      if (mounted) context.go('/home');
    } on VideoFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) {
        setState(
          () => _error =
              'Upload fail ho gaya. Internet check karke '
              'dobara try karo.',
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final preview = _preview;
    return Scaffold(
      appBar: AppBar(title: const Text('Video upload karo')),
      body: Column(
        children: [
          const DemoBanner(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AspectRatio(
                    aspectRatio: 9 / 16,
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF16161A),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: preview != null && preview.value.isInitialized
                          ? GestureDetector(
                              onTap: () {
                                setState(() {
                                  preview.value.isPlaying
                                      ? preview.pause()
                                      : preview.play();
                                });
                              },
                              child: FittedBox(
                                fit: BoxFit.cover,
                                clipBehavior: Clip.hardEdge,
                                child: SizedBox(
                                  width: preview.value.size.width,
                                  height: preview.value.size.height,
                                  child: VideoPlayer(preview),
                                ),
                              ),
                            )
                          : const Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.video_library_outlined,
                                    size: 64,
                                    color: Colors.white24,
                                  ),
                                  SizedBox(height: 12),
                                  Text(
                                    'Gallery se chuno ya camera se\nrecord karo (max 60 second, 50MB)',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: Colors.white60),
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _picking || _uploading ? null : _pickVideo,
                          icon: const Icon(Icons.photo_library_outlined),
                          label: Text(
                            _picked == null
                                ? 'Gallery se chuno'
                                : 'Doosri video',
                          ),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(50),
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white24),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _picking || _uploading
                              ? null
                              : _recordVideo,
                          icon: const Icon(Icons.videocam_outlined),
                          label: const Text('Record karo'),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(50),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_picked != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      '${_picked!.name}'
                      '${_durationSec != null ? ' • $_durationSec sec' : ''}'
                      '${_sizeBytes != null ? ' • ${(_sizeBytes! / (1024 * 1024)).toStringAsFixed(1)}MB' : ''}',
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  TextField(
                    controller: _captionController,
                    maxLength: 2200,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      hintText: 'Caption likho... #hashtag bhi chalega',
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _error!,
                      style: const TextStyle(color: Color(0xFFFF6B81)),
                    ),
                  ],
                  if (_uploading) ...[
                    const SizedBox(height: 16),
                    LinearProgressIndicator(value: _progress),
                    const SizedBox(height: 6),
                    Text(
                      'Upload ho raha hai... '
                      '${(_progress * 100).toStringAsFixed(0)}%',
                      style: const TextStyle(color: Colors.white60),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _canUpload ? _upload : null,
                    child: Text(
                      _uploading ? 'Upload ho raha hai...' : 'Upload karo',
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Roz zyada se zyada 5 videos (free storage ki hifazat '
                    'ke liye).',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
