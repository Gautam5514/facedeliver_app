import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:facedeliver/core/network/api_exception.dart';
import 'package:facedeliver/core/router/app_router.dart';
import 'package:facedeliver/core/theme/app_theme.dart';
import 'package:facedeliver/data/models/app_user.dart';
import 'package:facedeliver/state/session_controller.dart';
import 'package:facedeliver/widgets/app_button.dart';

const _guest = AppUser(
  id: '1',
  name: 'Ravi',
  email: 'ravi@example.test',
  role: UserRole.admin,
  hasPassword: false,
);

class _FakeSession extends ChangeNotifier implements SessionController {
  final calls = <String>[];
  String? failure;

  @override
  AppUser? user;
  @override
  SessionStatus get status =>
      user == null ? SessionStatus.signedOut : SessionStatus.signedIn;
  @override
  bool get isSignedIn => user != null;
  @override
  bool get isAdmin => user?.isAdmin ?? false;

  void _record(String call) {
    calls.add(call);
    if (failure != null) throw ApiException(failure!);
  }

  @override
  Future<String> requestGuestCode(String email) async {
    _record('code $email');
    return 'A code is on its way.';
  }

  @override
  Future<void> signInAsGuest({
    required String email,
    required String code,
  }) async => _record('guest $email $code');

  @override
  Future<String> requestSignupCode(String email) async {
    _record('signup code $email');
    return 'A code is on its way.';
  }

  @override
  Future<void> signUpAsAdmin({
    required String name,
    required String email,
    required String password,
    required String code,
  }) async => _record('signup $name $email $password $code');

  @override
  Future<String> requestPasswordReset(String email) async {
    _record('forgot $email');
    return 'A code is on its way.';
  }

  @override
  Future<void> resetPassword({
    required String email,
    required String code,
    required String password,
  }) async => _record('reset $email $code $password');

  @override
  Future<void> changePassword({
    required String current,
    required String next,
  }) async => _record('change $current $next');

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

Future<GoRouter> _open(
  WidgetTester tester,
  _FakeSession session,
  String location,
) async {
  tester.view.physicalSize = const Size(1200, 3600);
  addTearDown(tester.view.reset);
  final router = buildRouter(session)..go(location);
  await tester.pumpWidget(
    ChangeNotifierProvider<SessionController>.value(
      value: session,
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

Finder _input(int index) => find.byType(EditableText).at(index);

void main() {
  testWidgets('a forgotten password is reset with an emailed code', (
    tester,
  ) async {
    final session = _FakeSession();
    await _open(tester, session, Routes.adminAuth);
    await tester.enterText(_input(0), 'a@example.test');
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Email me a code'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(session.calls, ['forgot a@example.test']);
    expect(find.text('A code is on its way.'), findsOneWidget);
    expect(find.text('Resend in 60s'), findsOneWidget);

    await tester.enterText(_input(1), '12 34');
    await tester.enterText(_input(2), 'short');
    await tester.tap(find.widgetWithText(AppButton, 'Reset password'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Enter the 6-digit code'), findsOneWidget);
    expect(find.text('Use at least 8 characters'), findsOneWidget);
    expect(session.calls, hasLength(1));

    session.failure = 'That code is wrong.';
    await tester.enterText(_input(1), '123456');
    await tester.enterText(_input(2), 'new-password-1');
    await tester.tap(find.widgetWithText(AppButton, 'Reset password'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(session.calls.last, 'reset a@example.test 123456 new-password-1');
    expect(find.text('That code is wrong.'), findsOneWidget);

    session.failure = null;
    for (var i = 0; i < 61; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.tap(find.text('Resend code'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(session.calls.last, 'forgot a@example.test');
    expect(find.textContaining('Resend in'), findsOneWidget);
  });

  testWidgets('a guest signs in with an emailed code', (tester) async {
    final session = _FakeSession();
    await _open(tester, session, Routes.guestLogin);
    await tester.enterText(_input(0), 'ravi@example.test');
    await tester.tap(find.text('Email me a code'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(_input(1), '654321');
    await tester.pump(const Duration(milliseconds: 400));
    expect(session.calls, [
      'code ravi@example.test',
      'guest ravi@example.test 654321',
    ]);
  });

  testWidgets('a new host confirms their email, then gets an account', (
    tester,
  ) async {
    final session = _FakeSession();
    await _open(tester, session, Routes.adminAuth);
    await tester.tap(find.text('Create account').first);
    await tester.pumpAndSettle();

    await tester.enterText(_input(0), 'Asha');
    await tester.enterText(_input(1), 'asha@example.test');
    await tester.enterText(_input(2), 'short');
    await tester.tap(find.text('Email me a code'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(session.calls, isEmpty);

    await tester.enterText(_input(2), 'password-123');
    await tester.tap(find.text('Email me a code'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(session.calls, ['signup code asha@example.test']);
    expect(find.text('A code is on its way.'), findsOneWidget);

    session.failure = 'That code is wrong.';
    await tester.enterText(_input(1), '111111');
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('That code is wrong.'), findsOneWidget);

    session.failure = null;
    await tester.enterText(_input(1), '123456');
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      session.calls.last,
      'signup Asha asha@example.test password-123 123456',
    );

    await tester.tap(find.text('Change email'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Asha'), findsOneWidget);
    expect(find.text('Email me a code'), findsOneWidget);
  });

  testWidgets('an organiser who uses Google is offered a first password', (
    tester,
  ) async {
    final session = _FakeSession()..user = _guest;
    await _open(tester, session, Routes.adminProfile);
    await tester.tap(find.text('Set a password'));
    await tester.pumpAndSettle();
    expect(find.text('ravi@example.test'), findsOneWidget);
    expect(find.text('Email me a code'), findsOneWidget);
  });

  testWidgets('an organiser changes their password', (tester) async {
    final session = _FakeSession()
      ..user = AppUser.fromJson(const {'id': '1', 'role': 'admin'});
    await _open(tester, session, Routes.adminProfile);
    await tester.tap(find.text('Change password'));
    await tester.pumpAndSettle();
    await tester.enterText(_input(0), 'old-password');
    await tester.enterText(_input(1), 'new-password-1');
    await tester.tap(find.widgetWithText(AppButton, 'Change password'));
    await tester.pumpAndSettle();
    expect(session.calls, ['change old-password new-password-1']);
    expect(find.text('Profile'), findsOneWidget);
  });
}
