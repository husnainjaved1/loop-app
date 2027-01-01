import 'dart:async';

import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/app_user.dart';
import 'auth_repository.dart';

/// Real backend: Supabase Auth (email/password) + `profiles` table.
///
/// Only used when AppConfig.supabaseConfigured is true, i.e. SUPABASE_URL
/// and SUPABASE_ANON_KEY were supplied via --dart-define (README.md,
/// Supabase setup). The free plan is enough for the MVP. Session
/// persistence is handled by supabase_flutter (stored on device, restored
/// on app start), so users stay signed in across restarts.
///
/// Google sign-in is intentionally not implemented yet: the owner's Google
/// account is GCP-restricted, so no Google OAuth client exists. The button
/// stays visible but disabled in the UI.
class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;
  final _controller = StreamController<AppUser?>.broadcast();
  StreamSubscription<AuthState>? _authSub;
  bool _started = false;

  GoTrueClient get _auth => _client.auth;

  @override
  Stream<AppUser?> authStateChanges() {
    _start();
    return _controller.stream;
  }

  void _start() {
    if (_started) return;
    _started = true;
    // Emit the restored session (or null) immediately, then follow changes.
    _refresh();
    _authSub = _auth.onAuthStateChange.listen((_) => _refresh());
  }

  /// Fetches the signed-in user's profile row (creating it on first login)
  /// and emits the combined [AppUser], or null when signed out.
  Future<void> _refresh() async {
    final user = _auth.currentUser;
    if (user == null) {
      _controller.add(null);
      return;
    }
    try {
      final row = await _ensureProfileRow(user);
      _controller.add(AppUser.fromProfileRow(user.email ?? '', row));
    } catch (_) {
      // Profile fetch failed (e.g. schema.sql not run yet, or offline).
      // Still emit a bare user so routing does not hang on the splash;
      // username setup will surface the real error when saving.
      _controller.add(AppUser(uid: user.id, email: user.email ?? ''));
    }
  }

  Future<Map<String, dynamic>> _ensureProfileRow(User user) async {
    final existing = await _client
        .from('profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();
    if (existing != null) return existing;
    // First login: create the profile row. username stays null, so the
    // router sends the user to username setup.
    return _client.from('profiles').insert({'id': user.id}).select().single();
  }

  String _friendly(AuthException e) {
    final code = e.code ?? '';
    final message = e.message.toLowerCase();
    if (code == 'invalid_credentials' ||
        message.contains('invalid login credentials')) {
      return 'Email ya password ghalat hai.';
    }
    if (code == 'user_already_exists' ||
        message.contains('already registered')) {
      return 'Is email par account pehle se hai — login karo.';
    }
    if (code == 'weak_password' || message.contains('password')) {
      return 'Password kamzor hai, kam az kam 6 characters rakho.';
    }
    if (code == 'email_not_confirmed' ||
        message.contains('email not confirmed')) {
      return 'Pehle apni email confirm karo (inbox check karo), phir login karo.';
    }
    if (message.contains('invalid email') ||
        message.contains('unable to validate email')) {
      return 'Email sahi nahi hai.';
    }
    return 'Kuch ghalat ho gaya, dobara try karo.';
  }

  @override
  Future<void> signInWithEmail(String email, String password) async {
    try {
      await _auth.signInWithPassword(email: email.trim(), password: password);
      await _refresh();
    } on AuthException catch (e) {
      throw AuthFailure(_friendly(e));
    }
  }

  @override
  Future<void> signUpWithEmail(String email, String password) async {
    try {
      final response = await _auth.signUp(
        email: email.trim(),
        password: password,
      );
      if (response.session == null) {
        // "Confirm email" is ON in the Supabase dashboard: account created
        // but no session until the user clicks the link in their inbox.
        throw const AuthFailure(
          'Account ban gaya hai. Apni email inbox mein confirmation link '
          'par click karo, phir login karo.',
        );
      }
      await _refresh();
    } on AuthException catch (e) {
      throw AuthFailure(_friendly(e));
    }
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.resetPasswordForEmail(email.trim());
    } on AuthException catch (e) {
      throw AuthFailure(_friendly(e));
    }
  }

  @override
  Future<void> signInWithGoogle() async {
    throw const AuthFailure(
      'Google login jald aa raha hai. Abhi email se login karo.',
    );
  }

  @override
  Future<bool> isUsernameAvailable(String username) async {
    final row = await _client
        .from('profiles')
        .select('id')
        .eq('username', username)
        .maybeSingle();
    if (row == null) return true;
    // Your own current username counts as available (no-op re-save).
    return row['id'] == _auth.currentUser?.id;
  }

  @override
  Future<void> setUsername(String username) async {
    final user = _auth.currentUser;
    if (user == null) throw const AuthFailure('Pehle login karo.');
    if (!isValidUsername(username)) {
      throw const AuthFailure(
        'Username 3-24 characters: chhoti abc, numbers, . ya _',
      );
    }
    if (!await isUsernameAvailable(username)) {
      throw const AuthFailure('Ye username pehle se liya hua hai.');
    }
    try {
      await _client.from('profiles').upsert({
        'id': user.id,
        'username': username,
      });
    } on PostgrestException catch (e) {
      // 23505 = unique violation: someone took it between check and save.
      if (e.code == '23505') {
        throw const AuthFailure('Ye username pehle se liya hua hai.');
      }
      rethrow;
    }
    await _refresh();
  }

  @override
  Future<void> updateProfile({
    String? displayName,
    String? bio,
    String? photoUrl,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw const AuthFailure('Pehle login karo.');
    await _client.from('profiles').upsert({
      'id': user.id,
      'display_name': ?displayName,
      'bio': ?bio,
      'photo_url': ?photoUrl,
    });
    await _refresh();
  }

  @override
  Future<String> uploadAvatar(XFile file) async {
    final user = _auth.currentUser;
    if (user == null) throw const AuthFailure('Pehle login karo.');
    final name = file.name.toLowerCase();
    final ext = name.endsWith('.png')
        ? 'png'
        : name.endsWith('.webp')
        ? 'webp'
        : 'jpg';
    final contentType = switch (ext) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
    final bytes = await file.readAsBytes();
    if (bytes.length > 5 * 1024 * 1024) {
      throw const AuthFailure('Photo 5MB se bari hai, chhoti photo chuno.');
    }
    final path =
        '${user.id}/avatar-${DateTime.now().millisecondsSinceEpoch}.$ext';
    try {
      await _client.storage
          .from('loop-videos')
          .uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(contentType: contentType),
          );
    } on StorageException catch (e) {
      throw AuthFailure('Photo upload fail ho gaya: ${e.message}');
    }
    final url = _client.storage.from('loop-videos').getPublicUrl(path);
    await updateProfile(photoUrl: url);
    return url;
  }

  @override
  Future<void> deleteAccount() async {
    final user = _auth.currentUser;
    if (user == null) throw const AuthFailure('Pehle login karo.');
    // Pehle apni storage files saaf karo (videos + avatar), kyun ke
    // SQL se storage.objects delete karna asal file nahi urata.
    try {
      final files = await _client.storage
          .from('loop-videos')
          .list(path: user.id);
      if (files.isNotEmpty) {
        await _client.storage.from('loop-videos').remove([
          for (final f in files) '${user.id}/${f.name}',
        ]);
      }
    } catch (_) {
      // File cleanup fail ho to bhi account delete aage barhao.
    }
    try {
      await _client.rpc('delete_own_account');
    } on PostgrestException catch (e) {
      throw AuthFailure(
        'Account delete nahi hua. Backend par delete_own_account '
        'function deploy hai ya nahi, check karo. (${e.code ?? ''})',
      );
    }
    // Auth user gaya, session bhi saaf karo (fail ho to ignore).
    try {
      await _auth.signOut();
    } catch (_) {}
    await _refresh();
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    await _refresh();
  }

  /// Not part of the interface; call if the repository is ever disposed.
  Future<void> dispose() async {
    await _authSub?.cancel();
    await _controller.close();
  }
}
