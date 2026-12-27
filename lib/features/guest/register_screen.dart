import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_config.dart';
import '../../core/network/api_exception.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/image_tools.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/guest_repository.dart';
import '../../state/session_controller.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/google_button.dart';
import '../../widgets/states.dart';
import '../../widgets/surfaces.dart';
import 'widgets/photo_wall.dart';
import 'widgets/selfie_frame.dart';

/// Who is registering. [idToken] is set only when Google proved the address.
typedef _Guest = ({String name, String email, String? idToken});

/// Guest registration in two steps: who you are, then one selfie.
///
/// This is the only screen that writes biometric data, so consent is a hard
/// gate: neither the camera nor the photo library opens before the notice has
/// been accepted, and the API refuses a registration without it.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({
    super.key,
    required this.eventCode,
    this.takeSelfie = _takeSelfie,
  });

  final String eventCode;

  /// The path of a selfie ready to send, or null if none was chosen.
  /// Replaced in tests, which have no camera.
  final Future<String?> Function(ImageSource source) takeSelfie;

  static Future<String?> _takeSelfie(ImageSource source) async {
    final picked = await ImagePicker().pickImage(
      source: source,
      preferredCameraDevice: CameraDevice.front,
      // No imageQuality: it would compress the selfie twice.
    );
    if (picked == null) return null;
    final selfie = await ImageTools.prepareSelfie(picked.path);
    // The picker's own copy must not stay behind on the phone.
    if (selfie != picked.path) await ImageTools.discard([picked.path]);
    return selfie;
  }

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();

  String _eventName = '';
  bool _eventMissing = false;
  _Guest? _guest;
  bool _typing = false;
  String? _selfiePath;
  bool _consent = false;
  bool _busy = false;
  bool _checking = false;
  String? _error;
  bool _done = false;
  AuthResult? _session;

  @override
  void initState() {
    super.initState();
    _loadEvent();
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    if (_selfiePath != null) ImageTools.discard([_selfiePath!]);
    super.dispose();
  }

  Future<void> _loadEvent() async {
    final code = widget.eventCode.trim();
    if (code.isEmpty) return;
    final name = await context.read<GuestRepository>().eventName(code);
    if (!mounted) return;
    setState(() {
      _eventName = name ?? '';
      _eventMissing = name == null;
    });
  }

  /// Runs [action] with the buttons disabled and shows what went wrong.
  Future<void> _run(
    Future<void> Function() action, {
    required String fallback,
  }) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on ApiException catch (error) {
      _error = error.message;
    } catch (_) {
      _error = fallback;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _continueWithGoogle() => _run(() async {
    final account = await context
        .read<SessionController>()
        .chooseGoogleAccount();
    if (account == null) return;
    _guest = (
      name: account.name,
      email: account.email,
      idToken: account.idToken,
    );
  }, fallback: 'Google sign-in did not work. Please try again.');

  void _continueWithEmail() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _guest = (
        name: _name.text.trim(),
        email: _email.text.trim().toLowerCase(),
        idToken: null,
      );
    });
  }

  /// The next person agrees and is photographed for themselves.
  void _changeGuest() => setState(() {
    _guest = null;
    _error = null;
    _consent = false;
    _dropSelfie();
  });

  Future<void> _pickSelfie(ImageSource source) async {
    if (!_consent && !await _showPrivacyNotice()) return;
    if (!mounted) return;
    await _run(
      () async {
        final selfie = await widget.takeSelfie(source);
        if (selfie == null) return;
        _dropSelfie(); // so retakes do not pile up in temp storage
        _selfiePath = selfie;
      },
      fallback:
          'Could not open that. Allow camera and photo access in Settings.',
    );
  }

  void _dropSelfie() {
    final path = _selfiePath;
    _selfiePath = null;
    if (path != null) ImageTools.discard([path]);
  }

  Future<void> _submit() async {
    final guest = _guest!;
    _checking = true;
    await _run(() async {
      try {
        _session = await context.read<GuestRepository>().register(
          name: guest.name,
          email: guest.email,
          googleIdToken: guest.idToken,
          eventCode: widget.eventCode,
          selfiePath: _selfiePath!,
        );
        _done = true;
      } on SelfieRejectedException {
        _dropSelfie();
        rethrow;
      } on ApiException catch (error) {
        // The Google proof expired: ask again, but keep the selfie.
        if (error.isForbidden) _guest = null;
        rethrow;
      } finally {
        _checking = false;
      }
    }, fallback: 'Registration failed. Please try again.');
  }

  /// Google proved the address, so the gallery opens at once. A typed address
  /// proves nothing: unless they are already signed in with it, the guest
  /// enters an emailed code first.
  ///
  /// Registration stays reachable while signed in (a guest may register for a
  /// second event), so the router does not bounce this route and the navigation
  /// has to be explicit.
  Future<void> _openGallery() => _run(() async {
    final session = context.read<SessionController>();
    final registered = _session;
    final email = _guest!.email;
    if (registered != null) {
      await session.openRegisteredSession(registered);
    } else if (session.isAdmin || session.user?.email.toLowerCase() != email) {
      if (session.isSignedIn) await session.signOut();
      if (mounted) context.go(Routes.guestLogin, extra: email);
      return;
    }
    if (mounted) context.go(Routes.gallery);
  }, fallback: 'Could not open your gallery. Please try again.');

  @override
  Widget build(BuildContext context) {
    if (widget.eventCode.trim().isEmpty) {
      return _notice(
        title: 'No event code',
        message:
            'Scan the QR code shared by your organiser so we know which event '
            'to register you for.',
      );
    }
    if (_eventMissing) {
      return _notice(
        title: 'We could not find this event',
        message:
            'The code may be old or incomplete. Scan the QR code at the event '
            'again, or ask the host for a new one.',
      );
    }

    final step = _done ? 2 : (_guest == null ? 0 : 1);
    return PopScope(
      // Back from the selfie returns to the first step, not to the scanner.
      canPop: !_busy && step != 1,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy) _changeGuest();
      },
      child: Scaffold(
        backgroundColor: AppColors.surface,
        appBar: step == 1
            ? AppBar(
                backgroundColor: AppColors.surface,
                leading: const BackButton(),
                titleSpacing: 0,
                title: Text('Now, one selfie', style: AppText.title),
              )
            : null,
        body: AnimatedSwitcher(
          duration: AppTokens.normal,
          child: KeyedSubtree(
            key: ValueKey(step),
            child: switch (step) {
              0 => _wallPage(_whoStep(), onBack: true),
              1 => SafeArea(child: _selfieStep()),
              _ => _wallPage(_doneStep(), badge: _selfieBadge()),
            },
          ),
        ),
      ),
    );
  }

  /// Photos fill whatever the panel leaves free, so the buttons sit under the
  /// thumb. The page scrolls when the keyboard or a small phone needs it to.
  Widget _wallPage(Widget panel, {bool onBack = false, Widget? badge}) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 210),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          // Ends behind the panel's rounded top, so no photo
                          // shows through the seam below it.
                          const Positioned.fill(bottom: 8, child: PhotoWall()),
                          const Align(
                            alignment: Alignment.bottomCenter,
                            child: SizedBox(
                              height: 32,
                              width: double.infinity,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(32),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (onBack)
                            Positioned(
                              left: 16,
                              top: MediaQuery.paddingOf(context).top + 8,
                              child: AppIconButton(
                                icon: Icons.arrow_back_rounded,
                                tooltip: 'Back',
                                onPressed: () =>
                                    Navigator.of(context).maybePop(),
                              ),
                            ),
                          if (badge != null)
                            Positioned(left: 24, bottom: 10, child: badge),
                        ],
                      ),
                    ),
                  ),
                  ColoredBox(
                    color: AppColors.surface,
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                        child: panel,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _notice({required String title, required String message}) {
    return Scaffold(
      appBar: AppBar(leading: const BackButton()),
      body: StateMessage(
        icon: Icons.qr_code_2_rounded,
        title: title,
        message: message,
        actionLabel: 'Open scanner',
        onAction: () => context.pushReplacement(Routes.scan),
      ),
    );
  }

  Widget _errorBanner() => _error == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: InfoBanner(
            message: _error!,
            icon: Icons.error_outline_rounded,
            tone: ChipTone.danger,
          ),
        );

  Widget _whoStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Your photos from',
          style: AppText.bodyStrong.copyWith(
            fontSize: 15,
            color: AppColors.muted,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          _eventName,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: AppText.display.copyWith(fontSize: 36, height: 1.1),
        ),
        const SizedBox(height: 10),
        Text(
          'Take one selfie and we will find every photo you are in.',
          style: AppText.body.copyWith(fontSize: 15, height: 1.6),
        ),
        const SizedBox(height: 22),
        _errorBanner(),
        GoogleButton(dark: true, onPressed: _busy ? null : _continueWithGoogle),
        const SizedBox(height: 12),
        if (_typing)
          _emailForm()
        else
          AppButton(
            label: 'Continue with email',
            icon: Icons.mail_outline_rounded,
            tone: AppButtonTone.neutral,
            onPressed: _busy
                ? null
                : () => setState(() {
                    _typing = true;
                    _error = null;
                  }),
          ),
        const SizedBox(height: 16),
        Text(
          'Use the same account later to see your photos.',
          textAlign: TextAlign.center,
          style: AppText.caption,
        ),
      ],
    );
  }

  Widget _emailForm() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          AppField(
            label: 'Your name',
            controller: _name,
            icon: Icons.person_outline_rounded,
            textCapitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.name],
            textInputAction: TextInputAction.next,
            validator: (value) => Validate.required(value, field: 'Name'),
          ),
          const SizedBox(height: 16),
          AppField(
            label: 'Email address',
            controller: _email,
            icon: Icons.alternate_email_rounded,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.done,
            validator: Validate.email,
            onSubmitted: (_) => _continueWithEmail(),
            helper:
                'Check the spelling. We email a code here when you open your '
                'photos.',
          ),
          const SizedBox(height: 18),
          AppButton(
            label: 'Continue',
            tone: AppButtonTone.neutral,
            onPressed: _busy ? null : _continueWithEmail,
          ),
        ],
      ),
    );
  }

  Widget _selfieStep() {
    final guest = _guest!;
    final hasSelfie = _selfiePath != null;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Column(
              children: [
                Row(
                  children: [
                    Avatar(label: guest.name),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            guest.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.bodyStrong,
                          ),
                          Text(
                            guest.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.caption,
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: _busy ? null : _changeGuest,
                      child: Text('Change', style: AppText.bodyStrong),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SelfieFrame(path: _selfiePath, checking: _checking),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: Column(
            children: [
              _errorBanner(),
              AppButton(
                label: hasSelfie ? 'Get my photos' : 'Take a selfie',
                icon: hasSelfie
                    ? Icons.auto_awesome_rounded
                    : Icons.camera_alt_rounded,
                busy: _busy,
                onPressed: hasSelfie
                    ? _submit
                    : () => _pickSelfie(ImageSource.camera),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  if (hasSelfie) ...[
                    Expanded(
                      child: AppButton(
                        label: 'Retake',
                        icon: Icons.replay_rounded,
                        tone: AppButtonTone.neutral,
                        onPressed: _busy
                            ? null
                            : () => _pickSelfie(ImageSource.camera),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: AppButton(
                      label: hasSelfie ? 'Upload' : 'Upload a photo',
                      icon: Icons.photo_outlined,
                      tone: AppButtonTone.neutral,
                      onPressed: _busy
                          ? null
                          : () => _pickSelfie(ImageSource.gallery),
                    ),
                  ),
                ],
              ),
              TextButton.icon(
                onPressed: _showPrivacyNotice,
                icon: Icon(
                  Icons.verified_user_outlined,
                  size: 15,
                  color: _consent ? AppColors.success : AppColors.muted,
                ),
                label: Text(
                  _consent
                      ? 'You agreed to the privacy notice. Read'
                      : 'Used only to find your photos, then deleted. Read',
                  style: AppText.caption,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _selfieBadge() {
    return SizedBox.square(
      dimension: 120,
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(34),
              boxShadow: AppColors.cardShadow,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(29),
              child: Image.file(
                File(_selfiePath!),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    const ColoredBox(color: AppColors.surfaceAlt),
              ),
            ),
          ),
          Positioned(
            right: -8,
            bottom: -8,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: wallAccent,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.surface, width: 4),
              ),
              child: const Icon(Icons.check_rounded, size: 21),
            ),
          ),
        ],
      ),
    );
  }

  Widget _doneStep() {
    final guest = _guest!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 22),
        Text(
          "You're in, ${guest.name.split(' ').first}",
          style: AppText.display.copyWith(fontSize: 34),
        ),
        const SizedBox(height: 10),
        Text.rich(
          TextSpan(
            text:
                'We will email you when your photos are ready. '
                'To see them any time, sign in with ',
            children: [TextSpan(text: guest.email, style: AppText.bodyStrong)],
          ),
          style: AppText.body.copyWith(fontSize: 15, height: 1.6),
        ),
        const SizedBox(height: 26),
        _errorBanner(),
        AppButton(
          label: 'Open my gallery',
          icon: Icons.photo_library_rounded,
          busy: _busy,
          onPressed: _openGallery,
        ),
        const SizedBox(height: 12),
        AppButton(
          label: 'Register another guest',
          tone: AppButtonTone.neutral,
          onPressed: _busy ? null : () => context.pushReplacement(Routes.scan),
        ),
      ],
    );
  }

  /// True once the guest has agreed.
  Future<bool> _showPrivacyNotice() async {
    final agreed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 22),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Before we use your face', style: AppText.title),
                const SizedBox(height: 18),
                for (final item in const [
                  (
                    'What we collect',
                    'A photo of your face, plus a mathematical face descriptor '
                        'used only for photo matching.',
                  ),
                  (
                    'Why',
                    'To find and deliver your event photos. Nothing else, ever.',
                  ),
                  (
                    'Where it is stored',
                    'Your selfie is stored on Cloudflare; the '
                        'face descriptor stays in our database.',
                  ),
                  (
                    'Retention',
                    'All face data is permanently deleted '
                        '${AppConfig.retentionDays} days after the event.',
                  ),
                  (
                    'Your rights',
                    'Delete everything instantly from your gallery at any time, '
                        'or email ${AppConfig.supportEmail}.',
                  ),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.$1,
                          style: AppText.bodyStrong.copyWith(fontSize: 13),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.$2,
                          style: AppText.caption.copyWith(height: 1.55),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 8),
                AppButton(
                  label: _consent ? 'Done' : 'I agree, continue',
                  onPressed: () => Navigator.of(sheetContext).pop(true),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (agreed == true && mounted) setState(() => _consent = true);
    return agreed == true;
  }
}
