import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/klenz_theme.dart';

/// KLENZ brand mark: Blue shield with white medical cross + bold navy wordmark.
class KlenzLogo extends StatelessWidget {
  final double iconSize;
  final double fontSize;
  final bool showWordmark;

  const KlenzLogo({
    super.key,
    this.iconSize = 30,
    this.fontSize = 24,
    this.showWordmark = true,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(
          size: Size(iconSize, iconSize * 1.12),
          painter: _ShieldCrossPainter(),
        ),
        if (showWordmark) ...[
          const SizedBox(width: 9),
          Text(
            'KLENZ',
            style: TextStyle(
              color: KlenzColors.navy,
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ],
    );
  }
}

class _ShieldCrossPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final shieldPath = Path()
      ..moveTo(w * 0.5, 0)
      ..lineTo(w * 0.94, h * 0.16)
      ..quadraticBezierTo(w * 0.96, h * 0.65, w * 0.5, h)
      ..quadraticBezierTo(w * 0.04, h * 0.65, w * 0.06, h * 0.16)
      ..close();

    final shieldPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF2B7BFF), KlenzColors.primary],
      ).createShader(Rect.fromLTWH(0, 0, w, h));

    canvas.drawPath(shieldPath, shieldPaint);

    final crossPaint = Paint()..color = Colors.white;
    final armThickness = w * 0.19;
    final armLength = w * 0.50;
    final cx = w * 0.5;
    final cy = h * 0.47;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy), width: armLength, height: armThickness),
        Radius.circular(armThickness * 0.35),
      ),
      crossPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy), width: armThickness, height: armLength),
        Radius.circular(armThickness * 0.35),
      ),
      crossPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Subtle ice-blue background with soft circular accents matching the reference.
class KlenzBackground extends StatelessWidget {
  final Widget child;
  final bool showTopRightBlob;

  const KlenzBackground({
    super.key,
    required this.child,
    this.showTopRightBlob = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: KlenzColors.background,
      child: Stack(
        children: [
          if (showTopRightBlob)
            Positioned(
              top: -60,
              right: -50,
              child: Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      KlenzColors.primarySoft.withValues(alpha: 0.65),
                      KlenzColors.primarySoft.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          Positioned(
            top: 120,
            right: -90,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: KlenzColors.primarySoft.withValues(alpha: 0.45),
                  width: 28,
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// Rounded white card with soft healthcare UI shadow.
class KlenzCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;
  final VoidCallback? onTap;
  final Border? border;

  const KlenzCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 20,
    this.color,
    this.onTap,
    this.border,
  });

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? KlenzColors.surface,
        borderRadius: BorderRadius.circular(radius),
        border: border,
        boxShadow: KlenzTheme.cardShadow,
      ),
      child: child,
    );

    if (onTap == null) return content;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: content,
      ),
    );
  }
}

/// Bright blue pill-shaped primary button.
class KlenzPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? leadingIcon;
  final IconData? trailingIcon;
  final bool isOutlined;
  final bool isLoading;
  final double height;

  const KlenzPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.leadingIcon,
    this.trailingIcon,
    this.isOutlined = false,
    this.isLoading = false,
    this.height = 54,
  });

  @override
  Widget build(BuildContext context) {
    if (isOutlined) {
      return SizedBox(
        width: double.infinity,
        height: height,
        child: OutlinedButton(
          onPressed: isLoading ? null : onPressed,
          style: OutlinedButton.styleFrom(
            foregroundColor: KlenzColors.primary,
            backgroundColor: KlenzColors.surface,
            side: const BorderSide(color: KlenzColors.primary, width: 1.5),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(height / 2),
            ),
          ),
          child: _buildChild(KlenzColors.primary),
        ),
      );
    }

    return Container(
      width: double.infinity,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(height / 2),
        boxShadow: (onPressed != null && !isLoading) ? KlenzTheme.buttonShadow : null,
      ),
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: KlenzColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: KlenzColors.primary.withValues(alpha: 0.5),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(height / 2),
          ),
        ),
        child: _buildChild(Colors.white),
      ),
    );
  }

  Widget _buildChild(Color color) {
    if (isLoading) {
      return SizedBox(
        width: 22,
        height: 22,
        child: CircularProgressIndicator(
          strokeWidth: 2.5,
          valueColor: AlwaysStoppedAnimation<Color>(color),
        ),
      );
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (leadingIcon != null) ...[
          Icon(leadingIcon, size: 20, color: color),
          const SizedBox(width: 8),
        ],
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.1,
          ),
        ),
        if (trailingIcon != null) ...[
          const SizedBox(width: 8),
          Icon(trailingIcon, size: 20, color: color),
        ],
      ],
    );
  }
}

