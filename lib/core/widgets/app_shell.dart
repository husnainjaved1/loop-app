import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/chat/presentation/chat_providers.dart';
import '../../features/social/presentation/social_providers.dart';

/// Abhi konsa tab khula hai (0=Home). Feed isay sun kar doosray tab par
/// jate hi video pause kar deti hai (indexedStack mein Home zinda rehta
/// hai, warna awaaz chalti rahegi).
final currentTabNotifier = ValueNotifier<int>(0);

/// 5-tab shell exactly like the plan:
/// Home | Discover | (+) Create | Inbox | Profile
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _onTap(int index) {
    currentTabNotifier.value = index;
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Badge = unread notifications + unread DM messages.
    final unread =
        (ref.watch(unreadCountProvider).value ?? 0) +
        (ref.watch(unreadMessagesProvider).value ?? 0);
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: navigationShell.currentIndex,
        onTap: _onTap,
        items: [
          const BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          const BottomNavigationBarItem(
            icon: Icon(Icons.explore_outlined),
            label: 'Discover',
          ),
          const BottomNavigationBarItem(icon: _CreateButton(), label: ''),
          BottomNavigationBarItem(
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text(unread > 99 ? '99+' : '$unread'),
              child: const Icon(Icons.inbox_outlined),
            ),
            label: 'Inbox',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

/// Center (+) button, Loop's own violet/mint styling.
class _CreateButton extends StatelessWidget {
  const _CreateButton();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 32,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(9),
        gradient: const LinearGradient(
          colors: [Color(0xFF00E5C7), Color(0xFF7C4DFF)],
        ),
      ),
      child: const Icon(Icons.add, color: Colors.white, size: 24),
    );
  }
}
