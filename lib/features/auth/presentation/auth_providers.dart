import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../data/auth_repository.dart';
import '../data/demo_auth_repository.dart';
import '../data/supabase_auth_repository.dart';
import '../domain/app_user.dart';

/// Picks the real Supabase repository only when keys were supplied via
/// --dart-define; otherwise the clearly-labelled demo repository.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  if (AppConfig.supabaseConfigured) {
    return SupabaseAuthRepository();
  }
  return DemoAuthRepository();
});

/// Current signed-in user (null = signed out). Drives routing + profile.
final authStateProvider = StreamProvider<AppUser?>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges();
});
