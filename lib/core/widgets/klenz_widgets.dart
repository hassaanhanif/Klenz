import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/klenz_theme.dart';

enum KlenzButtonVariant { blue, lime, ink, white }

/// Pill-shaped bold Gen Z button (48-56px tall).
class KlenzButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final KlenzButtonVariant variant;
  final IconData? leadingIcon;
  final IconData? trailingIcon;
  final bool isLoading;
  final bool fullWidth;
  final double height;

  const KlenzButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = KlenzButtonVariant.blue,
    this.leadingIcon,
    this.trailingIcon,
    this.isLoading = false,
    this.fullWidth = true,
    this.height = 54,
  });

  @override
  Widget build(BuildContext context) {
    final (bg, fg, iconColor) = switch (variant) {
      KlenzButtonVariant.blue => (KlenzColors.blue, KlenzColors.white, KlenzColors.white),
      KlenzButtonVariant.lime => (KlenzColors.lime, KlenzColors.ink, KlenzColors.ink),
      KlenzButtonVariant.ink => (KlenzColors.ink, KlenzColors.white, KlenzColors.lime),
      KlenzButtonVariant.white => (KlenzColors.white, KlenzColors.ink, KlenzColors.blue),
    };

    final child = isLoading
        ? SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.6,
              valueColor: AlwaysStoppedAnimation<Color>(fg),
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (leadingIcon != null) ...[
                Icon(leadingIcon, size: 20, color: iconColor),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KlenzTheme.button(15, color: fg),
                ),
              ),
              if (trailingIcon != null) ...[
                const SizedBox(width: 8),
                Icon(trailingIcon, size: 20, color: iconColor),
              ],
            ],
          );

    return SizedBox(
      width: fullWidth ? double.infinity : null,
      height: height,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          disabledBackgroundColor: bg.withValues(alpha: 0.45),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 22),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(KlenzRadii.pill),
          ),
        ),
        child: child,
      ),
    );
  }
}

/// Crisp white (or colored) rounded card with KLENZ shadow.
class KlenzCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;
  final VoidCallback? onTap;
  final Border? border;
  final bool showShadow;

  const KlenzCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = KlenzRadii.card,
    this.color,
    this.onTap,
    this.border,
    this.showShadow = true,
  });

  @override
  Widget build(BuildContext context) {
    final bg = color ?? KlenzColors.white;
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(radius),
        border: border,
        boxShadow: (showShadow && bg == KlenzColors.white) ? KlenzTheme.cardShadow : null,
      ),
      child: child,
    );

    if (onTap == null) return box;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: box,
      ),
    );
  }
}

/// Pill severity / status chip matching the Gen Z palette.
class StatusChip extends StatelessWidget {
  final String label;
  final Color bgColor;
  final Color textColor;

  const StatusChip({
    super.key,
    required this.label,
    required this.bgColor,
    required this.textColor,
  });

  factory StatusChip.high([String label = 'High']) => StatusChip(
        label: label,
        bgColor: KlenzColors.highBg,
        textColor: KlenzColors.highText,
      );

  factory StatusChip.missing([String label = 'Missing']) => StatusChip(
        label: label,
        bgColor: KlenzColors.missingBg,
        textColor: KlenzColors.missingText,
      );

  factory StatusChip.check([String label = 'Check']) => StatusChip(
        label: label,
        bgColor: KlenzColors.checkBg,
        textColor: KlenzColors.checkText,
      );

  factory StatusChip.ready([String label = 'Ready']) => StatusChip(
        label: label,
        bgColor: KlenzColors.readyBg,
        textColor: KlenzColors.readyText,
      );

  factory StatusChip.fromClaimStatus(String status, {int issuesCount = 0}) {
    switch (status.toLowerCase()) {
      case 'ready':
      case 'completed':
        return StatusChip.ready('Ready');
      case 'flagged':
      case 'failed':
        return StatusChip.high(issuesCount > 0 ? '$issuesCount to fix' : 'High');
      case 'needs_attention':
      case 'review':
        return StatusChip.high(issuesCount > 0 ? '$issuesCount to fix' : 'Review');
      case 'awaiting_documents':
      case 'draft':
        return StatusChip.missing('Docs needed');
      case 'auditing':
      case 'processing':
      case 'ready_for_audit':
        return StatusChip.check('Ready to scan');
      default:
        return StatusChip.check(status);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(KlenzRadii.pill),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: KlenzTheme.body(11.5, color: textColor, weight: FontWeight.w600),
      ),
    );
  }
}

