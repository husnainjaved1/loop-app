import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../data/demo_live_repository.dart';
import '../data/live_repository.dart';
import '../data/supabase_live_repository.dart';
import '../domain/live_models.dart';

/// Keys hon to asal Supabase, warna demo (baaki features jaisa pattern).
final liveRepositoryProvider = Provider<LiveRepository>((ref) {
  if (AppConfig.supabaseConfigured) {
    return SupabaseLiveRepository();
  }
  return DemoLiveRepository();
});

/// Chal rahi live rooms ki list (LIVE screen).
final liveRoomsProvider = FutureProvider<List<LiveRoomInfo>>((ref) {
  return ref.watch(liveRepositoryProvider).fetchLiveRooms();
});
