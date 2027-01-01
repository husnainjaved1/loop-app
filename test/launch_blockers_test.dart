import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:loop_app/features/auth/data/auth_repository.dart';
import 'package:loop_app/features/auth/data/demo_auth_repository.dart';
import 'package:loop_app/features/auth/domain/app_user.dart';
import 'package:loop_app/features/auth/presentation/auth_providers.dart';
import 'package:loop_app/features/auth/presentation/login_screen.dart';
import 'package:loop_app/features/profile/presentation/settings_screen.dart';
import 'package:loop_app/features/video/data/demo_video_repository.dart';
import 'package:loop_app/features/video/domain/video_post.dart';
import 'package:loop_app/features/video/presentation/video_grid.dart';
import 'package:loop_app/features/video/presentation/video_providers.dart';
import 'package:material_ui/material_ui.dart';

class _FakeAuthRepository implements AuthRepository {
  static const _user = AppUser(
    uid: 'test-user',
    email: 'test@example.com',
    username: 'test_user',
    displayName: 'Test User',
  );

  bool deleteAccountCalled = false;

  @override
  Stream<AppUser?> authStateChanges() => Stream.value(_user);
  @override
  Future<void> signInWithEmail(String email, String password) async {}
  @override
  Future<void> signUpWithEmail(String email, String password) async {}
  @override
  Future<void> sendPasswordReset(String email) async {}
  @override
  Future<void> signInWithGoogle() async {}
  @override
  Future<void> setUsername(String username) async {}
  @override
  Future<bool> isUsernameAvailable(String username) async => true;
  @override
  Future<void> updateProfile({
    String? displayName,
    String? bio,
    String? photoUrl,
  }) async {}
  @override
  Future<String> uploadAvatar(XFile file) async => '';
  @override
  Future<void> deleteAccount() async {
    deleteAccountCalled = true;
  }

  @override
  Future<void> signOut() async {}
}

void main() {
  testWidgets('login par forgot password dialog khulta hai (demo)', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(DemoAuthRepository()),
        ],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Password bhool gaye?'), findsOneWidget);
    await tester.tap(find.text('Password bhool gaye?'));
    await tester.pumpAndSettle();

    expect(find.text('Password reset'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Email').last,
      'test@example.com',
    );
    await tester.tap(find.text('Reset link bhejo'));
    await tester.pumpAndSettle();

    // Demo mode mein wazeh message aata hai ke email nahi jayega.
    expect(find.textContaining('Demo mode mein reset email'), findsOneWidget);
  });

  testWidgets('apni video delete confirm dialog se delete hoti hai (demo)', (
    tester,
  ) async {
    final repo = DemoVideoRepository();
    // fetchUserVideos mein delay hai jo fake-async mein atak jata hai,
    // is liye demo post seedha banao (id demo repo wali hi hai).
    const posts = [
      VideoPost(
        id: 'demo-1',
        ownerId: 'demo-user',
        videoUrl: '',
        username: 'demo_user',
        caption: 'Demo video 1',
        isDemo: true,
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [videoRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          home: Scaffold(body: VideoGridPosts(posts: posts, canDelete: true)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Video delete karo').first);
    await tester.pumpAndSettle();
    expect(find.text('Video delete karo?'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Video delete ho gayi.'), findsOneWidget);
    expect(
      await tester.runAsync(() => repo.fetchUserVideos('demo-user')),
      isEmpty,
    );
  });

  testWidgets('settings mein danger zone se account delete confirm hota hai', (
    tester,
  ) async {
    final auth = _FakeAuthRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(auth)],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Danger zone neeche hai, scroll karke lao.
    await tester.scrollUntilVisible(find.text('Danger zone'), 200);
    await tester.pumpAndSettle();
    expect(find.text('Account delete karo'), findsOneWidget);

    await tester.tap(find.text('Account delete karo'));
    await tester.pumpAndSettle();
    expect(find.text('Account delete karo?'), findsOneWidget);
    expect(auth.deleteAccountCalled, isFalse);

    await tester.tap(find.text('Haan, delete karo'));
    await tester.pumpAndSettle();
    expect(auth.deleteAccountCalled, isTrue);
  });

  test('demo delete video aur thumbnail placeholder data', () async {
    final repo = DemoVideoRepository();
    const post = VideoPost(
      id: 'demo-1',
      ownerId: 'demo-user',
      videoUrl: '',
      thumbnailUrl: 'https://example.com/thumb.jpg',
    );
    expect(post.thumbnailUrl, isNotEmpty);
    await repo.deleteVideo(post);
    expect(await repo.fetchUserVideos('demo-user'), isEmpty);
  });
}
