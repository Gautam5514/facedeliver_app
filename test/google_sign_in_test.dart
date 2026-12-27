import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:facedeliver/core/network/api_exception.dart';
import 'package:facedeliver/features/auth/admin_auth_screen.dart';
import 'package:facedeliver/features/auth/guest_login_screen.dart';
import 'package:facedeliver/state/session_controller.dart';

class _FakeSession extends ChangeNotifier implements SessionController {
  final calls = <bool>[];
  String? failure;

  @override
  Future<void> signInWithGoogle({required bool asAdmin}) async {
    calls.add(asAdmin);
    if (failure != null) throw ApiException(failure!);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

Future<_FakeSession> _open(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(1200, 3600);
  addTearDown(tester.view.reset);
  final session = _FakeSession();
  await tester.pumpWidget(
    ChangeNotifierProvider<SessionController>.value(
      value: session,
      child: MaterialApp(home: screen),
    ),
  );
  return session;
}

void main() {
  testWidgets('a guest needs no email to use Google, and sees errors', (
    tester,
  ) async {
    final session = await _open(tester, const GuestLoginScreen());
    session.failure = 'Not registered for any event.';
    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    expect(session.calls, [false]);
    expect(find.text('Not registered for any event.'), findsOneWidget);
  });

  testWidgets('anyone can sign up as a host with Google', (tester) async {
    final session = await _open(tester, const AdminAuthScreen());
    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create account').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Invite'), findsNothing);
    await tester.tap(find.text('Sign up with Google'));
    await tester.pumpAndSettle();
    expect(session.calls, [true, true]);
  });
}
