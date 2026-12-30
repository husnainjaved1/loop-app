import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/presentation/auth_providers.dart';
import '../../video/domain/video_post.dart';
import '../domain/social_models.dart';
import 'social_providers.dart';

/// Comments bottom sheet (Week 3): list, comment post (max 1000),
/// apna comment delete. [onCountChanged] feed ka count sync karta hai.
Future<void> showCommentsSheet(
  BuildContext context, {
  required VideoPost video,
  void Function(int delta)? onCountChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF16161A),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (_) =>
        _CommentsSheet(video: video, onCountChanged: onCountChanged),
  );
}

class _CommentsSheet extends ConsumerStatefulWidget {
  const _CommentsSheet({required this.video, this.onCountChanged});

  final VideoPost video;
  final void Function(int delta)? onCountChanged;

  @override
  ConsumerState<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends ConsumerState<_CommentsSheet> {
  final _controller = TextEditingController();
  List<VideoComment> _comments = [];
  bool _loading = true;
  bool _posting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final comments = await ref
          .read(socialRepositoryProvider)
          .fetchComments(widget.video.id);
      if (!mounted) return;
      setState(() {
        _comments = comments;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Comments load nahi hue. Dobara try karo.';
      });
    }
  }

  Future<void> _post() async {
    final me = ref.read(authStateProvider).value;
    final body = _controller.text.trim();
    if (me == null || body.isEmpty || _posting) return;
    if (body.length > 1000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Comment 1000 characters se lamba hai.')),
      );
      return;
    }
    setState(() => _posting = true);
    try {
      final comment = await ref
          .read(socialRepositoryProvider)
          .addComment(video: widget.video, me: me, body: body);
      if (!mounted) return;
      setState(() {
        _comments = [..._comments, comment];
        _posting = false;
      });
      _controller.clear();
      widget.onCountChanged?.call(1);
    } catch (_) {
      if (!mounted) return;
      setState(() => _posting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Comment nahi gaya, dobara try karo.')),
      );
    }
  }

  Future<void> _delete(VideoComment comment) async {
    final previous = _comments;
    setState(() {
      _comments = _comments.where((c) => c.id != comment.id).toList();
    });
    widget.onCountChanged?.call(-1);
    try {
      await ref.read(socialRepositoryProvider).deleteComment(comment.id);
    } catch (_) {
      if (!mounted) return;
      setState(() => _comments = previous);
      widget.onCountChanged?.call(1);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Comment delete nahi hua.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(authStateProvider).value;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                '${_comments.length} comments',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const Divider(height: 1, color: Colors.white12),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _error!,
                            style: const TextStyle(color: Colors.white60),
                          ),
                          TextButton(
                            onPressed: _load,
                            child: const Text('Dobara try karo'),
                          ),
                        ],
                      ),
                    )
                  : _comments.isEmpty
                  ? const Center(
                      child: Text(
                        'Abhi koi comment nahi.\nPehla comment tum karo!',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white54),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: _comments.length,
                      itemBuilder: (context, index) {
                        final c = _comments[index];
                        final mine = me != null && c.userId == me.uid;
                        return ListTile(
                          leading: GestureDetector(
                            onTap: () => context.push('/user/${c.userId}'),
                            child: CircleAvatar(
                              radius: 18,
                              backgroundColor: const Color(0xFF232329),
                              backgroundImage:
                                  c.photoUrl != null && c.photoUrl!.isNotEmpty
                                  ? NetworkImage(c.photoUrl!)
                                  : null,
                              child: c.photoUrl == null || c.photoUrl!.isEmpty
                                  ? const Icon(
                                      Icons.person,
                                      size: 18,
                                      color: Colors.white54,
                                    )
                                  : null,
                            ),
                          ),
                          title: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  '@${c.username ?? 'loop_user'}',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: Colors.white60,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                relativeTime(c.createdAt),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.white38,
                                ),
                              ),
                            ],
                          ),
                          subtitle: Text(
                            c.body,
                            style: const TextStyle(
                              fontSize: 14,
                              color: Colors.white,
                            ),
                          ),
                          trailing: mine
                              ? IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    size: 20,
                                    color: Colors.white38,
                                  ),
                                  tooltip: 'Comment delete karo',
                                  onPressed: () => _delete(c),
                                )
                              : null,
                        );
                      },
                    ),
            ),
            const Divider(height: 1, color: Colors.white12),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      maxLength: 1000,
                      minLines: 1,
                      maxLines: 3,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _post(),
                      decoration: InputDecoration(
                        hintText: 'Comment likho...',
                        counterText: '',
                        filled: true,
                        fillColor: const Color(0xFF232329),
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
                  IconButton(
                    icon: _posting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send, color: Color(0xFFFF2D55)),
                    tooltip: 'Comment bhejo',
                    onPressed: _posting ? null : _post,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
