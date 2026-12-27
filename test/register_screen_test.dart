import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart' show CancelToken, FormData;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:facedeliver/core/auth/google_auth_service.dart';
import 'package:facedeliver/core/network/api_client.dart';
import 'package:facedeliver/core/network/api_exception.dart';
import 'package:facedeliver/core/theme/app_theme.dart';
import 'package:facedeliver/data/models/app_user.dart';
import 'package:facedeliver/data/repositories/auth_repository.dart';
import 'package:facedeliver/data/repositories/guest_repository.dart';
import 'package:facedeliver/features/guest/register_screen.dart';
import 'package:facedeliver/features/guest/widgets/photo_wall.dart';
import 'package:facedeliver/state/session_controller.dart';

const _asha = (
  idToken: 'proof',
  name: 'Asha Verma',
  email: 'asha@example.test',
);
const _user = AppUser(
  id: '1',
  name: 'Asha Verma',
  email: 'asha@example.test',
  role: UserRole.guest,
);

class _FakeSession extends ChangeNotifier implements SessionController {
  GoogleAccount? account = _asha;
  AuthResult? opened;

  @override
  Future<GoogleAccount?> chooseGoogleAccount() async => account;

  @override
  Future<void> openRegisteredSession(AuthResult session) async =>
      opened = session;

  @override
  bool get isAdmin => false;
  @override
  bool get isSignedIn => false;
  @override
  AppUser? get user => null;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

class _FakeGuests implements GuestRepository {
  String? name = "Rohan & Meera's Wedding";
  final failures = <ApiException>[];
  final sent = <(String, String?)>[];

  @override
  Future<String?> eventName(String code) async => name;

