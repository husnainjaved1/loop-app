import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/app_config.dart';
import 'core/notifications/notification_service.dart';
import 'core/notifications/push_providers.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Supabase is only initialized when real keys are supplied via
  // --dart-define (README.md, Supabase setup). Until then: demo mode.
  // supabase_flutter persists the auth session on the device by default,
  // so a signed-in user stays signed in across app restarts.
  if (AppConfig.supabaseConfigured) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabaseAnonKey,
    );
  }

  // Local notifications (like/comment/follow/DM realtime se).
  await NotificationService.instance.init();

  runApp(const ProviderScope(child: LoopApp()));
}

class LoopApp extends ConsumerWidget {
  const LoopApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    // Nayi notification/DM par local notification dikhane wala watcher.
    ref.watch(realtimeNotificationWatcherProvider);
    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      routerConfig: router,
    );
  }
}
