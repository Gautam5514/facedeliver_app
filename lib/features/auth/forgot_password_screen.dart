import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_exception.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../state/session_controller.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/brand_mark.dart';
import '../../widgets/credential_fields.dart';
import '../../widgets/feedback.dart';
import '../../widgets/surfaces.dart';

/// Hosts prove the email is theirs with a code, then choose a password.
/// Also how an account made with Google gets its first password.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail});

  final String? initialEmail;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail);
  final _code = TextEditingController();
  final _password = TextEditingController();

  bool _busy = false;
  String? _error;
  String? _codeMessage;

  bool get _codeSent => _codeMessage != null;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<bool> _sendCode() {
    final session = context.read<SessionController>();
    return _run(() async {
      final message = await session.requestPasswordReset(_email.text);
      if (!mounted) return;
      _code.clear();
      setState(() => _codeMessage = message);
    });
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!_codeSent) {
      await _sendCode();
      return;
    }
    final session = context.read<SessionController>();
    final done = await _run(
      () => session.resetPassword(
        email: _email.text,
        code: _code.text,
        password: _password.text,
      ),
    );
    if (!done || !mounted) return;
    showSnack(
      context,
      'Your password has been reset.',
      tone: SnackTone.success,
    );
    context.go(Routes.adminDashboard);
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
        setState(() => _error = 'Something went wrong. Please try again.');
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
                Text('SHARE PHOTOS', style: AppText.eyebrow),
                const SizedBox(height: 8),
                Text(
                  _codeSent ? 'Choose a new password' : 'Reset password',
                  style: AppText.display,
                ),
                const SizedBox(height: 10),
                Text(
                  _codeMessage ??
                      'Enter the email you signed up with and we will send '
                          'you a 6-digit code.',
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
                  CodeField(controller: _code),
                  const SizedBox(height: 16),
                  PasswordField(
                    label: 'New password',
                    controller: _password,
                    isNew: true,
                    onSubmitted: (_) => _submit(),
                  ),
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
                  label: _codeSent ? 'Reset password' : 'Email me a code',
                  icon: _codeSent
                      ? Icons.lock_reset_rounded
                      : Icons.mark_email_read_outlined,
                  busy: _busy,
                  onPressed: _submit,
                ),
                if (_codeSent)
                  CodeActions(
                    enabled: !_busy,
                    onResend: _sendCode,
                    onChangeEmail: () => setState(() {
                      _codeMessage = null;
                      _error = null;
                      _code.clear();
                    }),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
