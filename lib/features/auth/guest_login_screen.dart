import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_exception.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../state/session_controller.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/brand_mark.dart';
import '../../widgets/credential_fields.dart';
import '../../widgets/google_button.dart';
import '../../widgets/surfaces.dart';

/// Guests never chose a password — the backend mints an account from the Guest
/// record created when they registered at the event. They sign in with a
/// six-digit code sent to that email.
class GuestLoginScreen extends StatefulWidget {
  const GuestLoginScreen({super.key, this.initialEmail});

  /// Filled in when the guest arrives straight from registering.
  final String? initialEmail;

  @override
  State<GuestLoginScreen> createState() => _GuestLoginScreenState();
}

class _GuestLoginScreenState extends State<GuestLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail);
  final _code = TextEditingController();

  bool _busy = false;
  String? _codeMessage;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  bool get _codeSent => _codeMessage != null;

  Future<bool> _sendCode() {
    final session = context.read<SessionController>();
    return _run(() async {
      final message = await session.requestGuestCode(_email.text);
      if (!mounted) return;
      _code.clear();
      setState(() => _codeMessage = message);
    });
  }

  Future<void> _submit() async {
    if (_busy || !(_formKey.currentState?.validate() ?? false)) return;
    if (!_codeSent) {
      await _sendCode();
      return;
    }
    final session = context.read<SessionController>();
    // The router redirects to the gallery as soon as the session lands.
    await _run(
      () => session.signInAsGuest(email: _email.text, code: _code.text),
    );
  }

  void _changeEmail() => setState(() {
    _codeMessage = null;
    _error = null;
    _code.clear();
  });

  Future<void> _signInWithGoogle() {
    final session = context.read<SessionController>();
    return _run(() => session.signInWithGoogle(asAdmin: false));
  }

  /// Resolves to false when [action] failed.
  Future<bool> _run(Future<void> Function() action) async {
    FocusScope.of(context).unfocus();

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await action();
      return true;
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not sign you in. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(leading: const BackButton()),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const BrandMark(size: 46),
                const SizedBox(height: 26),
                Text('GUEST ACCESS', style: AppText.eyebrow),
                const SizedBox(height: 8),
                Text(
                  _codeSent ? 'Check your email' : 'Welcome back',
                  style: AppText.display,
                ),
                const SizedBox(height: 10),
                Text(
                  _codeMessage ??
                      'Use the email address you gave when you registered at '
                          'the event. We will send a code to open your '
                          'personal gallery.',
                  style: AppText.body.copyWith(height: 1.6),
                ),
                const SizedBox(height: 28),
                AppField(
                  label: 'Email address',
                  controller: _email,
                  hint: 'you@example.com',
                  icon: Icons.alternate_email_rounded,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: TextInputAction.done,
                  validator: Validate.email,
                  enabled: !_codeSent,
                  onSubmitted: (_) => _submit(),
                ),
                if (_codeSent) ...[
                  const SizedBox(height: 16),
                  CodeField(controller: _code, onCompleted: _submit),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  InfoBanner(
                    message: _error!,
                    icon: Icons.error_outline_rounded,
                    tone: ChipTone.danger,
                  ),
                ],
                const SizedBox(height: 22),
                AppButton(
                  label: _codeSent ? 'View my gallery' : 'Email me a code',
                  icon: _codeSent
                      ? Icons.photo_library_rounded
                      : Icons.mark_email_read_outlined,
                  busy: _busy,
                  onPressed: _submit,
                ),
                if (_codeSent)
                  CodeActions(
                    enabled: !_busy,
                    onResend: _sendCode,
                    onChangeEmail: _changeEmail,
                  ),
                GoogleSignInSection(
                  onPressed: _busy ? null : _signInWithGoogle,
                ),
                const SizedBox(height: 22),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceAlt,
                    borderRadius: BorderRadius.circular(AppTokens.rMd),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Not registered yet?',
                        style: AppText.bodyStrong.copyWith(fontSize: 13),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Scan the QR code shared by your event organiser to '
                        'register with a selfie.',
                        style: AppText.caption.copyWith(height: 1.5),
                      ),
                      const SizedBox(height: 13),
                      AppButton(
                        label: 'Scan event QR code',
                        icon: Icons.qr_code_scanner_rounded,
                        tone: AppButtonTone.neutral,
                        size: AppButtonSize.compact,
                        expand: false,
                        onPressed: () => context.push(Routes.scan),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
