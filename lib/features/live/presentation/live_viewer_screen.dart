import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../data/live_repository.dart';
import '../domain/live_models.dart';
import 'live_chat_overlay.dart';
import 'live_providers.dart';

/// Viewer: host ki video full-screen + live chat + hearts.
/// Demo mode mein gradient + demo chat (asal streaming nahi).
class LiveViewerScreen extends ConsumerStatefulWidget {
  const LiveViewerScreen({super.key, required this.room});

  final LiveRoomInfo room;

  @override
  ConsumerState<LiveViewerScreen> createState() => _LiveViewerScreenState();
}

class _LiveViewerScreenState extends ConsumerState<LiveViewerScreen> {
  final _heartsKey = GlobalKey<FloatingHeartsState>();
  late final LiveRepository _repo;
  Room? _room;
  String? _error;
  bool _connecting = false;
  int _viewerCount = 0;

  bool get _demo => AppConfig.demoMode || !AppConfig.livekitConfigured;

  @override
  void initState() {
    super.initState();
    _repo = ref.read(liveRepositoryProvider);
    _viewerCount = widget.room.viewerCount;
    if (!_demo) {
      _connect();
    }
    // Viewer count best effort (+1 join par, -1 exit par).
    ref
        .read(liveRepositoryProvider)
        .adjustViewerCount(widget.room.id, 1)
        .then((_) {
          if (mounted) setState(() => _viewerCount++);
        });
  }

  Future<void> _connect() async {
    setState(() => _connecting = true);
    try {
      final token = await ref
          .read(liveRepositoryProvider)
          .fetchToken(roomName: widget.room.livekitRoomName, role: 'viewer');
      final room = Room();
      room.addListener(_onRoomUpdate);
      await room.connect(AppConfig.livekitUrl, token);
      if (!mounted) {
        await room.disconnect();
        room.dispose();
        return;
      }
      setState(() {
        _room = room;
        _connecting = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _connecting = false;
          _error =
              'Live se connect nahi ho saka. '
              'Internet check karke dobara try karo.';
        });
      }
    }
  }

  void _onRoomUpdate() {
    if (mounted) setState(() {});
  }

  VideoTrack? get _hostTrack {
    final room = _room;
    if (room == null) return null;
    for (final participant in room.remoteParticipants.values) {
      if (participant.identity != widget.room.hostId) continue;
      for (final publication in participant.videoTrackPublications) {
        final track = publication.track;
        if (track != null && !publication.muted) return track;
      }
    }
    // Host identity match na ho to pehla remote video dikha do.
    for (final participant in room.remoteParticipants.values) {
      for (final publication in participant.videoTrackPublications) {
        final track = publication.track;
        if (track != null && !publication.muted) return track;
      }
    }
    return null;
  }

  @override
  void dispose() {
    _repo.adjustViewerCount(widget.room.id, -1);
    final room = _room;
    if (room != null) {
      room.removeListener(_onRoomUpdate);
      room.disconnect();
      room.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final room = widget.room;
    final track = _hostTrack;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (track != null)
            VideoTrackRenderer(track, fit: VideoViewFit.cover)
          else
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF311B92), Color(0xFF880E4F)],
                ),
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 44,
                      backgroundImage: room.hostPhotoUrl != null
                          ? NetworkImage(room.hostPhotoUrl!)
                          : null,
                      child: room.hostPhotoUrl == null
                          ? const Icon(Icons.person, size: 44)
                          : null,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _demo
                          ? 'DEMO LIVE — asal streaming keys ke saath hogi'
                          : _connecting
                          ? 'Live se connect ho raha hai...'
                          : 'Host ki video ka intezar hai...',
                      style: const TextStyle(color: Colors.white70),
                      textAlign: TextAlign.center,
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Text(
                          _error!,
                          style: const TextStyle(color: Colors.redAccent),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: _connect,
                        child: const Text('Dobara try karo'),
                      ),
                    ],
                  ],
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
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                        onPressed: () => context.pop(),
                      ),
                      CircleAvatar(
                        backgroundImage: room.hostPhotoUrl != null
                            ? NetworkImage(room.hostPhotoUrl!)
                            : null,
                        child: room.hostPhotoUrl == null
                            ? const Icon(Icons.person)
                            : null,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '@${room.hostUsername ?? 'loop_user'}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (room.title.isNotEmpty)
                              Text(
                                room.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white70),
                              ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'LIVE',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Chip(
                        avatar: const Icon(Icons.remove_red_eye, size: 16),
                        label: Text('$_viewerCount'),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(child: LiveChatOverlay(room: room)),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FloatingHearts(key: _heartsKey),
                          IconButton.filled(
                            onPressed: () => _heartsKey.currentState?.spawn(),
                            icon: const Icon(Icons.favorite),
                            tooltip: 'Heart bhejo',
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.pinkAccent,
                            ),
                          ),
                        ],
                      ),
                    ],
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
