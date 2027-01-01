import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:loop_app/core/notifications/notification_service.dart';
import 'package:loop_app/core/notifications/push_providers.dart';
import 'package:loop_app/features/auth/data/auth_repository.dart';
import 'package:loop_app/features/auth/domain/app_user.dart';
import 'package:loop_app/features/auth/presentation/auth_providers.dart';
import 'package:loop_app/features/create/presentation/record_screen.dart';
import 'package:loop_app/features/profile/presentation/settings_screen.dart';
import 'package:loop_app/features/video/domain/video_post.dart';
import 'package:loop_app/features/video/presentation/share_video.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  TestWidgetsFlutterBinding.ensureInitialized();

  test('share text caption + link, caption na ho to sirf link', () {
    const withCaption = VideoPost(
      id: '1',
      ownerId: 'u1',
      videoUrl: 'https://example.com/v.mp4',
      caption: 'Meri video #loop',
    );
    const noCaption = VideoPost(
      id: '2',
      ownerId: 'u1',
      videoUrl: 'https://example.com/v.mp4',
    );
    expect(
      shareTextFor(withCaption),
      'Meri video #loop\nhttps://example.com/v.mp4',
    );
    expect(shareTextFor(noCaption), 'https://example.com/v.mp4');
  });

  testWidgets('demo video share par message aata hai, count nahi badhta', (
    tester,
  ) async {
    bool? shared;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              onPressed: () async {
                shared = await shareVideoPost(
                  context,
                  const VideoPost(id: 'demo-1', ownerId: 'u1', videoUrl: '', isDemo: true),
                );
              },
              child: const Text('Share'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Share'));
    await tester.pump();
    expect(shared, isFalse);
    expect(
      find.textContaining('Demo mode mein share link nahi banta'),
      findsOneWidget,
    );
  });

  testWidgets('camera na mile to wazeh message + gallery fallback', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: RecordScreen(camerasLoader: () async => [])),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('camera nahi mila'), findsOneWidget);
    expect(find.text('Gallery se video chuno'), findsOneWidget);
  });

  testWidgets('settings mein notifications toggle off/on hota hai', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(_FakeAuthRepository()),
        ],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Notifications'), findsOneWidget);
    final toggle = find.byType(Switch);
    expect(tester.widget<Switch>(toggle).value, isTrue);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(toggle).value, isFalse);
    expect(await NotificationService.instance.isEnabled(), isFalse);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(toggle).value, isTrue);
    expect(await NotificationService.instance.isEnabled(), isTrue);
  });

  test('notification titles aur remote push no-op (App ID nahi hai)', () async {
    expect(NotificationService.titleForType('follow'), 'Naya follower');
    expect(NotificationService.titleForType('like'), 'Video like hui');
    expect(NotificationService.titleForType('message'), 'Naya message');
    // ONESIGNAL_APP_ID define nahi hai: registration no-op, crash nahi.
    expect(DeviceTokenRegistration.remotePushConfigured, isFalse);
    await DeviceTokenRegistration.registerDeviceToken('test-token');
  });
}
