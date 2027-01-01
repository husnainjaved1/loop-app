import 'dart:async';

import 'package:image_picker/image_picker.dart';

import '../domain/app_user.dart';
import 'auth_repository.dart';

/// DEMO MODE repository — no backend, no accounts, nothing leaves the phone.
///
/// Used until Supabase keys are supplied via --dart-define
/// (AppConfig.supabaseConfigured). Any email + a 6+ character password
/// "works"; state resets when the app restarts. The UI labels this mode
/// clearly so it is never mistaken for the real thing.
class DemoAuthRepository implements AuthRepository {
  final _controller = StreamController<AppUser?>.broadcast();
  AppUser? _user;

  void _emit() => _controller.add(_user);

  @override
  Stream<AppUser?> authStateChanges() async* {
    yield _user;
    yield* _controller.stream;
  }

  void _checkCredentials(String email, String password) {
    if (!email.contains('@')) {
      throw const AuthFailure('Sahi email likho (demo mode).');
    }
    if (password.length < 6) {
      throw const AuthFailure('Password kam az kam 6 characters ka ho.');
    }
  }

  @override
  Future<void> signInWithEmail(String email, String password) async {
    _checkCredentials(email, password);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    // Demo login lands on a ready profile so the tabs can be tested.
    final name = email.split('@').first.replaceAll(RegExp(r'[^a-z0-9._]'), '');
    _user = AppUser(
      uid: 'demo-user',
      email: email,
      username: name.isEmpty ? 'demo_user' : name,
      displayName: 'Demo User',
      bio: 'Demo mode — Supabase abhi connect nahi hua.',
      followersCount: 128,
      followingCount: 64,
      likesCount: 1024,
    );
    _emit();
  }

  @override
  Future<void> signUpWithEmail(String email, String password) async {
    _checkCredentials(email, password);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    // New account: username is null, so the app routes to username setup.
    _user = AppUser(uid: 'demo-user', email: email);
    _emit();
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    if (!email.contains('@')) {
      throw const AuthFailure('Sahi email likho (demo mode).');
    }
    throw const AuthFailure(
      'Demo mode mein reset email nahi jata — asal app mein email par '
      'password reset link aayega.',
    );
  }

  @override
  Future<void> signInWithGoogle() async {
    // Disabled until a Google OAuth client exists (owner's Google account
    // is GCP-restricted). Same message as the Supabase implementation.
    throw const AuthFailure(
      'Google login jald aa raha hai. Abhi email se login karo.',
    );
  }

  @override
  Future<bool> isUsernameAvailable(String username) async {
    // A couple of names are "taken" so the taken-state UI can be tested.
    return !{'admin', 'loop', 'tiktok'}.contains(username);
  }

  @override
  Future<void> setUsername(String username) async {
    if (!isValidUsername(username)) {
      throw const AuthFailure(
        'Username 3-24 characters: chhoti abc, numbers, . ya _',
      );
    }
    if (!await isUsernameAvailable(username)) {
      throw const AuthFailure('Ye username pehle se liya hua hai.');
    }
    _user = _user?.copyWith(username: username);
    _emit();
  }

  @override
  Future<void> updateProfile({
    String? displayName,
    String? bio,
    String? photoUrl,
  }) async {
    _user = _user?.copyWith(
      displayName: displayName,
      bio: bio,
      photoUrl: photoUrl,
    );
    _emit();
  }

  @override
  Future<String> uploadAvatar(XFile file) async {
    throw const AuthFailure(
      'Demo mode mein photo upload nahi hota — asal app mein photo '
      'backend par save hogi.',
    );
  }

  @override
  Future<void> deleteAccount() async {
    // Demo mode: koi backend account nahi, bas local state saaf + sign out.
    _user = null;
    _emit();
  }

  @override
  Future<void> signOut() async {
    _user = null;
    _emit();
  }
}
