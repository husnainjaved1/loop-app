import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/presentation/auth_providers.dart';
import '../domain/live_models.dart';
import 'live_providers.dart';

/// Live room ke neeche chat + hearts (host aur viewer dono screens
/// yehi istemal karte hain). Messages realtime stream se aate hain;
/// hearts sirf local animation hai, DB mein kuch nahi jata.
class LiveChatOverlay extends ConsumerStatefulWidget {
  const LiveChatOverlay({super.key, required this.room});

  final LiveRoomInfo room;

  @override
  ConsumerState<LiveChatOverlay> createState() => _LiveChatOverlayState();
}

class _LiveChatOverlayState extends ConsumerState<LiveChatOverlay> {
  final _input = TextEditingController();
  final List<LiveChatMessage> _messages = [];
  final Set<String> _seenIds = {};
  StreamSubscription<LiveChatMessage>? _sub;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = ref.read(liveRepositoryProvider);
    try {
      final history = await repo.fetchChat(widget.room.id);
      if (!mounted) return;
      setState(() {
        for (final message in history) {
          if (_seenIds.add(message.id)) _messages.add(message);
        }
      });
    } catch (_) {
      // History na mile to bhi realtime chalega.
    }
    _sub = repo.watchChat(widget.room.id).listen((message) {
      if (!mounted) return;
      setState(() {
        if (_seenIds.add(message.id)) {
          _messages.add(message);
          if (_messages.length > 100) {
            _messages.removeRange(0, _messages.length - 100);
          }
        }
      });
    });
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    final me = ref.read(authStateProvider).value;
    if (text.isEmpty || me == null || _sending) return;
    setState(() => _sending = true);
    try {
      final message = await ref
          .read(liveRepositoryProvider)
          .sendChat(roomId: widget.room.id, me: me, body: text);
      _input.clear();
      if (mounted && _seenIds.add(message.id)) {
        setState(() => _messages.add(message));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Message nahi gaya, dobara try karo')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visible = _messages.length > 30
        ? _messages.sublist(_messages.length - 30)
        : _messages;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 220),
          child: ListView.builder(
            shrinkWrap: true,
            reverse: true,
            itemCount: visible.length,
            itemBuilder: (context, index) {
              final message = visible[visible.length - 1 - index];
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: RichText(
                  text: TextSpan(
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      shadows: [Shadow(blurRadius: 4, color: Colors.black)],
                    ),
                    children: [
                      TextSpan(
                        text: '@${message.username ?? 'loop_user'} ',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.white70,
                        ),
                      ),
                      TextSpan(text: message.body),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _input,
                maxLength: 500,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Comment likho...',
                  hintStyle: const TextStyle(color: Colors.white60),
                  counterText: '',
                  filled: true,
                  fillColor: Colors.black45,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                ),
                onSubmitted: (_) => _send(),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              onPressed: _sending ? null : _send,
              icon: const Icon(Icons.send),
              tooltip: 'Bhejo',
            ),
          ],
        ),
      ],
    );
  }
}

/// Tap par upar urte hue hearts (sirf local animation).
class FloatingHearts extends StatefulWidget {
  const FloatingHearts({super.key});

  @override
  State<FloatingHearts> createState() => FloatingHeartsState();
}

class FloatingHeartsState extends State<FloatingHearts>
    with TickerProviderStateMixin {
  final List<_Heart> _hearts = [];
  final _random = Random();
  int _seq = 0;

  void spawn() {
    final id = _seq++;
    final controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    final heart = _Heart(
      id: id,
      controller: controller,
      drift: (_random.nextDouble() - 0.5) * 70,
      size: 26 + _random.nextDouble() * 18,
      color: [
        Colors.pinkAccent,
        Colors.redAccent,
        Colors.purpleAccent,
        Colors.orangeAccent,
      ][_random.nextInt(4)],
    );
    setState(() => _hearts.add(heart));
    controller.forward().whenComplete(() {
      controller.dispose();
      if (mounted) setState(() => _hearts.removeWhere((h) => h.id == id));
    });
  }

  @override
  void dispose() {
    for (final heart in _hearts) {
      heart.controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        width: 90,
        height: 280,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (final heart in _hearts)
              AnimatedBuilder(
                animation: heart.controller,
                builder: (context, _) {
                  final t = Curves.easeOut.transform(heart.controller.value);
                  return Positioned(
                    bottom: t * 240,
                    left: 30 + heart.drift * t,
                    child: Opacity(
                      opacity: (1 - t).clamp(0, 1),
                      child: Icon(
                        Icons.favorite,
                        color: heart.color,
                        size: heart.size * (0.7 + 0.3 * t),
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _Heart {
  const _Heart({
    required this.id,
    required this.controller,
    required this.drift,
    required this.size,
    required this.color,
  });

  final int id;
  final AnimationController controller;
  final double drift;
  final double size;
  final Color color;
}
