import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/chat_repository.dart';
import '../data/demo_chat_repository.dart';
import '../data/supabase_chat_repository.dart';
import '../domain/chat_models.dart';

/// Keys hon to asal Supabase, warna demo (baaki features jaisa pattern).
final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  if (AppConfig.supabaseConfigured) {
    return SupabaseChatRepository();
  }
  return DemoChatRepository();
});

/// Inbox messages list.
final chatsProvider = FutureProvider<List<ChatSummary>>((ref) async {
  final me = ref.watch(authStateProvider).value;
  if (me == null) return const [];
  return ref.watch(chatRepositoryProvider).fetchChats(me.uid);
});

/// Inbox tab badge ke liye unread messages (notifications ke saath judta hai).
final unreadMessagesProvider = FutureProvider<int>((ref) async {
  final me = ref.watch(authStateProvider).value;
  if (me == null) return 0;
  return ref.watch(chatRepositoryProvider).unreadMessageCount(me.uid);
});
