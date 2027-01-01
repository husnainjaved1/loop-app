import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loop_app/features/auth/data/auth_repository.dart';
import 'package:loop_app/features/auth/domain/app_user.dart';
import 'package:loop_app/features/auth/presentation/auth_providers.dart';
import 'package:image_picker/image_picker.dart';
import 'package:loop_app/main.dart';
import 'package:material_ui/material_ui.dart';

/// Hafta 6 safety tests (demo mode): report sheet, block se feed
/// hide, settings blocked list se unblock.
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

Future<void> _pumpApp(WidgetTester tester) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(_FakeAuthRepository()),
      ],
      child: const LoopApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('feed se video report hoti hai (demo)', (tester) async {
    await _pumpApp(tester);

    // More menu -> report.
    await tester.tap(find.byIcon(Icons.more_vert).first);
    await tester.pumpAndSettle();
    expect(find.text('Video report karo'), findsOneWidget);
    await tester.tap(find.text('Video report karo'));
    await tester.pumpAndSettle();

    // Wajah chuno aur bhejo.
    expect(find.text('Spam hai'), findsOneWidget);
    await tester.tap(find.text('Harassment — tang kar raha hai'));
    await tester.pump();
    await tester.ensureVisible(find.text('Report bhejo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Report bhejo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('Report bhej di gayi'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('block karne se user feed se hide, settings se unblock', (
    tester,
  ) async {
    await _pumpApp(tester);
    expect(find.text('@demo_user'), findsWidgets);

    // More menu -> block @demo_user -> confirm.
    await tester.tap(find.byIcon(Icons.more_vert).first);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('ko block karo'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ko block karo?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Block karo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Blocked user ki video feed se gayab.
    expect(find.text('@demo_user'), findsNothing);
    expect(find.text('@loop_creator'), findsWidgets);
    await tester.pump(const Duration(seconds: 5));

    // Profile -> Settings -> Blocked users mein @demo_user hai.
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('App version'), findsOneWidget);
    expect(find.textContaining('Demo mode'), findsWidgets);
    await tester.tap(find.text('Blocked users'));
    await tester.pumpAndSettle();
    expect(find.text('@demo_user'), findsOneWidget);

    // Unblock -> list khaali.
    await tester.tap(find.text('Unblock'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Abhi koi user block nahi hai.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('user profile se report option milta hai (demo)', (tester) async {
    await _pumpApp(tester);

    // Feed ke @username se profile kholo.
    await tester.tap(find.text('@demo_user').first);
    await tester.pumpAndSettle();
    expect(find.text('Follow'), findsOneWidget);

    // More menu -> report user.
    await tester.tap(find.byIcon(Icons.more_vert).first);
    await tester.pumpAndSettle();
    expect(find.text('User report karo'), findsOneWidget);
    expect(find.text('Block karo'), findsOneWidget);
    await tester.tap(find.text('User report karo'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Report karo — @demo_user'), findsOneWidget);
    await tester.ensureVisible(find.text('Report bhejo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Report bhejo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('Report bhej di gayi'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });
}
