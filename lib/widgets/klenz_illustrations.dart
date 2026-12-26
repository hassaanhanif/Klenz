import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/klenz_theme.dart';

enum KlenzIllustrationType {
  claimAuditing,
  policyVerification,
  instantReports,
}

class KlenzMedicalIllustration extends StatelessWidget {
  final KlenzIllustrationType type;
  final double size;

  const KlenzMedicalIllustration({
    super.key,
    required this.type,
    this.size = 260,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 0.90,
      child: CustomPaint(
        painter: _MedicalIllustrationPainter(type: type),
      ),
    );
  }
}

class _MedicalIllustrationPainter extends CustomPainter {
  final KlenzIllustrationType type;
  _MedicalIllustrationPainter({required this.type});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Soft organic blue backdrop matching KLENZ reference
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.48, h * 0.54), width: w * 0.86, height: h * 0.72),
      Paint()..color = const Color(0xFFE3EEFF).withValues(alpha: 0.75),
    );
    canvas.drawCircle(
      Offset(w * 0.78, h * 0.28),
      w * 0.14,
      Paint()..color = const Color(0xFFD5E6FF).withValues(alpha: 0.55),
    );

    switch (type) {
      case KlenzIllustrationType.claimAuditing:
        _drawCleanDoctorAndChecklist(canvas, w, h);
        break;
      case KlenzIllustrationType.policyVerification:
        _drawPolicyShield(canvas, w, h);
        break;
      case KlenzIllustrationType.instantReports:
        _drawAnalyticsCard(canvas, w, h);
        break;
    }
  }

  void _drawCleanDoctorAndChecklist(Canvas canvas, double w, double h) {
    // 1. Clean Checklist Card on the left
    final card = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.08, h * 0.18, w * 0.44, h * 0.62),
      const Radius.circular(18),
    );
    canvas.drawRRect(card.shift(const Offset(0, 7)), Paint()..color = const Color(0x1410285A));
    canvas.drawRRect(card, Paint()..color = Colors.white);

    // Subtle header bar
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.15, h * 0.24, w * 0.24, 6), const Radius.circular(3)),
      Paint()..color = const Color(0xFFC5DCFF),
    );

    // Three checkmark rows
    for (int i = 0; i < 3; i++) {
      final y = h * (0.35 + i * 0.145);
      final cb = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.14, y, w * 0.08, w * 0.08),
        const Radius.circular(6),
      );
      canvas.drawRRect(cb, Paint()..color = KlenzColors.primaryLight);
      _drawCheck(canvas, Offset(w * 0.16, y + w * 0.04), w * 0.042, KlenzColors.primary, 2.3);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.25, y + 3, w * 0.20, 5.5), const Radius.circular(3)),
        Paint()..color = const Color(0xFFDDE9FF),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.25, y + 13, w * 0.13, 4.5), const Radius.circular(2.5)),
        Paint()..color = const Color(0xFFEDF3FF),
      );
    }

    // 2. Friendly Professional Doctor Character (clean modern flat vector)
    final cx = w * 0.69;

    // Soft shoulder shadow
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, h * 0.87), width: w * 0.36, height: h * 0.06),
      Paint()..color = const Color(0xFFCADCFF).withValues(alpha: 0.6),
    );

    // Hair silhouette behind head
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, h * 0.34), width: w * 0.25, height: h * 0.31),
        const Radius.circular(42),
      ),
      Paint()..color = const Color(0xFF143C99),
    );

    // White Medical Lab Coat
    final coat = Path()
      ..moveTo(cx - w * 0.19, h * 0.86)
      ..quadraticBezierTo(cx - w * 0.18, h * 0.50, cx - w * 0.07, h * 0.45)
      ..lineTo(cx + w * 0.07, h * 0.45)
      ..quadraticBezierTo(cx + w * 0.18, h * 0.50, cx + w * 0.19, h * 0.86)
      ..close();
    canvas.drawPath(coat, Paint()..color = Colors.white);

    // Subtle coat lapels
    final lapelPaint = Paint()
      ..color = const Color(0xFFE3ECFC)
      ..style = PaintingStyle.fill;
    canvas.drawPath(
      Path()
        ..moveTo(cx - w * 0.07, h * 0.45)
        ..lineTo(cx - w * 0.02, h * 0.64)
        ..lineTo(cx - w * 0.10, h * 0.56)
        ..close(),
      lapelPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(cx + w * 0.07, h * 0.45)
        ..lineTo(cx + w * 0.02, h * 0.64)
        ..lineTo(cx + w * 0.10, h * 0.56)
        ..close(),
      lapelPaint,
    );

    // Blue Medical Scrub V-neck
    canvas.drawPath(
      Path()
        ..moveTo(cx - w * 0.06, h * 0.45)
        ..lineTo(cx + w * 0.06, h * 0.45)
        ..lineTo(cx, h * 0.63)
        ..close(),
      Paint()..color = const Color(0xFF4F90FF),
    );

    // Neck & Head
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, h * 0.42), width: w * 0.07, height: h * 0.09),
        const Radius.circular(8),
      ),
      Paint()..color = const Color(0xFFFED3BC),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, h * 0.30), width: w * 0.19, height: h * 0.23),
      Paint()..color = const Color(0xFFFFDFCD),
    );

    // Smooth curved hair fringe
    final fringe = Path()
      ..moveTo(cx - w * 0.10, h * 0.28)
      ..quadraticBezierTo(cx - w * 0.08, h * 0.17, cx + w * 0.03, h * 0.18)
      ..quadraticBezierTo(cx + w * 0.10, h * 0.20, cx + w * 0.10, h * 0.29)
      ..quadraticBezierTo(cx + w * 0.05, h * 0.23, cx - w * 0.02, h * 0.24)
      ..quadraticBezierTo(cx - w * 0.07, h * 0.25, cx - w * 0.10, h * 0.28)
      ..close();
    canvas.drawPath(fringe, Paint()..color = const Color(0xFF143C99));

    // Gentle eyes & warm smile
    final eyePaint = Paint()..color = KlenzColors.navy;
    canvas.drawCircle(Offset(cx - w * 0.035, h * 0.30), 2.1, eyePaint);
    canvas.drawCircle(Offset(cx + w * 0.035, h * 0.30), 2.1, eyePaint);
    canvas.drawArc(
      Rect.fromCenter(center: Offset(cx, h * 0.335), width: w * 0.055, height: h * 0.032),
      0.15,
      math.pi - 0.3,
      false,
      Paint()
        ..color = const Color(0xFFD97E73)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.9
        ..strokeCap = StrokeCap.round,
    );

    // Minimal clean stethoscope
    final steth = Path()
      ..moveTo(cx - w * 0.06, h * 0.46)
      ..quadraticBezierTo(cx - w * 0.09, h * 0.62, cx - w * 0.01, h * 0.67)
      ..quadraticBezierTo(cx + w * 0.07, h * 0.68, cx + w * 0.08, h * 0.56);
    canvas.drawPath(
      steth,
      Paint()
        ..color = const Color(0xFF284378)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(Offset(cx + w * 0.08, h * 0.57), 5.0, Paint()..color = KlenzColors.primary);
    canvas.drawCircle(Offset(cx + w * 0.08, h * 0.57), 2.2, Paint()..color = Colors.white);

    // Smartphone held on left with crisp KLENZ check badge
    final phone = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.43, h * 0.39, w * 0.135, h * 0.24),
      const Radius.circular(10),
    );
    canvas.drawRRect(phone.shift(const Offset(0, 4)), Paint()..color = const Color(0x1810285A));
    canvas.drawRRect(phone, Paint()..color = KlenzColors.navy);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.445, h * 0.415, w * 0.105, h * 0.19), const Radius.circular(6)),
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(Offset(w * 0.498, h * 0.51), w * 0.036, Paint()..color = KlenzColors.primaryLight);
    _drawCheck(canvas, Offset(w * 0.48, h * 0.51), w * 0.036, KlenzColors.primary, 2.4);
  }

  void _drawPolicyShield(Canvas canvas, double w, double h) {
    final docRect = RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.20, h * 0.16, w * 0.50, h * 0.68), const Radius.circular(20));
    canvas.drawRRect(docRect.shift(const Offset(0, 8)), Paint()..color = KlenzColors.shadow);
    canvas.drawRRect(docRect, Paint()..color = Colors.white);
    for (int i = 0; i < 4; i++) {
      final y = h * (0.28 + i * 0.11);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.27, y, w * (i == 3 ? 0.22 : 0.34), 8), const Radius.circular(4)),
        Paint()..color = i == 0 ? KlenzColors.primarySoft : KlenzColors.divider,
      );
    }
    final cx = w * 0.68;
    final cy = h * 0.62;
    canvas.drawCircle(Offset(cx, cy), w * 0.15, Paint()..color = KlenzColors.primary);
    _drawCheck(canvas, Offset(cx - w * 0.06, cy), w * 0.12, Colors.white, 3.0);
  }

  void _drawAnalyticsCard(Canvas canvas, double w, double h) {
    final card = RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.14, h * 0.18, w * 0.72, h * 0.62), const Radius.circular(22));
    canvas.drawRRect(card.shift(const Offset(0, 8)), Paint()..color = KlenzColors.shadow);
    canvas.drawRRect(card, Paint()..color = Colors.white);
    final barHeights = [0.22, 0.34, 0.26, 0.40, 0.32];
    for (int i = 0; i < barHeights.length; i++) {
      final bh = h * barHeights[i];
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(w * (0.22 + i * 0.115), h * 0.70 - bh, w * 0.065, bh), const Radius.circular(8)),
        Paint()..color = i == 3 ? KlenzColors.primary : KlenzColors.primarySoft,
      );
    }
    final rc = Offset(w * 0.73, h * 0.28);
    canvas.drawCircle(rc, w * 0.08, Paint()..color = KlenzColors.primaryLight..style = PaintingStyle.stroke..strokeWidth = 7);
    canvas.drawArc(
      Rect.fromCircle(center: rc, radius: w * 0.08),
      -math.pi / 2,
      math.pi * 1.45,
      false,
      Paint()..color = KlenzColors.primary..style = PaintingStyle.stroke..strokeWidth = 7..strokeCap = StrokeCap.round,
    );
  }

  void _drawCheck(Canvas canvas, Offset start, double size, Color color, double stroke) {
    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..lineTo(start.dx + size * 0.36, start.dy + size * 0.36)
      ..lineTo(start.dx + size, start.dy - size * 0.34);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = stroke
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _MedicalIllustrationPainter oldDelegate) =>
      oldDelegate.type != type;
}
