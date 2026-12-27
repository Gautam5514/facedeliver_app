import 'dart:io';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';

/// The selfie surface: a face-shaped guide, then the photo, then a moving scan
/// line while the server checks it.
class SelfieFrame extends StatelessWidget {
  const SelfieFrame({super.key, required this.path, required this.checking});

  final String? path;
  final bool checking;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      // Keeps the buttons below in view on short phones.
      constraints: BoxConstraints(
        maxHeight: math.max(260, MediaQuery.sizeOf(context).height * 0.5),
      ),
      child: AspectRatio(
        aspectRatio: 4 / 5,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: ColoredBox(
            color: AppColors.surfaceAlt,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (path == null)
                  const _Guide()
                else
                  Image.file(File(path!), fit: BoxFit.cover),
                if (checking) const _ScanLine(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Guide extends StatelessWidget {
  const _Guide();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _OvalPainter(),
      child: Center(
        // Shrinks to stay inside the oval on small phones and with large text.
        child: FractionallySizedBox(
          widthFactor: 0.54,
          heightFactor: 0.5,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'Find good light\nFace the camera\nNo sunglasses\n'
              'Only you in the frame',
              textAlign: TextAlign.center,
              style: AppText.body.copyWith(
                color: AppColors.inkSoft,
                height: 1.8,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OvalPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final oval = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: size.width * 0.64,
      height: size.height * 0.68,
    );
    final paint = Paint()
      ..color = AppColors.warning
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    const dots = 72;
    for (var i = 0; i < dots; i++) {
      canvas.drawArc(oval, 2 * math.pi * i / dots, 0.012, false, paint);
    }
  }

  @override
  bool shouldRepaint(_OvalPainter oldDelegate) => false;
}

class _ScanLine extends StatefulWidget {
  const _ScanLine();

  @override
  State<_ScanLine> createState() => _ScanLineState();
}

class _ScanLineState extends State<_ScanLine>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat(reverse: true);

  late final Animation<Alignment> _position = AlignmentTween(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.3),
      child: AlignTransition(
        alignment: _position,
        child: Container(
          height: 90,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x00FFB900), Color(0x4DFFB900)],
            ),
            border: Border(
              bottom: BorderSide(color: Color(0xFFFFB900), width: 2),
            ),
          ),
        ),
      ),
    );
  }
}
