import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/live_repository.dart';
import '../domain/live_models.dart';
import 'live_chat_overlay.dart';
import 'live_providers.dart';

/// Host: title likho, camera preview, Start LIVE, End button.
/// 30 minute ki limit hai (LiveKit free sirf 5,000 min/month) —
/// 25 minute par warning, 30 par auto-end.
class LiveHostScreen extends ConsumerStatefulWidget {
  const LiveHostScreen({super.key});

  @override
  ConsumerState<LiveHostScreen> createState() => _LiveHostScreenState();
}

class _LiveHostScreenState extends ConsumerState<LiveHostScreen> {
  final _title = TextEditingController();
  final _heartsKey = GlobalKey<FloatingHeartsState>();
  late final LiveRepository _repo;
  LocalVideoTrack? _previewTrack;
  Room? _room;
  LiveRoomInfo? _liveRoom;
  Timer? _timer;
  Duration _elapsed = Duration.zero;
  bool _starting = false;
  bool _warned = false;
  String? _error;

  bool get _demo => AppConfig.demoMode || !AppConfig.livekitConfigured;
  bool get _isLive => _room != null && _liveRoom != null;

  @override
  void initState() {
    super.initState();
    _repo = ref.read(liveRepositoryProvider);
    if (!_demo) _startPreview();
  }

  Future<void> _startPreview() async {
    try {
      // Camera permission yahin mangi jati hai (browser/phone prompt).
      final track = await LocalVideoTrack.createCameraTrack();
      if (!mounted) {
        await track.stop();
        return;
      }
      setState(() => _previewTrack = track);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Camera nahi khula. Permission allow karo aur '
              'dobara try karo.',
        );
      }
    }
  }

  Future<void> _goLive() async {
    final me = ref.read(authStateProvider).value;
    if (me == null || _starting) return;
    if (_demo) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Demo mode mein asal LIVE nahi hoti. '
            'Supabase + LiveKit keys ke saath app chalao.',
          ),
        ),
      );
      return;
    }
    setState(() {
      _starting = true;
      _error = null;
    });
    LiveRoomInfo? created;
    try {
      final repo = ref.read(liveRepositoryProvider);
      created = await repo.createRoom(host: me, title: _title.text);
      final token = await repo.fetchToken(
        roomName: created.livekitRoomName,
        role: 'host',
      );
      final room = Room();
      room.addListener(_onRoomUpdate);
      await room.connect(AppConfig.livekitUrl, token);
      final local = room.localParticipant;
      if (local == null) throw Exception('Room connect nahi hua');
      final preview = _previewTrack;
      if (preview != null) {
        await local.publishVideoTrack(preview);
      } else {
        await local.setCameraEnabled(true);
      }
      await local.setMicrophoneEnabled(true);
      if (!mounted) {
        await room.disconnect();
        room.dispose();
        await repo.endRoom(created.id);
        return;
      }
      setState(() {
        _room = room;
        _liveRoom = created;
        _starting = false;
        _elapsed = Duration.zero;
        _warned = false;
      });
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _elapsed += const Duration(seconds: 1));
        if (!_warned &&
            _elapsed >=
                AppConfig.maxLiveDuration - const Duration(minutes: 5)) {
          _warned = true;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Sirf 5 minute reh gaye hain — free minutes bachane '
                'ke liye live 30 minute par khud band ho jayegi.',
              ),
            ),
          );
        }
        if (_elapsed >= AppConfig.maxLiveDuration) {
          _endLive(auto: true);
        }
      });
    } catch (_) {
      // Aadha setup reh jaye to room band kar do taake list mein
      // khaali live na dikhe.
      if (created != null) {
        try {
          await ref.read(liveRepositoryProvider).endRoom(created.id);
        } catch (_) {}
      }
      if (mounted) {
        setState(() {
          _starting = false;
          _error =
              'LIVE shuru nahi ho saki. Camera/mic permission aur '
              'internet check karke dobara try karo.';
        });
      }
    }
  }

  void _onRoomUpdate() {
    if (mounted) setState(() {});
  }

  Future<void> _endLive({bool auto = false}) async {
    _timer?.cancel();
    final room = _room;
    final liveRoom = _liveRoom;
    setState(() {
      _room = null;
      _liveRoom = null;
      _previewTrack = null;
    });
    if (room != null) {
      room.removeListener(_onRoomUpdate);
      await room.disconnect();
      room.dispose();
    }
    if (liveRoom != null) {
      try {
        await ref.read(liveRepositoryProvider).endRoom(liveRoom.id);
      } catch (_) {}
      ref.invalidate(liveRoomsProvider);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          auto
              ? '30 minute ho gaye, LIVE band kar di gayi (free minutes).'
              : 'LIVE khatam ho gayi.',
        ),
      ),
    );
    context.pop();
  }

  String get _elapsedLabel {
    final m = _elapsed.inMinutes.toString().padLeft(2, '0');
    final s = (_elapsed.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s / 30:00';
  }

  @override
  void dispose() {
    _timer?.cancel();
    _title.dispose();
    final room = _room;
    final liveRoom = _liveRoom;
    if (room != null) {
      room.removeListener(_onRoomUpdate);
      room.disconnect();
      room.dispose();
    } else {
      _previewTrack?.stop();
    }
    if (liveRoom != null) {
      // Screen band = live band (best effort, await nahi kar sakte).
      _repo.endRoom(liveRoom.id);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final preview = _previewTrack;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (preview != null)
            VideoTrackRenderer(
              preview,
              fit: VideoViewFit.cover,
              mirrorMode: VideoViewMirrorMode.mirror,
            )
          else
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF311B92), Color(0xFF004D40)],
                ),
              ),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    _demo
                        ? 'DEMO MODE — asal camera/LIVE keys ke saath hogi'
                        : 'Camera preview load ho raha hai...',
                    style: const TextStyle(color: Colors.white70),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: _isLive ? null : () => context.pop(),
                      ),
                      const Text(
                        'Go LIVE',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      if (_isLive) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.red,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'LIVE $_elapsedLabel',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (!_isLive)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      children: [
                        TextField(
                          controller: _title,
                          maxLength: 120,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            hintText: 'Live ka title likho...',
                            hintStyle: const TextStyle(color: Colors.white60),
                            counterText: '',
                            filled: true,
                            fillColor: Colors.black45,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Ek live zyada se zyada 30 minute ki hogi — '
                          'LiveKit free plan mein sirf 5,000 minutes/month '
                          'milte hain, is liye minutes bachana zaroori hai.',
                          style: TextStyle(color: Colors.white70, fontSize: 13),
                          textAlign: TextAlign.center,
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            _error!,
                            style: const TextStyle(color: Colors.redAccent),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ],
                    ),
                  ),
                const Spacer(),
                if (_isLive && _liveRoom != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(child: LiveChatOverlay(room: _liveRoom!)),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FloatingHearts(key: _heartsKey),
                            IconButton.filled(
                              onPressed: () => _heartsKey.currentState?.spawn(),
                              icon: const Icon(Icons.favorite),
                              tooltip: 'Heart',
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.pinkAccent,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: SizedBox(
                    width: double.infinity,
                    child: _isLive
                        ? FilledButton.icon(
                            onPressed: () => _endLive(),
                            icon: const Icon(Icons.stop_circle),
                            label: const Text('LIVE khatam karo'),
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.red,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                          )
                        : FilledButton.icon(
                            onPressed: _starting ? null : _goLive,
                            icon: _starting
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.live_tv),
                            label: Text(
                              _starting
                                  ? 'LIVE shuru ho rahi hai...'
                                  : 'LIVE shuru karo',
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.red,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
