import 'package:flutter/material.dart';

class AcadeaseLogo extends StatelessWidget {
  final double size;

  const AcadeaseLogo({
    super.key,
    this.size = 100,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _AcadeaseLogoPainter(),
      ),
    );
  }
}

class _AcadeaseLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();

// Scale the logo.
    canvas.scale(size.width / 600, size.height / 600);

// Adjust the logo's position inside its container.
    canvas.translate(-25, 0);

    const darkBlue = Color(0xFF2438B7);
    const mediumBlue = Color(0xFF1E64C3);
    const lightBlue = Color(0xFF0D9BCC);

    final bluePaint = Paint()
      ..color = darkBlue
      ..style = PaintingStyle.fill;

    // GRADUATION CAP
    final cap = Path()
      ..moveTo(300, 15)
      ..lineTo(470, 105)
      ..lineTo(340, 180)
      ..lineTo(255, 135)
      ..lineTo(240, 105)
      ..lineTo(185, 80)
      ..close();

    canvas.drawPath(cap, bluePaint);

    // CAP INNER WHITE DETAILS
    final whitePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    final capDetail = Path()
      ..moveTo(315, 40)
      ..lineTo(410, 100)
      ..lineTo(335, 145)
      ..lineTo(385, 98)
      ..close();

    canvas.drawPath(capDetail, whitePaint);

    // LEFT SIDE OF CAP
    final leftCap = Path()
      ..moveTo(190, 85)
      ..lineTo(270, 130)
      ..lineTo(280, 185)
      ..lineTo(215, 150)
      ..close();

    canvas.drawPath(leftCap, bluePaint);

    // RIGHT SIDE OF CAP
    final rightCap = Path()
      ..moveTo(285, 150)
      ..lineTo(335, 185)
      ..lineTo(385, 145)
      ..lineTo(380, 180)
      ..lineTo(340, 215)
      ..close();

    canvas.drawPath(rightCap, bluePaint);

    // TASSEL
    final tassel = Paint()
      ..color = darkBlue
      ..strokeWidth = 7
      ..style = PaintingStyle.stroke;

    canvas.drawLine(
      const Offset(195, 90),
      const Offset(200, 200),
      tassel,
    );

    // STAR
    final star = Path()
      ..moveTo(200, 190)
      ..lineTo(209, 211)
      ..lineTo(232, 211)
      ..lineTo(214, 225)
      ..lineTo(221, 247)
      ..lineTo(200, 234)
      ..lineTo(179, 247)
      ..lineTo(186, 225)
      ..lineTo(168, 211)
      ..lineTo(191, 211)
      ..close();

    canvas.drawPath(star, bluePaint);

    // MAIN BLUE GRADIENT
    final gradientPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          darkBlue,
          mediumBlue,
          lightBlue,
        ],
      ).createShader(
        const Rect.fromLTWH(0, 210, 600, 390),
      );

    // LEFT WING / BODY
    final leftWing = Path()
      ..moveTo(260, 220)
      ..lineTo(320, 265)
      ..lineTo(320, 575)
      ..lineTo(185, 475)
      ..quadraticBezierTo(255, 420, 260, 310)
      ..quadraticBezierTo(220, 400, 130, 410)
      ..lineTo(75, 320)
      ..lineTo(145, 220)
      ..quadraticBezierTo(125, 295, 95, 330)
      ..quadraticBezierTo(190, 330, 260, 220)
      ..close();

    canvas.drawPath(leftWing, gradientPaint);

    // RIGHT WING / BODY
    final rightWing = Path()
      ..moveTo(380, 220)
      ..lineTo(340, 265)
      ..lineTo(340, 575)
      ..lineTo(475, 475)
      ..quadraticBezierTo(405, 420, 400, 310)
      ..quadraticBezierTo(440, 400, 530, 410)
      ..lineTo(585, 320)
      ..lineTo(515, 220)
      ..quadraticBezierTo(535, 295, 565, 330)
      ..quadraticBezierTo(470, 330, 380, 220)
      ..close();

    canvas.drawPath(rightWing, gradientPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return false;
  }
}