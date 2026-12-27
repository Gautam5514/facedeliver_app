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

enum _AuthMode { login, signup }

/// Host sign-in and sign-up in one screen.
///
/// Anyone can host. Signing up with a password takes a second step, a code sent
/// to the email, so nobody can open an account under someone else's address.
class AdminAuthScreen extends StatefulWidget {
  const AdminAuthScreen({super.key});

  @override
  State<AdminAuthScreen> createState() => _AdminAuthScreenState();
}

class _AdminAuthScreenState extends State<AdminAuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();

  _AuthMode _mode = _AuthMode.login;
  bool _busy = false;
  String? _error;
  String? _codeMessage;

  bool get _isSignup => _mode == _AuthMode.signup;
  bool get _codeSent => _codeMessage != null;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  void _switchMode(_AuthMode mode) {
    if (_mode == mode) return;
    setState(() {
      _mode = mode;
      _error = null;
      _codeMessage = null;
      _code.clear();
    });
    _formKey.currentState?.reset();
  }

  Future<bool> _sendCode() {
    final session = context.read<SessionController>();
    return _run(() async {
      final message = await session.requestSignupCode(_email.text);
      if (!mounted) return;
      _code.clear();
      setState(() => _codeMessage = message);
    });
  }

  void _changeEmail() => setState(() {
    _codeMessage = null;
    _error = null;
    _code.clear();
  });

  Future<void> _submit() async {
    if (_busy || !(_formKey.currentState?.validate() ?? false)) return;
    if (_isSignup && !_codeSent) {
      await _sendCode();
      return;
    }
    final session = context.read<SessionController>();
    await _run(
      () => _isSignup
          ? session.signUpAsAdmin(
              name: _name.text,
              email: _email.text,
              password: _password.text,
              code: _code.text,
            )
          : session.signInAsAdmin(email: _email.text, password: _password.text),
    );
  }

  Future<void> _signInWithGoogle() async {
    final session = context.read<SessionController>();
    await _run(() => session.signInWithGoogle(asAdmin: true));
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
                  _codeSent
                      ? 'Check your email'
                      : _isSignup
                      ? 'Create account'
                      : 'Sign in',
                  style: AppText.display,
                ),
                const SizedBox(height: 10),
                Text(
                  _codeMessage ??
                      (_isSignup
                          ? 'For anyone with photos to share: a trip, a party, '
                                'a college fest or a wedding.'
                          : 'Create events, upload photos and share the link.'),
                  style: AppText.body.copyWith(height: 1.6),
                ),
                const SizedBox(height: 22),
                _ModeToggle(mode: _mode, onChanged: _switchMode),
                const SizedBox(height: 22),
                if (_isSignup && !_codeSent) ...[
                  AppField(
                    label: 'Full name',
                    controller: _name,
                    hint: 'Aarav Sharma',
                    icon: Icons.person_outline_rounded,
                    textCapitalization: TextCapitalization.words,
                    autofillHints: const [AutofillHints.name],
                    textInputAction: TextInputAction.next,
                    validator: (value) =>
                        Validate.required(value, field: 'Name'),
                  ),
                  const SizedBox(height: 16),
                ],
                AppField(
                  label: 'Email address',
                  controller: _email,
                  hint: 'you@example.com',
                  icon: Icons.alternate_email_rounded,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: TextInputAction.next,
                  validator: Validate.email,
                  enabled: !_codeSent,
                ),
                const SizedBox(height: 16),
                if (_codeSent)
                  CodeField(controller: _code, onCompleted: _submit)
                else
                  PasswordField(
                    controller: _password,
                    isNew: _isSignup,
                    onSubmitted: (_) => _submit(),
                  ),
                if (!_isSignup)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => context.push(
                        Routes.forgotPassword,
                        extra: _email.text.trim(),
                      ),
                      child: const Text('Forgot password?'),
                    ),
                  ),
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
                  label: !_isSignup
                      ? 'Sign in'
                      : _codeSent
                      ? 'Create account'
                      : 'Email me a code',
                  icon: !_isSignup
                      ? Icons.login_rounded
                      : _codeSent
                      ? Icons.person_add_alt_1_rounded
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
                  label: _isSignup
                      ? 'Sign up with Google'
                      : 'Continue with Google',
                  onPressed: _busy ? null : _signInWithGoogle,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Segmented control for login / signup.
class _ModeToggle extends StatelessWidget {
  const _ModeToggle({required this.mode, required this.onChanged});

  final _AuthMode mode;
  final ValueChanged<_AuthMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(AppTokens.rMd),
      ),
      child: Row(
        children: [
          _segment('Sign in', _AuthMode.login),
          _segment('Create account', _AuthMode.signup),
        ],
      ),
    );
  }

  Widget _segment(String label, _AuthMode value) {
    final selected = mode == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => onChanged(value),
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: AppTokens.fast,
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: selected ? AppColors.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: selected ? AppColors.cardShadow : null,
          ),
          child: Center(
            child: Text(
              label,
              style: AppText.bodyStrong.copyWith(
                fontSize: 13,
                color: selected ? AppColors.ink : AppColors.muted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