/// Pill status badge.
class KlenzStatusBadge extends StatelessWidget {
  final String label;
  final Color backgroundColor;
  final Color textColor;

  const KlenzStatusBadge({
    super.key,
    required this.label,
    required this.backgroundColor,
    required this.textColor,
  });

  factory KlenzStatusBadge.fromStatus(String status) {
    switch (status.toLowerCase()) {
      case 'ready':
        return const KlenzStatusBadge(
          label: 'Ready',
          backgroundColor: KlenzColors.readyBg,
          textColor: KlenzColors.readyText,
        );
      case 'review':
      case 'review needed':
        return const KlenzStatusBadge(
          label: 'Review',
          backgroundColor: KlenzColors.reviewBg,
          textColor: KlenzColors.reviewText,
        );
      case 'flagged':
      case 'action required':
        return const KlenzStatusBadge(
          label: 'Flagged',
          backgroundColor: KlenzColors.flaggedBg,
          textColor: KlenzColors.flaggedText,
        );
      case 'processing':
      case 'active':
        return const KlenzStatusBadge(
          label: 'Active',
          backgroundColor: KlenzColors.activeBg,
          textColor: KlenzColors.activeText,
        );
      default:
        return const KlenzStatusBadge(
          label: 'Draft',
          backgroundColor: KlenzColors.primaryLight,
          textColor: KlenzColors.slate,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: textColor,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Dashed border dropzone for document uploads.
class KlenzDashedContainer extends StatelessWidget {
  final Widget child;
  final double radius;
  final Color borderColor;
  final Color fillColor;
  final VoidCallback? onTap;

  const KlenzDashedContainer({
    super.key,
    required this.child,
    this.radius = 22,
    this.borderColor = KlenzColors.dashedBorder,
    this.fillColor = const Color(0xFFF0F5FF),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: CustomPaint(
          painter: _DashedRRectPainter(radius: radius, color: borderColor),
          child: Container(
            decoration: BoxDecoration(
              color: fillColor,
              borderRadius: BorderRadius.circular(radius),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  final double radius;
  final Color color;

  _DashedRRectPainter({required this.radius, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;

    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);

    const dashWidth = 7.0;
    const dashSpace = 5.0;

    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final next = math.min(distance + dashWidth, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashWidth + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}

/// Floating white pill bottom navigation bar matching the reference.
class KlenzBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const KlenzBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final items = [
      (Icons.home_rounded, Icons.home_outlined, 'Home'),
      (Icons.description_rounded, Icons.description_outlined, 'Claims'),
      (Icons.bar_chart_rounded, Icons.bar_chart_outlined, 'Reports'),
      (Icons.person_rounded, Icons.person_outline_rounded, 'Profile'),
    ];

    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 18),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: KlenzColors.surface,
        borderRadius: BorderRadius.circular(30),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1810285A),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: List.generate(items.length, (index) {
          final isSelected = currentIndex == index;
          final item = items[index];
          return GestureDetector(
            onTap: () => onTap(index),
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.symmetric(
                horizontal: isSelected ? 16 : 12,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: isSelected ? KlenzColors.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isSelected ? item.$1 : item.$2,
                    color: isSelected ? Colors.white : KlenzColors.slate,
                    size: 22,
                  ),
                  if (isSelected) ...[
                    const SizedBox(width: 6),
                    Text(
                      item.$3,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}
