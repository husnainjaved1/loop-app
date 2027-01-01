import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local notifications (growth feature): jab app open/background mein
/// ho aur realtime se nayi notification (like/comment/follow) ya DM
/// aaye to phone par notification dikhta hai.
///
/// Imandari wali baat: ye REMOTE push nahi hai — app band ho to ye
/// nahi aayega. Asal remote push ke liye OneSignal/FCM lagega, us ki
/// tayyari (device_tokens table + token registration structure) ho
/// gayi hai, tafseel PUSH_SETUP.md mein hai.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const String prefsKey = 'notifications_enabled';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  int _nextId = 1;

  Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(prefsKey) ?? true;
  }

  Future<void> setEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(prefsKey, enabled);
    if (enabled) await requestPermission();
  }

  Future<void> init() async {
    if (_initialized) return;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(),
        ),
      );
      _initialized = true;
      if (await isEnabled()) await requestPermission();
    } catch (_) {
      // Notification init fail ho to app phir bhi chalti rahe.
    }
  }

  Future<void> requestPermission() async {
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      await _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, badge: true, sound: true);
    } catch (_) {}
  }

  /// Notification dikhao (toggle off ho to kuch nahi hota).
  Future<void> show({required String title, required String body}) async {
    if (!await isEnabled()) return;
    if (!_initialized) await init();
    try {
      await _plugin.show(
        id: _nextId++,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'loop_activity',
            'Loop activity',
            channelDescription:
                'Likes, comments, follows aur messages ki khabar',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
      );
    } catch (_) {
      // Web/demo par notification na bane to khamoshi se aage barho.
    }
  }

  static String titleForType(String type) => switch (type) {
    'follow' => 'Naya follower',
    'like' => 'Video like hui',
    'comment' => 'Naya comment',
    'live' => 'LIVE shuru ho gaya',
    'message' => 'Naya message',
    _ => 'Loop',
  };
}
