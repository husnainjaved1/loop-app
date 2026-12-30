import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/auth/presentation/auth_providers.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/signup_screen.dart';
import '../../features/auth/presentation/username_setup_screen.dart';
import '../../features/chat/domain/chat_models.dart';
import '../../features/chat/presentation/chat_screen.dart';
import '../../features/create/presentation/create_screen.dart';
import '../../features/discover/presentation/discover_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/inbox/presentation/inbox_screen.dart';
import '../../features/live/domain/live_models.dart';
import '../../features/live/presentation/live_host_screen.dart';
import '../../features/live/presentation/live_screen.dart';
import '../../features/live/presentation/live_viewer_screen.dart';
import '../../features/profile/presentation/edit_profile_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/profile/presentation/settings_screen.dart';
import '../../features/profile/presentation/user_profile_screen.dart';
import '../widgets/app_shell.dart';

/// Routing rules:
/// - signed out            -> /login (or /signup)
/// - signed in, no username -> /username
/// - signed in + username   -> 5-tab shell (Home/Discover/Create/Inbox/Profile)
final routerProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authStateProvider);

  return GoRouter(
    initialLocation: '/home',
    redirect: (context, state) {
      final user = authState.value;
      final loading = authState.isLoading;
      final location = state.matchedLocation;
      final onAuthPage = location == '/login' || location == '/signup';

      if (loading) return null;
      if (user == null) return onAuthPage ? null : '/login';
      if (!user.hasUsername) {
        return location == '/username' ? null : '/username';
      }
      if (onAuthPage || location == '/username') return '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/signup', builder: (_, _) => const SignupScreen()),
      GoRoute(
        path: '/username',
        builder: (_, _) => const UsernameSetupScreen(),
      ),
      GoRoute(path: '/live', builder: (_, _) => const LiveScreen()),
      GoRoute(path: '/live/host', builder: (_, _) => const LiveHostScreen()),
      GoRoute(
        path: '/live/room/:roomId',
        builder: (_, state) {
          final room = state.extra;
          if (room is LiveRoomInfo) return LiveViewerScreen(room: room);
          // Deep link / refresh: room info nahi hai, list par wapas.
          return const LiveScreen();
        },
      ),
      GoRoute(
        path: '/user/:userId',
        builder: (_, state) =>
            UserProfileScreen(userId: state.pathParameters['userId']!),
      ),
      GoRoute(
        path: '/chat/:chatId',
        builder: (_, state) => ChatScreen(
          chatId: state.pathParameters['chatId']!,
          summary: state.extra is ChatSummary
              ? state.extra as ChatSummary
              : null,
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/discover',
                builder: (_, _) => const DiscoverScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/create', builder: (_, _) => const CreateScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/inbox', builder: (_, _) => const InboxScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (_, _) => const ProfileScreen(),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (_, _) => const EditProfileScreen(),
                  ),
                  GoRoute(
                    path: 'settings',
                    builder: (_, _) => const SettingsScreen(),
                  ),
                  GoRoute(
                    path: 'blocked',
                    builder: (_, _) => const BlockedUsersScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
    errorBuilder: (_, state) =>
        Scaffold(body: Center(child: Text('Page nahi mila: ${state.uri}'))),
  );
});
