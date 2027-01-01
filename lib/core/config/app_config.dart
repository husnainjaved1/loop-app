/// App-wide configuration.
///
/// Backend: Supabase (free plan). Keys are passed at run/build time with
/// --dart-define, never hard-coded and never invented:
///
///   flutter run \
///     --dart-define=SUPABASE_URL=https://YOUR-PROJECT.supabase.co \
///     --dart-define=SUPABASE_ANON_KEY=YOUR-ANON-PUBLIC-KEY
///
/// (Supabase dashboard -> Project Settings -> API: "Project URL" and the
/// "anon public" key. The anon key is safe in the app because Row Level
/// Security policies in supabase/schema.sql guard the data. NEVER put the
/// service_role key in the app.)
///
/// Without both defines the app runs in DEMO MODE: local in-memory
/// auth/profile so the whole UI can be tested for free, with a clear
/// on-screen banner. See README.md for the full Supabase setup steps.
class AppConfig {
  AppConfig._();

  /// Temporary working name. Rename before any public launch.
  static const String appName = 'Loop';

  /// pubspec.yaml ki version se match rakho (settings screen).
  static const String appVersion = '1.0.0';

  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );

  /// True only when real Supabase keys were supplied via --dart-define.
  static bool get supabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  static bool get demoMode => !supabaseConfigured;

  /// LiveKit Cloud project URL (Week 5 LIVE), e.g.
  /// wss://your-project.livekit.cloud — passed via
  /// --dart-define=LIVEKIT_URL=... (public URL hai, secret nahi).
  /// LiveKit API key/secret kabhi app mein nahi aate: token Supabase
  /// Edge Function `livekit-token` banata hai (secrets wahan env mein).
  static const String livekitUrl = String.fromEnvironment('LIVEKIT_URL');

  static bool get livekitConfigured => livekitUrl.isNotEmpty;

  /// Ek LIVE session ki max muddat (quota protection): LiveKit free
  /// plan mein sirf 5,000 participant-minutes/month milte hain, is liye
  /// host ki live 30 minute par auto-end ho jati hai.
  static const Duration maxLiveDuration = Duration(minutes: 30);

  /// Remote push (OneSignal) App ID — --dart-define=ONESIGNAL_APP_ID=...
  /// Na ho to remote push band hai, sirf local notifications chalte
  /// hain (app open/background mein realtime se). OneSignal free
  /// account se App ID mile to SDK lagega, tafseel PUSH_SETUP.md mein.
  /// App ID public hota hai, REST API key kabhi app mein nahi aati.
  static const String oneSignalAppId = String.fromEnvironment(
    'ONESIGNAL_APP_ID',
  );
}
