import 'dart:async';

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import '../../video/domain/video_post.dart';

/// Camera recording screen — Create flow ka "Record karo" option.
/// Preview, front/back switch, record start/stop, max 60 second par
/// auto-stop (free-tier quota rule). Record ho jaye to XFile wapas
/// Create screen ko milta hai, wahan wahi preview + caption + upload
/// flow chalta hai jo gallery video ka hai.
///
/// Camera na mile / permission na ho (web, demo, emulator) to wazeh
/// message + gallery fallback ka button.
class RecordScreen extends StatefulWidget {
  const RecordScreen({super.key, this.camerasLoader});

  /// Test ke liye injectable; asal mein availableCameras chalta hai.
  final Future<List<CameraDescription>> Function()? camerasLoader;

  @override
  State<RecordScreen> createState() => _RecordScreenState();
}

class _RecordScreenState extends State<RecordScreen> {
  List<CameraDescription> _cameras = const [];
  CameraController? _controller;
  bool _loading = true;
  bool _recording = false;
  bool _busy = false;
  String? _error;
  int _elapsedSec = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _initCamera() async {
    try {
      final cameras = await (widget.camerasLoader ?? availableCameras)();
      if (!mounted) return;
      if (cameras.isEmpty) {
        setState(() {
          _loading = false;
          _error =
              'Is device par camera nahi mila. Gallery se video '
              'chun kar upload kar lo.';
        });
        return;
      }
      _cameras = cameras;
      // Front camera pehle (TikTok style), na ho to pehla wala.
      final first = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      await _startController(first);
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.code == 'CameraAccessDenied'
            ? 'Camera permission nahi mili. Settings mein Loop ko '
                  'camera permission do, ya gallery se video chun lo.'
            : 'Camera khul nahi saka. Gallery se video chun lo.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Camera khul nahi saka. Gallery se video chun lo.';
      });
    }
  }

  Future<void> _startController(CameraDescription camera) async {
    final old = _controller;
    final controller = CameraController(
      camera,
      ResolutionPreset.high,
      enableAudio: true,
    );
    _controller = controller;
    await controller.initialize();
    await old?.dispose();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = null;
    });
  }

  Future<void> _switchCamera() async {
    if (_busy || _recording || _cameras.length < 2) return;
    final current = _controller?.description;
    final next = _cameras.firstWhere(
      (c) => c.lensDirection != current?.lensDirection,
      orElse: () => _cameras.first,
    );
    setState(() => _busy = true);
    try {
      await _startController(next);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Camera switch nahi hua. Dobara try karo.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleRecord() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized || _busy) {
      return;
    }
    if (_recording) {
      await _stopRecording();
      return;
    }
    setState(() => _busy = true);
    try {
      await controller.startVideoRecording();
      if (!mounted) return;
      setState(() {
        _recording = true;
        _elapsedSec = 0;
      });
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _elapsedSec++);
        if (_elapsedSec >= VideoLimits.maxDurationSec) {
          _stopRecording();
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Recording start nahi hui. Dobara try karo.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _stopRecording() async {
    final controller = _controller;
    if (controller == null || !_recording) return;
    _timer?.cancel();
    setState(() {
      _recording = false;
      _busy = true;
    });
    try {
      final file = await controller.stopVideoRecording();
      if (!mounted) return;
      Navigator.pop(context, file);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Recording save nahi hui. Dobara try karo.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _elapsedLabel {
    final m = (_elapsedSec ~/ 60).toString().padLeft(2, '0');
    final s = (_elapsedSec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text('Video record karo'),
        actions: [
          if (_cameras.length > 1 && _error == null)
            IconButton(
              onPressed: _busy || _recording ? null : _switchCamera,
              icon: const Icon(Icons.cameraswitch_outlined),
              tooltip: 'Camera badlo',
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.videocam_off_outlined,
                      size: 64,
                      color: Colors.white24,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('Gallery se video chuno'),
                    ),
                  ],
                ),
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: controller != null && controller.value.isInitialized
                      ? Center(
                          child: AspectRatio(
                            aspectRatio: controller.value.aspectRatio,
                            child: CameraPreview(controller),
                          ),
                        )
                      : const Center(child: CircularProgressIndicator()),
                ),
                if (_recording)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(
                            color: Colors.redAccent,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$_elapsedLabel / '
                          '00:${VideoLimits.maxDurationSec}',
                          style: const TextStyle(color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Column(
                    children: [
                      GestureDetector(
                        onTap: _busy ? null : _toggleRecord,
                        child: Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 4),
                          ),
                          child: Center(
                            child: Container(
                              width: _recording ? 30 : 58,
                              height: _recording ? 30 : 58,
                              decoration: BoxDecoration(
                                color: Colors.redAccent,
                                borderRadius: BorderRadius.circular(
                                  _recording ? 6 : 29,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _recording
                            ? 'Rokne ke liye dabao'
                            : 'Record karne ke liye dabao '
                                  '(max ${VideoLimits.maxDurationSec} second)',
                        style: const TextStyle(color: Colors.white60),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
