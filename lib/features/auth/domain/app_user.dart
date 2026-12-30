/// The signed-in user + public profile, matching one row of the Supabase
/// `profiles` table (see supabase/schema.sql). Backend-agnostic on purpose:
/// if the project ever moves back to Firebase, only the repository
/// implementation changes, not this model or the UI.
class AppUser {
  const AppUser({
    required this.uid,
    required this.email,
    this.username,
    this.displayName = '',
    this.photoUrl,
    this.bio = '',
    this.followersCount = 0,
    this.followingCount = 0,
    this.likesCount = 0,
  });

  final String uid;
  final String email;

  /// Null until the username-setup step is completed.
  final String? username;
  final String displayName;
  final String? photoUrl;
  final String bio;
  final int followersCount;
  final int followingCount;
  final int likesCount;

  bool get hasUsername => username != null && username!.isNotEmpty;

  AppUser copyWith({
    String? username,
    String? displayName,
    String? photoUrl,
    String? bio,
    int? followersCount,
    int? followingCount,
    int? likesCount,
  }) {
    return AppUser(
      uid: uid,
      email: email,
      username: username ?? this.username,
      displayName: displayName ?? this.displayName,
      photoUrl: photoUrl ?? this.photoUrl,
      bio: bio ?? this.bio,
      followersCount: followersCount ?? this.followersCount,
      followingCount: followingCount ?? this.followingCount,
      likesCount: likesCount ?? this.likesCount,
    );
  }

  /// Row shape of the Supabase `profiles` table (snake_case columns).
  Map<String, dynamic> toProfileRow() => {
    'id': uid,
    'username': username,
    'display_name': displayName,
    'photo_url': photoUrl,
    'bio': bio,
    'followers_count': followersCount,
    'following_count': followingCount,
    'likes_count': likesCount,
  };

  factory AppUser.fromProfileRow(String email, Map<String, dynamic> row) {
    return AppUser(
      uid: row['id'] as String,
      email: email,
      username: row['username'] as String?,
      displayName: (row['display_name'] as String?) ?? '',
      photoUrl: row['photo_url'] as String?,
      bio: (row['bio'] as String?) ?? '',
      followersCount: (row['followers_count'] as num?)?.toInt() ?? 0,
      followingCount: (row['following_count'] as num?)?.toInt() ?? 0,
      likesCount: (row['likes_count'] as num?)?.toInt() ?? 0,
    );
  }
}
