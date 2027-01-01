import 'package:image_picker/image_picker.dart';

import '../domain/app_user.dart';

/// Auth + own-profile operations. Two implementations:
/// - [DemoAuthRepository]: local in-memory state, used until Supabase keys
///   are supplied via --dart-define. Lets the whole UI be tested for free.
/// - SupabaseAuthRepository: real Supabase Auth + `profiles` table (see
///   supabase_auth_repository.dart).
///
/// The UI only depends on this abstraction, so switching backends later
/// (e.g. back to Firebase if the Google appeal succeeds) means writing one
/// new implementation, not touching screens.
abstract class AuthRepository {
  /// Emits the current user (null when signed out) and every change.
  Stream<AppUser?> authStateChanges();

  Future<void> signInWithEmail(String email, String password);
  Future<void> signUpWithEmail(String email, String password);

  /// Sends a password-reset email. Demo mode throws [AuthFailure] with a
  /// clear message (no email is sent without a backend).
  Future<void> sendPasswordReset(String email);

  /// Google sign-in is disabled for now: the owner's Google account is
  /// GCP-restricted, so no Google OAuth client can be created yet.
  /// Implementations throw [AuthFailure] with a "jald aa raha hai" message.
  Future<void> signInWithGoogle();

  /// Saves the chosen username (username-setup step).
  Future<void> setUsername(String username);

  /// True if [username] is free to take.
  Future<bool> isUsernameAvailable(String username);

  /// Updates display name / bio / photo of the signed-in user.
  Future<void> updateProfile({
    String? displayName,
    String? bio,
    String? photoUrl,
  });

  /// Profile photo upload karke photo_url set karo, naya URL wapas do.
  Future<String> uploadAvatar(XFile file);

  /// Hamesha ke liye account + saara data delete karo, phir sign out.
  Future<void> deleteAccount();

  Future<void> signOut();
}

class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Username rules shared by demo + Supabase modes (also enforced by a
/// check constraint on profiles.username in supabase/schema.sql):
/// 3–24 chars, lowercase letters, digits, dot and underscore.
bool isValidUsername(String value) {
  return RegExp(r'^[a-z0-9._]{3,24}$').hasMatch(value);
}