  @override
  Future<AuthResult?> register({
    required String name,
    required String email,
    required String eventCode,
    required String selfiePath,
    String? googleIdToken,
  }) async {
    sent.add((email, googleIdToken));
    if (failures.isNotEmpty) throw failures.removeAt(0);
    return googleIdToken == null ? null : (token: 'session', user: _user);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

/// Accepts every registration, then reports [status] for its selfie.
class _FakeApi implements ApiClient {
  _FakeApi(this.status);

  final Map<String, dynamic> status;

  @override
  Future<Map<String, dynamic>> multipart(
    String path,
    FormData form, {
    String method = 'POST',
    void Function(int sent, int total)? onProgress,
    CancelToken? cancelToken,
  }) async => {'success': true, 'registrationId': '7'};

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? query,
  }) async => {'success': true, ...status};

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

void main() {
  late _FakeSession session;
  late _FakeGuests guests;
  late File selfie;
  late int picked;
  late Directory temp;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('register-test');
    selfie = File('${temp.path}/selfie.png');
    picked = 0;
    session = _FakeSession();
    guests = _FakeGuests();
  });
  tearDown(() => temp.deleteSync(recursive: true));

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
  }) async {
    // The photo wall never stops moving, so pumpAndSettle needs it held still.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    Widget page(String text) => Scaffold(body: Text(text));
    final router = GoRouter(
      initialLocation: '/register',
      routes: [
        GoRoute(
          path: '/register',
          builder: (_, _) => RegisterScreen(
            eventCode: 'BROTHER',
            takeSelfie: (_) async {
              picked++;
              File('assets/branding/google_g.png').copySync(selfie.path);
              return selfie.path;
            },
          ),
        ),
        GoRoute(path: '/gallery', builder: (_, _) => page('gallery')),
        GoRoute(
          path: '/sign-in/guest',
          builder: (_, state) => page('code for ${state.extra}'),
        ),
      ],
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SessionController>.value(value: session),
          Provider<GuestRepository>.value(value: guests),
        ],
        child: RepaintBoundary(
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  /// Saves what is on screen when REGISTER_SHOTS names a folder.
  Future<void> shot(WidgetTester tester, String name) async {
    final folder = Platform.environment['REGISTER_SHOTS'];
    if (folder == null) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byType(RepaintBoundary).first,
    );
    await tester.runAsync(() async {
      final fonts =
          jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
      for (final font in fonts.cast<Map<String, dynamic>>()) {
        final loader = FontLoader(font['family'] as String);
        for (final file in font['fonts'] as List) {
          loader.addFont(rootBundle.load((file as Map)['asset'] as String));
        }
        await loader.load();
      }
    });
    // Files are read in real time, but shown only by the test's own clock.
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.5);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$folder/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  testWidgets('Google, a selfie, and the gallery opens without a code', (
    tester,
  ) async {
    await open(tester);
    expect(find.text("Rohan & Meera's Wedding"), findsOneWidget);
    await shot(tester, '1');
    await tap(tester, 'Continue with Google');
    expect(find.text('asha@example.test'), findsOneWidget);
    await shot(tester, '2');

    await tap(tester, 'Take a selfie');
    expect(picked, 0, reason: 'the camera waits for consent');
    await shot(tester, '3');
    await tap(tester, 'I agree, continue');
    expect(picked, 1);
    await shot(tester, '4');

    await tap(tester, 'Get my photos');
    expect(guests.sent, [('asha@example.test', 'proof')]);
    expect(find.text("You're in, Asha"), findsOneWidget);
    await shot(tester, '5');
    await tap(tester, 'Open my gallery');
    expect(session.opened?.token, 'session');
    expect(find.text('gallery'), findsOneWidget);
  });

  testWidgets('dismissing the notice opens nothing', (tester) async {
    await open(tester);
    await tap(tester, 'Continue with Google');
    await tap(tester, 'Upload a photo');
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(picked, 0);
  });

  testWidgets('a typed address still needs a code, on a small phone too', (
    tester,
  ) async {
    await open(tester, size: const Size(320, 568));
    await tap(tester, 'Continue with email');
    await tap(tester, 'Continue');
    expect(find.text('Name is required'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Ravi');
    await tester.enterText(
      find.byType(TextFormField).last,
      'Ravi@example.test',
    );
    await tap(tester, 'Continue');
    await shot(tester, '6');
    await tap(tester, 'Take a selfie');
    await tap(tester, 'I agree, continue');
    await tap(tester, 'Get my photos');
    expect(guests.sent, [('ravi@example.test', null)]);
    await tap(tester, 'Open my gallery');
    expect(session.opened, isNull);
    expect(find.text('code for ravi@example.test'), findsOneWidget);
  });

  testWidgets(
    'a bad selfie is retaken; expired Google proof keeps the selfie',
    (tester) async {
      guests.failures.addAll([
        SelfieRejectedException(),
        ApiException('Your Google sign-in has expired.', statusCode: 403),
      ]);
      await open(tester);
      await tap(tester, 'Continue with Google');
      await tap(tester, 'Take a selfie');
      await tap(tester, 'I agree, continue');
      await tap(tester, 'Get my photos');
      expect(
        find.textContaining('could not find a clear face'),
        findsOneWidget,
      );
      await shot(tester, '7');

      await tap(tester, 'Take a selfie');
      await tap(tester, 'Get my photos');
      expect(find.text('Your Google sign-in has expired.'), findsOneWidget);
      await tap(tester, 'Continue with Google');
      await tap(tester, 'Get my photos');
      expect(find.text("You're in, Asha"), findsOneWidget);
    },
  );

  testWidgets("the server's reason is shown, and fits a small phone", (
    tester,
  ) async {
    const reason =
        'Your face is too dark to match. Please move to brighter light and '
        'take another selfie.';
    guests.failures.add(SelfieRejectedException(reason));
    await open(tester, size: const Size(320, 568));
    await tap(tester, 'Continue with Google');
    expect(find.textContaining('Only you in the frame'), findsOneWidget);
    await shot(tester, '8');
    await tap(tester, 'Take a selfie');
    await tap(tester, 'I agree, continue');
    await tap(tester, 'Get my photos');
    expect(find.text(reason), findsOneWidget);
    expect(find.text('Take a selfie'), findsOneWidget);
    await shot(tester, '9');
  });

  test('a rejection carries the server message, or our own without one', () {
    selfie.writeAsBytesSync([0]);
    Future<void> expectMessage(Map<String, dynamic> status, Matcher message) =>
        expectLater(
          GuestRepository(_FakeApi(status)).register(
            name: 'Asha',
            email: 'asha@example.test',
            eventCode: 'BROTHER',
            selfiePath: selfie.path,
          ),
          throwsA(
            isA<SelfieRejectedException>().having(
              (error) => error.message,
              'message',
              message,
            ),
          ),
        );
    final ours = contains('could not find a clear face');
    return Future.wait([
      expectMessage({
        'status': 'no_face',
        'reason': 'blurry',
        'message': 'Hold still and try again.',
      }, equals('Hold still and try again.')),
      expectMessage({'status': 'no_face'}, ours),
      expectMessage({'status': 'no_face', 'message': ' '}, ours),
      expectMessage({'status': 'failed'}, ours),
    ]);
  });

  testWidgets('closing Google is silent, and a wrong code is caught first', (
    tester,
  ) async {
    session.account = null;
    await open(tester);
    await tap(tester, 'Continue with Google');
    expect(find.text('Continue with email'), findsOneWidget);

    guests.name = null;
    await tester.pumpWidget(const SizedBox());
    await open(tester);
    expect(find.text('We could not find this event'), findsOneWidget);
  });

  testWidgets('the photo wall moves from face to face', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PhotoWall()));
    final places = <Offset>{};
    await tester.pump(const Duration(seconds: 1)); // halfway into a visit
    for (var visit = 0; visit < 8; visit++) {
      await tester.pump(const Duration(seconds: 2));
      final frame = find.descendant(
        of: find.byType(Opacity),
        matching: find.byType(CustomPaint),
      );
      if (tester.any(frame)) places.add(tester.getCenter(frame.first));
    }
    expect(places.length, 4);
  });
}
