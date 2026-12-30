import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../auth/domain/app_user.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/demo_social_repository.dart';
import '../data/social_repository.dart';
import '../data/supabase_social_repository.dart';
import '../domain/social_models.dart';

/// Keys hon to asal Supabase, warna demo (auth/video pattern jaisa).
final socialRepositoryProvider = Provider<SocialRepository>((ref) {
  if (AppConfig.supabaseConfigured) {
    return SupabaseSocialRepository();
  }
  return DemoSocialRepository();
});

/// Doosray user ki profile.
final userProfileProvider = FutureProvider.family<AppUser?, String>((
  ref,
  userId,
) {
  return ref.watch(socialRepositoryProvider).fetchProfile(userId);
});

/// Main kin ko follow karta hoon.
final followingIdsProvider = FutureProvider<Set<String>>((ref) async {
  final me = ref.watch(authStateProvider).value;
  if (me == null) return const {};
  return ref.watch(socialRepositoryProvider).followingIds(me.uid);
});

/// Inbox notifications.
final notificationsProvider = FutureProvider<List<AppNotification>>((
  ref,
) async {
  final me = ref.watch(authStateProvider).value;
  if (me == null) return const [];
  return ref.watch(socialRepositoryProvider).fetchNotifications(me.uid);
});

/// Hafta 6: main ne kin users ko block kiya hai (feed/discover
/// filtering, profile aur chat ke blocked state ke liye).
final blockedIdsProvider = FutureProvider<Set<String>>((ref) async {
  final me = ref.watch(authStateProvider).value;
  if (me == null) return const {};
  return ref.watch(socialRepositoryProvider).blockedIds(me.uid);
});

/// Settings ki blocked list.
final blockedUsersProvider = FutureProvider<List<AppUser>>((ref) async {
  final me = ref.watch(authStateProvider).value;
  if (me == null) return const [];
  return ref.watch(socialRepositoryProvider).blockedUsers(me.uid);
});

/// Inbox tab badge ke liye unread count.
final unreadCountProvider = FutureProvider<int>((ref) async {
  final me = ref.watch(authStateProvider).value;
  if (me == null) return 0;
  return ref.watch(socialRepositoryProvider).unreadNotificationCount(me.uid);
});