/// CustomPainter progress/score ring (lime arc on translucent track).
class ScoreRing extends StatelessWidget {
  final double progress; // 0.0 to 1.0
  final String centerText;
  final String? subText;
  final double size;
  final double strokeWidth;
  final Color trackColor;
  final Color arcColor;
  final Color textColor;
  final double fontSize;

  const ScoreRing({
    super.key,
    required this.progress,
    required this.centerText,
    this.subText,
    this.size = 86,
    this.strokeWidth = 9,
    this.trackColor = const Color(0x33FFFFFF),
    this.arcColor = KlenzColors.lime,
    this.textColor = KlenzColors.white,
    this.fontSize = 26,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size),
            painter: _ScoreRingPainter(
              progress: progress.clamp(0.0, 1.0),
              strokeWidth: strokeWidth,
              trackColor: trackColor,
              arcColor: arcColor,
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                centerText,
                style: KlenzTheme.heading(fontSize, color: textColor, height: 1.0),
              ),
              if (subText != null) ...[
                const SizedBox(height: 4),
                Text(
                  subText!,
                  style: KlenzTheme.body(
                    size > 140 ? 13 : 10,
                    color: textColor.withValues(alpha: 0.8),
                    weight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _ScoreRingPainter extends CustomPainter {
  final double progress;
  final double strokeWidth;
  final Color trackColor;
  final Color arcColor;

  _ScoreRingPainter({
    required this.progress,
    required this.strokeWidth,
    required this.trackColor,
    required this.arcColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );

    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        math.pi * 2 * progress,
        false,
        Paint()
          ..color = arcColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ScoreRingPainter old) =>
      old.progress != progress || old.arcColor != arcColor;
}

/// Floating Ink Pill Bottom Nav (Home, Claims, center 52px lime "+", Alerts, Profile).
class KlenzBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final VoidCallback onAddTap;
  final VoidCallback onAlertsTap;
  final bool hasUnreadAlerts;

  const KlenzBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.onAddTap,
    required this.onAlertsTap,
    this.hasUnreadAlerts = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 22),
      height: 68,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: KlenzColors.ink,
        borderRadius: BorderRadius.circular(34),
        boxShadow: const [
          BoxShadow(
            color: Color(0x330B1230),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _NavIcon(
            icon: Icons.home_rounded,
            active: currentIndex == 0,
            onTap: () => onTap(0),
            tooltip: 'Home',
          ),
          _NavIcon(
            icon: Icons.description_outlined,
            active: currentIndex == 1,
            onTap: () => onTap(1),
            tooltip: 'Claims',
          ),
          // Center 52px lime circle "+" button
          GestureDetector(
            onTap: onAddTap,
            child: Container(
              width: 52,
              height: 52,
              decoration: const BoxDecoration(
                color: KlenzColors.lime,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.add_rounded, color: KlenzColors.ink, size: 28),
            ),
          ),
          _NavIcon(
            icon: Icons.local_hospital_outlined,
            active: currentIndex == 2,
            onTap: () => onTap(2),
            tooltip: 'Hospital Locator',
          ),
          _NavIcon(
            icon: Icons.person_outline_rounded,
            active: currentIndex == 3,
            onTap: () => onTap(3),
            tooltip: 'Profile',
          ),
        ],
      ),
    );
  }
}

class _NavIcon extends StatelessWidget {
  final IconData icon;
  final bool active;
  final VoidCallback onTap;
  final String tooltip;

  const _NavIcon({
    required this.icon,
    required this.active,
    required this.onTap,
    required this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      icon: Icon(
        icon,
        size: 24,
        color: active ? KlenzColors.lime : KlenzColors.navMuted,
      ),
    );
  }
}

/// Compact circular icon button (white or translucent) used in headers.
class KlenzCircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;
  final Color bgColor;
  final Color iconColor;
  final String? tooltip;

  const KlenzCircleIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.bgColor = KlenzColors.white,
    this.iconColor = KlenzColors.ink,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bgColor,
      shape: const CircleBorder(),
      elevation: bgColor == KlenzColors.white ? 0 : 0,
      child: InkWell(
        onTap: onPressed,
        customBorder: const CircleBorder(),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: bgColor == KlenzColors.white ? KlenzTheme.cardShadow : null,
          ),
          child: Tooltip(
            message: tooltip ?? '',
            child: Icon(icon, color: iconColor, size: 21),
          ),
        ),
      ),
    );
  }
}
