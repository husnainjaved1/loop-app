import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/notifications/push_providers.dart';
import '../../../core/widgets/demo_banner.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../social/presentation/safety_actions.dart';
import '../../social/presentation/social_providers.dart';

/// Settings (Hafta 6 polish): edit profile, blocked list, logout,
/// app version aur demo mode indicator — sab ek jagah.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).value;
    final blockedCount = ref.watch(blockedIdsProvider).value?.length;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: Column(
        children: [
          const DemoBanner(),
          Expanded(
            child: ListView(
              children: [
                if (user != null)
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: const Color(0xFF232329),
                      backgroundImage:
                          user.photoUrl != null && user.photoUrl!.isNotEmpty
                          ? NetworkImage(user.photoUrl!)
                          : null,
                      child: user.photoUrl == null || user.photoUrl!.isEmpty
                          ? const Icon(Icons.person, color: Colors.white54)
                          : null,
                    ),
                    title: Text(
                      user.displayName.isEmpty
                          ? '@${user.username ?? ''}'
                          : user.displayName,
                    ),
                    subtitle: Text(
                      '@${user.username ?? ''}',
                      style: const TextStyle(color: Colors.white60),
                    ),
                  ),
                const Divider(height: 1, color: Colors.white12),
                ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: const Text('Edit profile'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/profile/edit'),
                ),
                ListTile(
                  leading: const Icon(Icons.block),
                  title: const Text('Blocked users'),
                  subtitle: Text(
                    blockedCount == null
                        ? 'Block kiye hue users dekho aur unblock karo'
                        : blockedCount == 0
                        ? 'Abhi koi user block nahi hai'
                        : '$blockedCount user block hain',
                    style: const TextStyle(color: Colors.white60),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/profile/blocked'),
                ),
                const Divider(height: 1, color: Colors.white12),
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_outlined),
                  title: const Text('Notifications'),
                  subtitle: const Text(
                    'Like, comment, follow aur message ki khabar '
                    'phone par dikhao',
                    style: TextStyle(color: Colors.white60),
                  ),
                  value: ref.watch(notificationsEnabledProvider).value ?? true,
                  onChanged: (enabled) => ref
                      .read(notificationsEnabledProvider.notifier)
                      .setEnabled(enabled),
                ),
                const Divider(height: 1, color: Colors.white12),
                ListTile(
                  leading: const Icon(
                    Icons.info_outline,
                    color: Colors.white60,
                  ),
                  title: const Text('App version'),
                  trailing: Text(
                    AppConfig.appVersion,
                    style: const TextStyle(color: Colors.white60),
                  ),
                ),
                ListTile(
                  leading: Icon(
                    AppConfig.demoMode
                        ? Icons.science_outlined
                        : Icons.cloud_done_outlined,
                    color: Colors.white60,
                  ),
                  title: const Text('Mode'),
                  subtitle: Text(
                    AppConfig.demoMode
                        ? 'Demo mode — data is device par hi hai, '
                              'backend connect nahi hua'
                        : 'Asal backend connect hai (Supabase)',
                    style: const TextStyle(color: Colors.white60),
                  ),
                ),
                const Divider(height: 1, color: Colors.white12),
                ListTile(
                  leading: const Icon(Icons.logout, color: Colors.redAccent),
                  title: const Text(
                    'Logout',
                    style: TextStyle(color: Colors.redAccent),
                  ),
                  onTap: () => ref.read(authRepositoryProvider).signOut(),
                ),
                const Divider(height: 1, color: Colors.white12),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
                  child: Text(
                    'Danger zone',
                    style: TextStyle(
                      color: Colors.redAccent,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(
                    Icons.delete_forever_outlined,
                    color: Colors.redAccent,
                  ),
                  title: const Text(
                    'Account delete karo',
                    style: TextStyle(color: Colors.redAccent),
                  ),
                  subtitle: const Text(
                    'Account, videos aur saara data hamesha ke liye '
                    'delete ho jayega',
                    style: TextStyle(color: Colors.white60),
                  ),
                  onTap: () => _confirmDeleteAccount(context, ref),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _confirmDeleteAccount(BuildContext context, WidgetRef ref) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Account delete karo?'),
      content: const Text(
        'Tumhara account, saari videos, comments, chats aur data '
        'hamesha ke liye delete ho jayega. Ye wapas nahi aayega. '
        'Pakka delete karna hai?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Haan, delete karo'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  try {
    await ref.read(authRepositoryProvider).deleteAccount();
    // Routing auth state dekh kar login par le jayegi.
  } on AuthFailure catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Account delete nahi hua.')));
    }
  }
}

/// Blocked users ki list — yahan se unblock hota hai (Hafta 6).
class BlockedUsersScreen extends ConsumerWidget {
  const BlockedUsersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blocked = ref.watch(blockedUsersProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Blocked users')),
      body: blocked.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Blocked list load nahi hui.',
                style: TextStyle(color: Colors.white60),
              ),
              TextButton(
                onPressed: () => ref.invalidate(blockedUsersProvider),
                child: const Text('Dobara try karo'),
              ),
            ],
          ),
        ),
        data: (users) {
          if (users.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.block, size: 56, color: Colors.white24),
                    SizedBox(height: 12),
                    Text(
                      'Abhi koi user block nahi hai.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white54),
                    ),
                  ],
                ),
              ),
            );
          }
          return ListView.builder(
            itemCount: users.length,
            itemBuilder: (context, i) {
              final user = users[i];
              final label = '@${user.username ?? 'loop_user'}';
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: const Color(0xFF232329),
                  backgroundImage:
                      user.photoUrl != null && user.photoUrl!.isNotEmpty
                      ? NetworkImage(user.photoUrl!)
                      : null,
                  child: user.photoUrl == null || user.photoUrl!.isEmpty
                      ? const Icon(Icons.person, color: Colors.white54)
                      : null,
                ),
                title: Text(
                  user.displayName.isEmpty ? label : user.displayName,
                ),
                subtitle: Text(
                  label,
                  style: const TextStyle(color: Colors.white60),
                ),
                trailing: OutlinedButton(
                  onPressed: () => unblockUser(
                    context,
                    ref,
                    targetId: user.uid,
                    targetLabel: label,
                  ),
                  child: const Text('Unblock'),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
