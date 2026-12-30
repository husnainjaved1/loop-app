import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/demo_banner.dart';
import '../../chat/domain/chat_models.dart';
import '../../chat/presentation/chat_providers.dart';
import '../../social/domain/social_models.dart';
import '../../social/presentation/social_providers.dart';

/// Inbox (Week 4): Messages tab (DM chats) + Notifications tab
/// (follow/like/comment). Dono par unread badge.
class InboxScreen extends ConsumerWidget {
  const InboxScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadMessages = ref.watch(unreadMessagesProvider).value ?? 0;
    final unreadNotifications = ref.watch(unreadCountProvider).value ?? 0;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Inbox'),
          bottom: TabBar(
            tabs: [
              Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Messages'),
                    if (unreadMessages > 0) ...[
                      const SizedBox(width: 6),
                      Badge(label: Text('$unreadMessages')),
                    ],
                  ],
                ),
              ),
              Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Notifications'),
                    if (unreadNotifications > 0) ...[
                      const SizedBox(width: 6),
                      Badge(label: Text('$unreadNotifications')),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        body: const Column(
          children: [
            DemoBanner(),
            Expanded(
              child: TabBarView(
                children: [_MessagesTab(), _NotificationsTab()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MessagesTab extends ConsumerWidget {
  const _MessagesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chats = ref.watch(chatsProvider);
    return chats.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => _ErrorRetry(
        text: 'Messages load nahi hue.',
        onRetry: () => ref.invalidate(chatsProvider),
      ),
      data: (items) => RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(chatsProvider);
          ref.invalidate(unreadMessagesProvider);
          await ref.read(chatsProvider.future);
        },
        child: items.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(
                      'Abhi koi chat nahi hai.\n'
                      'Kisi user ki profile par ja kar Message dabao, '
                      'chat yahan nazar aayegi.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white54),
                    ),
                  ),
                ],
              )
            : ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: items.length,
                itemBuilder: (context, i) => _ChatTile(chat: items[i]),
              ),
      ),
    );
  }
}

class _ChatTile extends ConsumerWidget {
  const _ChatTile({required this.chat});

  final ChatSummary chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final other = chat.otherUser;
    final unread = chat.unreadCount > 0;
    return ListTile(
      leading: CircleAvatar(
        radius: 24,
        backgroundColor: const Color(0xFF232329),
        backgroundImage: other.photoUrl != null && other.photoUrl!.isNotEmpty
            ? NetworkImage(other.photoUrl!)
            : null,
        child: other.photoUrl == null || other.photoUrl!.isEmpty
            ? const Icon(Icons.person, color: Colors.white54)
            : null,
      ),
      title: Text(
        other.displayName.isEmpty
            ? '@${other.username ?? ''}'
            : other.displayName,
        style: TextStyle(
          fontWeight: unread ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      subtitle: Text(
        chat.lastMessage ?? 'Chat shuru karo',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: unread ? Colors.white : Colors.white54,
          fontWeight: unread ? FontWeight.w600 : FontWeight.normal,
        ),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            relativeTime(chat.updatedAt),
            style: const TextStyle(color: Colors.white38, fontSize: 11),
          ),
          if (unread) ...[
            const SizedBox(height: 4),
            Badge(label: Text('${chat.unreadCount}')),
          ],
        ],
      ),
      onTap: () async {
        await context.push('/chat/${chat.id}', extra: chat);
        // Wapas aane par seen/unread taaza karo.
        ref.invalidate(chatsProvider);
        ref.invalidate(unreadMessagesProvider);
      },
    );
  }
}

class _NotificationsTab extends ConsumerWidget {
  const _NotificationsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationsProvider);
    return notifications.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => _ErrorRetry(
        text: 'Notifications load nahi huin.',
        onRetry: () => ref.invalidate(notificationsProvider),
      ),
      data: (items) => RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(notificationsProvider);
          ref.invalidate(unreadCountProvider);
          await ref.read(notificationsProvider.future);
        },
        child: items.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(
                      'Abhi koi notification nahi hai.\n'
                      'Jab koi follow, like ya comment karega '
                      'to yahan nazar aayega.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white54),
                    ),
                  ),
                ],
              )
            : ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: items.length,
                itemBuilder: (context, i) =>
                    _NotificationTile(notification: items[i]),
              ),
      ),
    );
  }
}

class _ErrorRetry extends StatelessWidget {
  const _ErrorRetry({required this.text, required this.onRetry});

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

class _NotificationTile extends ConsumerWidget {
  const _NotificationTile({required this.notification});

  final AppNotification notification;

  IconData get _icon => switch (notification.type) {
    'follow' => Icons.person_add,
    'like' => Icons.favorite,
    'comment' => Icons.comment,
    'live' => Icons.live_tv,
    _ => Icons.alternate_email,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = notification;
    return ListTile(
      leading: Stack(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: const Color(0xFF232329),
            backgroundImage:
                n.fromPhotoUrl != null && n.fromPhotoUrl!.isNotEmpty
                ? NetworkImage(n.fromPhotoUrl!)
                : null,
            child: n.fromPhotoUrl == null || n.fromPhotoUrl!.isEmpty
                ? const Icon(Icons.person, color: Colors.white54)
                : null,
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: CircleAvatar(
              radius: 9,
              backgroundColor: const Color(0xFFFF2D55),
              child: Icon(_icon, size: 11, color: Colors.white),
            ),
          ),
        ],
      ),
      title: Text(n.message, style: const TextStyle(fontSize: 14)),
      subtitle: Text(
        relativeTime(n.createdAt),
        style: const TextStyle(color: Colors.white54, fontSize: 12),
      ),
      trailing: n.isRead
          ? null
          : Container(
              width: 10,
              height: 10,
              decoration: const BoxDecoration(
                color: Color(0xFFFF2D55),
                shape: BoxShape.circle,
              ),
            ),
      onTap: () async {
        if (!n.isRead) {
          try {
            await ref.read(socialRepositoryProvider).markNotificationRead(n.id);
            ref.invalidate(notificationsProvider);
            ref.invalidate(unreadCountProvider);
          } catch (_) {
            // Mark read fail ho to bhi profile khul jaye.
          }
        }
        if (context.mounted) {
          context.push('/user/${n.fromUserId}');
        }
      },
    );
  }
}
