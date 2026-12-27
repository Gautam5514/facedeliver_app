import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_exception.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../state/session_controller.dart';
import '../../widgets/app_button.dart';
import '../../widgets/credential_fields.dart';
import '../../widgets/feedback.dart';
import '../../widgets/surfaces.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();

  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<SessionController>().changePassword(
        current: _current.text,
        next: _next.text,
      );
      if (!mounted) return;
      showSnack(
        context,
        'Password changed. Other devices have been signed out.',
        tone: SnackTone.success,
      );
      context.pop();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not change your password.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: const Text('Change password'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
          children: [
            Text(
              'Changing your password signs you out on every other device.',
              style: AppText.body.copyWith(height: 1.6),
            ),
            const SizedBox(height: 24),
            PasswordField(
              label: 'Current password',
              controller: _current,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 16),
            PasswordField(
              label: 'New password',
              controller: _next,
              isNew: true,
              onSubmitted: (_) => _submit(),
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
              label: 'Change password',
              icon: Icons.lock_reset_rounded,
              busy: _busy,
              onPressed: _submit,
            ),
            const SizedBox(height: 10),
            AppButton(
              label: 'Forgot your current password?',
              tone: AppButtonTone.ghost,
              onPressed: () => context.push(
                Routes.forgotPassword,
                extra: context.read<SessionController>().user?.email,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
