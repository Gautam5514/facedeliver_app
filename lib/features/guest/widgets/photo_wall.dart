import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';

/// Brand amber, as in the logo.
const wallAccent = Color(0xFFFFB900);

/// [face] is the centre and width of a face, as fractions of the photo.
typedef _Photo = ({String name, ({double x, double y, double width})? face});

const _columns = <List<_Photo>>[
  [
    (name: '10', face: null),
    (name: '14', face: (x: .49, y: .35, width: .26)),
    (name: '01', face: null),
    (name: '06', face: null),
  ],
  [
    (name: '12', face: null),
    (name: '07', face: (x: .28, y: .38, width: .26)),
    (name: '17', face: (x: .40, y: .26, width: .21)),
    (name: '03', face: null),
  ],
  [
    (name: '04', face: null),
    (name: '20', face: (x: .22, y: .32, width: .27)),
    (name: '16', face: null),
    (name: '19', face: null),
  ],
];

/// The order in which the frame visits the faces, hopping across the wall.
const _visits = ['07', '20', '14', '17'];

/// Decoration only: a tilted wall of event photos with a frame that finds one
/// face after another. The same design as the web registration page.
class PhotoWall extends StatefulWidget {
  const PhotoWall({super.key});

  @override
  State<PhotoWall> createState() => _PhotoWallState();
}

class _PhotoWallState extends State<PhotoWall>
    with SingleTickerProviderStateMixin {
  late final AnimationController _cycle = AnimationController(
    vsync: this,
    duration: Duration(seconds: 2 * _visits.length),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _cycle.value = 0.1; // the first face, found
    } else if (!_cycle.isAnimating) {
      _cycle.repeat();
    }
  }

  @override
  void dispose() {
    _cycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const gap = 8.0;
    final width = MediaQuery.sizeOf(context).width + 48;
    final photoWidth = (width - gap * 2) / 3;
    final photoHeight = photoWidth * 17 / 12;

    return ExcludeSemantics(
      child: ClipRect(
        child: ColoredBox(
          color: AppColors.border,
          child: Stack(
            children: [
              for (final (c, column) in _columns.indexed)
                for (final (r, photo) in column.indexed)
                  Positioned(
                    left: -24 + c * (photoWidth + gap),
                    // The middle column sits higher, and the wall leans by 5°.
                    top:
                        (c == 1 ? -104 : -40) -
                        (c - 1) * 12 +
                        r * (photoHeight + gap),
                    width: photoWidth,
                    height: photoHeight,
                    child: Transform.translate(
                      offset: Offset((r - 1) * photoHeight * 0.087, 0),
                      child: Transform.rotate(
                        angle: -5 * math.pi / 180,
                        child: _tile(photo, photoWidth, photoHeight),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tile(_Photo photo, double width, double height) {
    final face = photo.face;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/wall/${photo.name}.webp',
            fit: BoxFit.cover,
          ),
          if (face != null)
            Positioned(
              left: face.x * width - face.width * width * 0.85,
              top: face.y * height - face.width * width * 0.85,
              child: _FaceFrame(
                size: face.width * width * 1.7,
                cycle: _cycle,
                turn: _visits.indexOf(photo.name) / _visits.length,
              ),
            ),
        ],
      ),
    );
  }
}

class _FaceFrame extends AnimatedWidget {
  const _FaceFrame({
    required this.size,
    required Animation<double> cycle,
    required this.turn,
  }) : super(listenable: cycle);

  final double size;

  /// When this face is visited, as a fraction of the cycle.
  final double turn;

  @override
  Widget build(BuildContext context) {
    final cycle = (listenable as Animation<double>).value;
    final t = (cycle - turn) * _visits.length; // 0 to 1 during this visit
    if (t < 0 || t > 1) return const SizedBox.shrink();
    final arrive = Curves.easeOut.transform((t / 0.24).clamp(0, 1));
    final leave = ((t - 0.84) / 0.16).clamp(0.0, 1.0);
    return Opacity(
      opacity: arrive * (1 - leave),
      child: Transform.scale(
        scale: 1.45 - 0.45 * arrive,
        child: CustomPaint(size: Size.square(size), painter: _FramePainter()),
      ),
    );
  }
}

class _FramePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = wallAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final arm = size.width / 3;
    const radius = 11.0;
    // One corner, drawn four times.
    final corner = Path()
      ..moveTo(0, arm)
      ..lineTo(0, radius)
      ..quadraticBezierTo(0, 0, radius, 0)
      ..lineTo(arm, 0);
    for (final (sx, sy) in const [
      (1.0, 1.0),
      (-1.0, 1.0),
      (1.0, -1.0),
      (-1.0, -1.0),
    ]) {
      canvas
        ..save()
        ..translate(sx < 0 ? size.width : 0, sy < 0 ? size.height : 0)
        ..scale(sx, sy)
        ..drawPath(corner, line)
        ..restore();
    }
    final badge = Offset(size.width / 2, size.height);
    canvas.drawCircle(badge, 10, Paint()..color = wallAccent);
    canvas.drawPath(
      Path()
        ..moveTo(badge.dx - 4, badge.dy)
        ..lineTo(badge.dx - 1, badge.dy + 3)
        ..lineTo(badge.dx + 4.5, badge.dy - 3.5),
      Paint()
        ..color = AppColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_FramePainter oldDelegate) => false;
}
