import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/presentation/auth_providers.dart';
import '../../social/presentation/social_providers.dart';
import '../domain/chat_models.dart';
import 'chat_providers.dart';

/// Chat screen (Week 4): bubbles, seen tick, realtime naye messages,
/// chat khulte hi doosray ke messages seen.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.chatId, this.summary});

  final String chatId;

  /// Inbox/profile se aaye to saath milta hai; warna chats list se dhoondte hain.
  final ChatSummary? summary;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  List<ChatMessage> _messages = [];
  ChatSummary? _summary;
  bool _loading = true;
  bool _sending = false;
  String? _error;
  StreamSubscription<ChatMessage>? _sub;

  @override
  void initState() {
    super.initState();
    _summary = widget.summary;
    _load();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final me = ref.read(authStateProvider).value;
    final repo = ref.read(chatRepositoryProvider);
    try {
      if (_summary == null && me != null) {
        final chats = await repo.fetchChats(me.uid);
        for (final c in chats) {
          if (c.id == widget.chatId) _summary = c;
        }
      }
      final messages = await repo.fetchMessages(widget.chatId);
      if (!mounted) return;
      setState(() {
        _messages = messages;
        _loading = false;
      });
      _scrollToBottom(jump: true);
      if (me != null) {
        await repo.markSeen(chatId: widget.chatId, userId: me.uid);
        ref.invalidate(chatsProvider);
        ref.invalidate(unreadMessagesProvider);
      }
      _sub = repo.watchMessages(widget.chatId).listen(_onRealtime);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Chat load nahi hui.';
      });
    }
  }

  void _onRealtime(ChatMessage message) {
    if (!mounted) return;
    final me = ref.read(authStateProvider).value;
    setState(() {
      final i = _messages.indexWhere((m) => m.id == message.id);
      if (i >= 0) {
        _messages[i] = message; // seen update
      } else {
        _messages = [..._messages, message];
      }
    });
    _scrollToBottom();
    // Chat khuli hai to doosray ka naya message foran seen.
    if (me != null && message.senderId != me.uid && !message.seen) {
      ref
          .read(chatRepositoryProvider)
          .markSeen(chatId: widget.chatId, userId: me.uid)
          .catchError((_) {});
      ref.invalidate(chatsProvider);
      ref.invalidate(unreadMessagesProvider);
    }
  }

  void _scrollToBottom({bool jump = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      if (jump) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      } else {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send() async {
    final otherId = _summary?.otherUser.uid;
    final blocked = ref.read(blockedIdsProvider).value ?? const <String>{};
    if (otherId != null && blocked.contains(otherId)) return;
    final text = _input.text.trim();
    final me = ref.read(authStateProvider).value;
    if (text.isEmpty || me == null || _sending) return;
    setState(() => _sending = true);
    _input.clear();
    try {
      final message = await ref
          .read(chatRepositoryProvider)
          .sendMessage(
            chatId: widget.chatId,
            senderId: me.uid,
            body: text,
          );
      if (!mounted) return;
      // Realtime se pehle aa gaya ho to duplicate na bane.
      if (!_messages.any((m) => m.id == message.id)) {
        setState(() => _messages = [..._messages, message]);
      }
      _scrollToBottom();
      ref.invalidate(chatsProvider);
    } catch (_) {
      if (!mounted) return;
      _input.text = text;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Message nahi gaya, dobara try karo.')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String _time(DateTime? t) {
    if (t == null) return '';
    final local = t.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(authStateProvider).value;
    final other = _summary?.otherUser;
    final blockedIds =
        ref.watch(blockedIdsProvider).value ?? const <String>{};
    final isBlocked = other != null && blockedIds.contains(other.uid);
    // Apne aakhri message ke neeche Seen tick.
    String? lastOwnId;
    for (final m in _messages.reversed) {
      if (m.senderId == me?.uid) {
        lastOwnId = m.id;
        break;
      }
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: InkWell(
          onTap: other == null
              ? null
              : () => context.push('/user/${other.uid}'),
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: const Color(0xFF232329),
                backgroundImage:
                    other?.photoUrl != null && other!.photoUrl!.isNotEmpty
                    ? NetworkImage(other.photoUrl!)
                    : null,
                child: other?.photoUrl == null || other!.photoUrl!.isEmpty
                    ? const Icon(Icons.person, size: 20, color: Colors.white54)
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      other?.displayName.isNotEmpty == true
                          ? other!.displayName
                          : '@${other?.username ?? 'chat'}',
                      style: const TextStyle(fontSize: 16),
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (other?.username != null)
                      Text(
                        '@${other!.username}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white60,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(child: _body(me?.uid, lastOwnId)),
          if (isBlocked)
            Container(
              width: double.infinity,
              color: const Color(0xFF2A1A1A),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: const Row(
                children: [
                  Icon(Icons.block, size: 18, color: Colors.redAccent),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tum ne is user ko block kiya hua hai, '
                      'message nahi bhej sakte.',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
                ],
              ),
            ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      enabled: !isBlocked,
                      maxLength: 2000,
                      maxLines: 4,
                      minLines: 1,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: 'Message likho...',
                        counterText: '',
                        filled: true,
                        fillColor: const Color(0xFF1C1C22),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sending || isBlocked ? null : _send,
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(String? myId, String? lastOwnId) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: const TextStyle(color: Colors.white60)),
            TextButton(
              onPressed: () {
                setState(() {
                  _loading = true;
                  _error = null;
                });
                _load();
              },
              child: const Text('Dobara try karo'),
            ),
          ],
        ),
      );
    }
    if (_messages.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'Abhi koi message nahi hai.\nPehla message tum bhejo!',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white54),
          ),
        ),
      );
    }
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      itemCount: _messages.length,
      itemBuilder: (context, i) {
        final m = _messages[i];
        final mine = m.senderId == myId;
        return Column(
          crossAxisAlignment: mine
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            Container(
              margin: const EdgeInsets.only(bottom: 2),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.75,
              ),
              decoration: BoxDecoration(
                gradient: mine
                    ? const LinearGradient(
                        colors: [Color(0xFF7C4DFF), Color(0xFFFF2D55)],
                      )
                    : null,
                color: mine ? null : const Color(0xFF232329),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(mine ? 18 : 4),
                  bottomRight: Radius.circular(mine ? 4 : 18),
                ),
              ),
              child: Text(m.body, style: const TextStyle(fontSize: 15)),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 8, left: 4, right: 4),
              child: Text(
                mine && m.id == lastOwnId
                    ? '${_time(m.createdAt)} · ${m.seen ? 'Seen' : 'Bheja gaya'}'
                    : _time(m.createdAt),
                style: const TextStyle(fontSize: 11, color: Colors.white38),
              ),
            ),
          ],
        );
      },
    );
  }
}
