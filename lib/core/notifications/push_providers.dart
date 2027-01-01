import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/auth/presentation/auth_providers.dart';
import '../../features/chat/presentation/chat_providers.dart';
import '../../features/social/domain/social_models.dart';
import '../../features/social/presentation/social_providers.dart';
import '../config/app_config.dart';
import 'notification_service.dart';

/// Settings toggle: local notifications on/off (preference device par
/// save hoti hai).
final notificationsEnabledProvider =
    AsyncNotifierProvider<NotificationsEnabledNotifier, bool>(
      NotificationsEnabledNotifier.new,
    );

class NotificationsEnabledNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() => NotificationService.instance.isEnabled();

  Future<void> setEnabled(bool enabled) async {
    state = AsyncData(enabled);
    await NotificationService.instance.setEnabled(enabled);
  }
}

/// Realtime watcher: login user ke liye notifications + messages
/// tables par nazar rakhta hai. Nayi notification/DM aaye to local
/// notification dikhata hai aur inbox badges refresh karta hai.
///
/// Demo mode mein no-op hai. App band ho to ye nahi chalta — asal
/// remote push OneSignal App ID milne par lagega (PUSH_SETUP.md).
final realtimeNotificationWatcherProvider = Provider<void>((ref) {
  if (!AppConfig.supabaseConfigured) return;
  final me = ref.watch(authStateProvider).value;
  if (me == null) return;
  final enabled = ref.watch(notificationsEnabledProvider).value ?? true;
  if (!enabled) return;

  final client = Supabase.instance.client;

  Future<String?> usernameOf(String userId) async {
    try {
      final row = await client
          .from('profiles')
          .select('username')
          .eq('id', userId)
          .maybeSingle();
      return row?['username'] as String?;
    } catch (_) {
      return null;
    }
  }

  final channel = client
      .channel('push-watcher-${me.uid}')
      .onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'notifications',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'user_id',
          value: me.uid,
        ),
        callback: (payload) async {
          final row = payload.newRecord;
          if (row.isEmpty) return;
          final fromId = row['from_user_id'] as String?;
          final username = fromId == null ? null : await usernameOf(fromId);
          final notification = AppNotification(
            id: (row['id'] as String?) ?? '',
            type: (row['type'] as String?) ?? '',
            fromUserId: fromId ?? '',
            fromUsername: username,
          );
          await NotificationService.instance.show(
            title: NotificationService.titleForType(notification.type),
            body: notification.message,
          );
          ref.invalidate(notificationsProvider);
          ref.invalidate(unreadCountProvider);
        },
      )
      .onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'messages',
        callback: (payload) async {
          final row = payload.newRecord;
          if (row.isEmpty) return;
          final senderId = row['sender_id'] as String?;
          // Apna bheja message par notification nahi. RLS ki wajah se
          // sirf meri chats ke messages hi yahan aate hain.
          if (senderId == null || senderId == me.uid) return;
          final username = await usernameOf(senderId);
          final body = (row['body'] as String?) ?? '';
          await NotificationService.instance.show(
            title: '@${username ?? 'loop_user'}',
            body: body.length > 80 ? '${body.substring(0, 80)}…' : body,
          );
          ref.invalidate(unreadMessagesProvider);
        },
      )
      .subscribe();

  ref.onDispose(() => client.removeChannel(channel));
});

/// Remote push (OneSignal/FCM) ke liye device token registration ka
/// structure. ONESIGNAL_APP_ID define na ho to bilkul no-op hai —
/// app crash nahi hoti, koi SDK nahi laga abhi.
///
/// Jab user OneSignal free account bana kar App ID dega to:
/// 1. onesignal_flutter SDK lagega, token milega
/// 2. wo token yahan registerDeviceToken() se device_tokens table
///    mein save hoga
/// 3. Supabase Edge Function us token par push bhejegi
/// Tafseel: PUSH_SETUP.md
class DeviceTokenRegistration {
  DeviceTokenRegistration._();

  static bool get remotePushConfigured => AppConfig.oneSignalAppId.isNotEmpty;

  static String get _platform => kIsWeb ? 'web' : defaultTargetPlatform.name;

  /// Token device_tokens table mein upsert karo (sirf apna, RLS).
  /// OneSignal App ID na ho ya demo mode ho to kuch nahi hota.
  static Future<void> registerDeviceToken(String token) async {
    if (!remotePushConfigured || !AppConfig.supabaseConfigured) return;
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null || token.isEmpty) return;
    try {
      await Supabase.instance.client.from('device_tokens').upsert({
        'user_id': user.id,
        'token': token,
        'platform': _platform,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'user_id,token');
    } catch (_) {
      // Table abhi live par na bani ho to khamoshi — PUSH_SETUP.md dekho.
    }
  }
}
