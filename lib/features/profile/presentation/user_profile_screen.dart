import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/domain/app_user.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../chat/presentation/chat_providers.dart';
import '../../social/presentation/follow_button.dart';
import '../../social/presentation/safety_actions.dart';
import '../../social/presentation/social_providers.dart';
import '../../video/presentation/video_grid.dart';

/// Doosray user ki profile (Week 3): avatar, @username, bio, counts,
/// Follow button, us ki videos grid. Feed/discover/inbox se khulti hai.
class UserProfileScreen extends ConsumerStatefulWidget {
  const UserProfileScreen({super.key, required this.userId});

  final String userId;

  @override
  ConsumerState<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends ConsumerState<UserProfileScreen> {
  int? _followersDelta;

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(userProfileProvider(widget.userId));
    final following = ref.watch(followingIdsProvider).value ?? const {};
    final me = ref.watch(authStateProvider).value;
    final isMe = me?.uid == widget.userId;
    final isFollowing = following.contains(widget.userId);
    final blockedIds = ref.watch(blockedIdsProvider).value ?? const <String>{};
    final isBlocked = blockedIds.contains(widget.userId);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          profile.value?.username != null
              ? '@${profile.value!.username}'
              : 'Profile',
        ),
        actions: [
          if (!isMe && profile.value != null)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert),
              tooltip: 'Report / block',
              onSelected: (action) async {
                final label = '@${profile.value!.username ?? 'loop_user'}';
                if (action == 'report') {
                  await showReportSheet(
                    context,
                    targetType: 'user',
                    targetId: widget.userId,
                    targetLabel: label,
                  );
                } else if (action == 'block') {
                  await confirmBlockUser(
                    context,
                    ref,
                    targetId: widget.userId,
                    targetLabel: label,
                  );
                } else if (action == 'unblock') {
                  await unblockUser(
                    context,
                    ref,
                    targetId: widget.userId,
                    targetLabel: label,
                  );
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'report',
                  child: Text('User report karo'),
                ),
                PopupMenuItem(
                  value: isBlocked ? 'unblock' : 'block',
                  child: Text(isBlocked ? 'Unblock karo' : 'Block karo'),
                ),
              ],
            ),
        ],
      ),
      body: profile.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => _Retry(
          text: 'Profile load nahi hui.',
          onRetry: () => ref.invalidate(userProfileProvider(widget.userId)),
        ),
        data: (user) {
          if (user == null) {
            return const Center(
              child: Text(
                'Ye user nahi mila.',
                style: TextStyle(color: Colors.white60),
              ),
            );
          }
          return SingleChildScrollView(
            child: Column(
              children: [
                const SizedBox(height: 20),
                CircleAvatar(
                  radius: 44,
                  backgroundColor: const Color(0xFF232329),
                  backgroundImage:
                      user.photoUrl != null && user.photoUrl!.isNotEmpty
                      ? NetworkImage(user.photoUrl!)
                      : null,
                  child: user.photoUrl == null || user.photoUrl!.isEmpty
                      ? const Icon(
                          Icons.person,
                          size: 48,
                          color: Colors.white54,
                        )
                      : null,
                ),
                const SizedBox(height: 12),
                Text(
                  user.displayName.isEmpty
                      ? '@${user.username ?? ''}'
                      : user.displayName,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '@${user.username ?? ''}',
                  style: const TextStyle(color: Colors.white60),
                ),
                if (user.bio.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Text(user.bio, textAlign: TextAlign.center),
                  ),
                ],
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _Count(label: 'Following', value: user.followingCount),
                    const SizedBox(width: 40),
                    _Count(
                      label: 'Followers',
                      value: user.followersCount + (_followersDelta ?? 0),
                    ),
                    const SizedBox(width: 40),
                    _Count(label: 'Likes', value: user.likesCount),
                  ],
                ),
                if (!isMe && isBlocked) ...[
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.block,
                          size: 40,
                          color: Colors.white38,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Tum ne is user ko block kiya hua hai.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white60),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: () => unblockUser(
                            context,
                            ref,
                            targetId: user.uid,
                            targetLabel: '@${user.username ?? 'loop_user'}',
                          ),
                          child: const Text('Unblock karo'),
                        ),
                      ],
                    ),
                  ),
                ] else if (!isMe) ...[
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Row(
                      children: [
                        Expanded(
                          child: FollowButton(
                            targetId: user.uid,
                            initiallyFollowing: isFollowing,
                            onChanged: (nowFollowing) {
                              setState(() {
                                _followersDelta =
                                    (nowFollowing ? 1 : 0) -
                                    (isFollowing ? 1 : 0);
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: _MessageButton(other: user)),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                const Divider(height: 1, color: Colors.white12),
                if (isBlocked && !isMe)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(
                      'Blocked user ki videos nahi dikhti.',
                      style: TextStyle(color: Colors.white54),
                    ),
                  )
                else
                  VideoGrid(
                    userId: user.uid,
                    emptyText: 'Is user ne abhi koi video nahi dali.',
                  ),
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Message button: maujooda 1-1 chat kholo ya nayi banao (Week 4).
class _MessageButton extends ConsumerStatefulWidget {
  const _MessageButton({required this.other});

  final AppUser other;

  @override
  ConsumerState<_MessageButton> createState() => _MessageButtonState();
}

class _MessageButtonState extends ConsumerState<_MessageButton> {
  bool _busy = false;

  Future<void> _open() async {
    final me = ref.read(authStateProvider).value;
    if (me == null || _busy) return;
    setState(() => _busy = true);
    try {
      final chat = await ref
          .read(chatRepositoryProvider)
          .openChat(me: me, other: widget.other);
      if (!mounted) return;
      ref.invalidate(chatsProvider);
      await context.push('/chat/${chat.id}', extra: chat);
      ref.invalidate(chatsProvider);
      ref.invalidate(unreadMessagesProvider);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chat nahi khuli, dobara try karo.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: _busy ? null : _open,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(44),
        foregroundColor: Colors.white,
        side: const BorderSide(color: Colors.white24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      icon: const Icon(Icons.chat_bubble_outline, size: 18),
      label: const Text('Message'),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          '$value',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        Text(label, style: const TextStyle(color: Colors.white60)),
      ],
    );
  }
}

class _Retry extends StatelessWidget {
  const _Retry({required this.text, required this.onRetry});

  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, style: const TextStyle(color: Colors.white60)),
          TextButton(onPressed: onRetry, child: const Text('Dobara try karo')),
        ],
      ),
    );
  }
}
