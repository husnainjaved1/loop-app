import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loop_app/features/auth/data/auth_repository.dart';
import 'package:loop_app/features/auth/domain/app_user.dart';
import 'package:loop_app/features/auth/presentation/auth_providers.dart';
import 'package:image_picker/image_picker.dart';
import 'package:loop_app/main.dart';
import 'package:material_ui/material_ui.dart';

/// Fake repository: already signed in with a username, so the app should
/// land straight on the 5-tab shell.
class _FakeAuthRepository implements AuthRepository {
  static const _user = AppUser(
    uid: 'test-user',
    email: 'test@example.com',
    username: 'test_user',
    displayName: 'Test User',
  );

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
  Future<void> deleteAccount() async {}
  @override
  Future<void> signOut() async {}
}

void main() {
  testWidgets('signed-in user sees the 5-tab shell', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(_FakeAuthRepository()),
        ],
        child: const LoopApp(),
      ),
    );
    await tester.pumpAndSettle();

    // All five tabs from the plan are present.
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Discover'), findsOneWidget);
    expect(find.text('Inbox'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(
      find.byIcon(Icons.add),
      findsWidgets,
    ); // center (+) Create + feed follow (+)

    // For You feed (demo cards, Week 2) is showing.
    expect(find.text('For You'), findsOneWidget);
    expect(find.text('DEMO VIDEO'), findsWidgets);

    // Tapping Profile shows the profile screen.
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('@test_user'), findsWidgets);
    expect(find.text('Edit profile'), findsOneWidget);
    // Video grid empty state (test user ki koi video nahi).
    expect(find.textContaining('Abhi koi video nahi'), findsOneWidget);

    // Discover: search bar + trending demo videos (Week 3).
    await tester.tap(find.text('Discover'));
    await tester.pumpAndSettle();
    expect(find.text('Users ya videos search karo'), findsOneWidget);
    expect(find.text('Trending'), findsOneWidget);

    // Inbox: Messages tab pehle (demo chats), badge = 2 notifications
    // + 1 unread message = 3 (Week 4).
    await tester.tap(find.text('Inbox'));
    await tester.pumpAndSettle();
    expect(find.text('Messages'), findsOneWidget);
    expect(find.text('Loop Creator'), findsOneWidget);
    expect(find.textContaining('Demo chat hai ye'), findsOneWidget);
    expect(find.text('3'), findsOneWidget); // Inbox tab badge

    // Notifications tab.
    await tester.tap(find.text('Notifications'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ne tumhein follow kiya'), findsOneWidget);
  });

  testWidgets('demo chat opens, sends message, auto reply aata hai', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(_FakeAuthRepository()),
        ],
        child: const LoopApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Inbox'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Loop Creator'));
    await tester.pumpAndSettle();

    // Purane demo messages + input nazar aaye.
    expect(find.textContaining('Assalam o Alaikum'), findsOneWidget);
    expect(find.text('Message likho...'), findsOneWidget);

    // Message bhejo.
    await tester.enterText(find.byType(TextField).last, 'Mera test message');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Mera test message'), findsOneWidget);

    // 1.5s baad demo auto reply + Seen tick.
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.textContaining('Demo reply hai yar'), findsOneWidget);
    expect(find.textContaining('Seen'), findsOneWidget);
  });

  testWidgets('comments sheet opens and posts a demo comment', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(_FakeAuthRepository()),
        ],
        child: const LoopApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Feed par follow (+) button doosray user ke liye nazar aaye.
    expect(find.byIcon(Icons.add), findsWidgets);

    // Comment button -> sheet, demo comment nazar aaye.
    await tester.tap(find.byIcon(Icons.comment).first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Demo comment'), findsOneWidget);

    // Naya comment post karo.
    await tester.enterText(find.byType(TextField).last, 'Mera test comment');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();
    expect(find.text('Mera test comment'), findsOneWidget);
  });

  testWidgets('LIVE list demo rooms aur viewer screen khulti hai', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(_FakeAuthRepository()),
        ],
        child: const LoopApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Home se LIVE button -> live rooms list (demo rooms, Week 5).
    await tester.tap(find.byIcon(Icons.live_tv).first);
    await tester.pumpAndSettle();
    expect(find.text('Go LIVE'), findsOneWidget);
    expect(find.text('@loop_creator'), findsOneWidget);
    expect(find.textContaining('Flutter seekho'), findsOneWidget);

    // Room tap -> demo viewer screen (chat input + hearts).
    await tester.tap(find.text('@loop_creator'));
    await tester.pumpAndSettle();
    expect(find.textContaining('DEMO LIVE'), findsOneWidget);
    expect(find.text('Comment likho...'), findsOneWidget);
    expect(find.byIcon(Icons.favorite), findsOneWidget);

    // Demo chat auto message (4s timer) aana chahiye.
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(find.textContaining('@'), findsWidgets);
  });

  testWidgets('signed-out user is sent to login', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: LoopApp()));
    await tester.pumpAndSettle();
    // Home feed ki demo fetch ka timer khatam honay do.
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Login'), findsOneWidget);
    expect(find.textContaining('DEMO MODE'), findsOneWidget);
  });
}
