import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import 'app_field.dart';

/// Six boxes drawn under one real input, so paste and autofill keep working.
class CodeField extends StatefulWidget {
  const CodeField({super.key, required this.controller, this.onCompleted});

  final TextEditingController controller;

  /// Called when the sixth digit is entered.
  final VoidCallback? onCompleted;

  @override
  State<CodeField> createState() => _CodeFieldState();
}

class _CodeFieldState extends State<CodeField> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FormField<String>(
      validator: (_) =>
          widget.controller.text.length == 6 ? null : 'Enter the 6-digit code',
      builder: (field) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('6-DIGIT CODE', style: AppText.eyebrow),
          const SizedBox(height: 7),
          SizedBox(
            height: 56,
            child: Stack(
              children: [
                ExcludeSemantics(
                  child: ListenableBuilder(
                    listenable: Listenable.merge([widget.controller, _focus]),
                    builder: (_, _) => Row(
                      spacing: 8,
                      children: [
                        for (var i = 0; i < 6; i++)
                          Expanded(child: _box(i, field.hasError)),
                      ],
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Semantics(
                    label: '6-digit code',
                    child: TextField(
                      controller: widget.controller,
                      focusNode: _focus,
                      autofocus: true,
                      showCursor: false,
                      expands: true,
                      maxLines: null,
                      keyboardType: TextInputType.number,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      style: const TextStyle(color: Colors.transparent),
                      decoration: const InputDecoration(
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                      onChanged: (value) {
                        field.didChange(value);
                        if (value.length == 6) widget.onCompleted?.call();
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (field.hasError) ...[
            const SizedBox(height: 6),
            Text(
              field.errorText!,
              style: AppText.micro.copyWith(color: AppColors.danger),
            ),
          ],
        ],
      ),
    );
  }

  Widget _box(int index, bool hasError) {
    final text = widget.controller.text;
    final isNext = _focus.hasFocus && index == text.length.clamp(0, 5);
    return AnimatedContainer(
      duration: AppTokens.fast,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTokens.rSm),
        border: Border.all(
          color: hasError
              ? AppColors.danger
              : isNext
              ? AppColors.ink
              : AppColors.border,
          width: isNext ? 1.6 : 1,
        ),
      ),
      child: Text(
        index < text.length ? text[index] : '',
        style: AppText.display.copyWith(fontSize: 22),
      ),
    );
  }
}

/// Shown under a code. The server sends at most one code a minute.
class CodeActions extends StatefulWidget {
  const CodeActions({
    super.key,
    required this.enabled,
    required this.onResend,
    required this.onChangeEmail,
  });

  final bool enabled;

  /// Resolves to false when no code could be requested.
  final Future<bool> Function() onResend;
  final VoidCallback onChangeEmail;

  @override
  State<CodeActions> createState() => _CodeActionsState();
}

class _CodeActionsState extends State<CodeActions> {
  Timer? _timer;
  int _wait = 0;

  @override
  void initState() {
    super.initState();
    _startWaiting();
  }

  void _startWaiting() {
    _wait = 60;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _wait--);
      if (_wait == 0) timer.cancel();
    });
  }

  Future<void> _resend() async {
    if (await widget.onResend() && mounted) setState(_startWaiting);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        children: [
          TextButton(
            onPressed: widget.enabled ? widget.onChangeEmail : null,
            child: const Text('Change email'),
          ),
          TextButton(
            onPressed: widget.enabled && _wait == 0 ? _resend : null,
            child: Text(_wait == 0 ? 'Resend code' : 'Resend in ${_wait}s'),
          ),
        ],
      ),
    );
  }
}

/// Password input with a show/hide switch. A [isNew] password must be long
/// enough and gets a strength meter.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    this.label = 'Password',
    this.isNew = false,
    this.textInputAction = TextInputAction.done,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final bool isNew;
  final TextInputAction textInputAction;
  final void Function(String)? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AppField(
          label: widget.label,
          controller: widget.controller,
          hint: widget.isNew ? 'At least 8 characters' : '••••••••',
          icon: Icons.lock_outline_rounded,
          obscure: _obscure,
          autofillHints: [
            widget.isNew ? AutofillHints.newPassword : AutofillHints.password,
          ],
          textInputAction: widget.textInputAction,
          validator: widget.isNew
              ? Validate.password
              : (value) => Validate.required(value, field: widget.label),
          onSubmitted: widget.onSubmitted,
          trailing: GestureDetector(
            onTap: () => setState(() => _obscure = !_obscure),
            child: Text(
              _obscure ? 'SHOW' : 'HIDE',
              style: AppText.eyebrow.copyWith(color: AppColors.muted),
            ),
          ),
        ),
        if (widget.isNew)
          ValueListenableBuilder(
            valueListenable: widget.controller,
            builder: (_, value, _) => _strength(value.text),
          ),
      ],
    );
  }

  Widget _strength(String value) {
    if (value.isEmpty) return const SizedBox.shrink();
    final kinds = [
      '[a-z]',
      '[A-Z]',
      r'\d',
      '[^A-Za-z0-9]',
    ].where((kind) => RegExp(kind).hasMatch(value)).length;
    final (score, label, color) = switch (value.length) {
      < 8 => (1, 'Too short — use at least 8 characters', AppColors.danger),
      >= 12 when kinds >= 3 => (4, 'Strong password', AppColors.success),
      _ when kinds >= 2 => (3, 'Good password', AppColors.success),
      _ => (2, 'Fair — add numbers or symbols', AppColors.warning),
    };
    return Padding(
      padding: const EdgeInsets.only(top: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            spacing: 6,
            children: [
              for (var i = 1; i <= 4; i++)
                Expanded(
                  child: AnimatedContainer(
                    duration: AppTokens.fast,
                    height: 4,
                    decoration: BoxDecoration(
                      color: i <= score ? color : AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(label, style: AppText.micro.copyWith(color: AppColors.muted)),
        ],
      ),
    );
  }
}
