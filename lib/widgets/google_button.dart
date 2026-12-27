import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';

/// "or" divider followed by the Google button, for use under a sign-in form.
class GoogleSignInSection extends StatelessWidget {
  const GoogleSignInSection({
    super.key,
    required this.onPressed,
    this.label = 'Continue with Google',
  });

  final VoidCallback? onPressed;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            children: [
              const Expanded(child: Divider(color: AppColors.border)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text('or', style: AppText.caption),
              ),
              const Expanded(child: Divider(color: AppColors.border)),
            ],
          ),
        ),
        GoogleButton(onPressed: onPressed, label: label),
      ],
    );
  }
}

class GoogleButton extends StatelessWidget {
  const GoogleButton({
    super.key,
    required this.onPressed,
    this.label = 'Continue with Google',
    this.dark = false,
  });

  final VoidCallback? onPressed;
  final String label;

  /// For when it is the main action on the screen.
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppTokens.rMd);

    return Opacity(
      opacity: onPressed == null ? 0.45 : 1,
      child: Material(
        color: dark ? AppColors.ink : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: dark ? AppColors.ink : AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            height: 52,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: EdgeInsets.all(dark ? 4 : 0),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: Image.asset(
                    'assets/branding/google_g.png',
                    width: 20,
                    height: 20,
                    excludeFromSemantics: true,
                  ),
                ),
                const SizedBox(width: 11),
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.button.copyWith(
                      fontSize: 14.5,
                      color: dark ? Colors.white : AppColors.ink,
                    ),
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
