import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Deep midnight-navy canvas with layered aqua-cyan and violet aurora glows
/// matching the reference aesthetic, adapting cleanly to Light mode as well.
class AuroraBackground extends StatelessWidget {
  const AuroraBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? const [
                        Color(0xFF0A2438),
                        Color(0xFF0B1328),
                        Color(0xFF14112E),
                        Color(0xFF0A1429),
                      ]
                    : const [
                        Color(0xFFD9F3F7),
                        Color(0xFFEFF7FA),
                        Color(0xFFF2EEFA),
                        Color(0xFFEAF4F8),
                      ],
              ),
            ),
          ),
        ),
        // Top-left cyan aurora glow
        Positioned(
          top: -90,
          left: -70,
          child: _GlowBlob(
            size: 320,
            color: (isDark ? AppTheme.cyanGlow : const Color(0xFF38BDF8))
                .withValues(alpha: isDark ? 0.30 : 0.22),
          ),
        ),
        // Mid-right subtle purple-magenta nebula glow
        Positioned(
          top: 220,
          right: -100,
          child: _GlowBlob(
            size: 300,
            color: (isDark ? const Color(0xFF9333EA) : const Color(0xFFA855F7))
                .withValues(alpha: isDark ? 0.24 : 0.12),
          ),
        ),
        // Bottom-left deep cyan glow
        Positioned(
          bottom: -80,
          left: -60,
          child: _GlowBlob(
            size: 280,
            color: (isDark ? AppTheme.cyanMid : const Color(0xFF06B6D4))
                .withValues(alpha: isDark ? 0.22 : 0.14),
          ),
        ),
        Positioned.fill(child: child),
      ],
    );
  }
}

class _GlowBlob extends StatelessWidget {
  const _GlowBlob({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}

/// Frosted glass container with subtle luminous 1px border and optional cyan highlight.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.highlightCyan = false,
    this.dangerTint = false,
    this.borderRadius = 22,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final bool highlightCyan;
  final bool dangerTint;
  final double borderRadius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Gradient? gradient;
    Color? fillColor;
    Color borderColor;

    if (highlightCyan) {
      gradient = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? [
                const Color(0xFF159BB0).withValues(alpha: 0.58),
                const Color(0xFF0D4E6B).withValues(alpha: 0.62),
              ]
            : [
                const Color(0xFF0E9BB0),
                const Color(0xFF0B6F8A),
              ],
      );
      borderColor = AppTheme.cyanGlow.withValues(alpha: isDark ? 0.55 : 0.70);
    } else if (dangerTint) {
      gradient = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? [
                const Color(0xFF7F1D1D).withValues(alpha: 0.45),
                const Color(0xFF450A0A).withValues(alpha: 0.50),
              ]
            : [
                const Color(0xFFFEE2E2),
                const Color(0xFFFECACA),
              ],
      );
      borderColor = const Color(0xFFEF4444).withValues(alpha: 0.45);
    } else {
      fillColor = isDark
          ? Colors.white.withValues(alpha: 0.065)
          : Colors.white.withValues(alpha: 0.84);
      borderColor = isDark
          ? Colors.white.withValues(alpha: 0.14)
          : const Color(0xFF0C8CA0).withValues(alpha: 0.16);
    }

    final content = Container(
      margin: margin,
      decoration: BoxDecoration(
        color: gradient == null ? fillColor : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(borderRadius),
        clipBehavior: Clip.antiAlias,
        child: onTap != null
            ? InkWell(
                onTap: onTap,
                child: Padding(padding: padding, child: child),
              )
            : Padding(padding: padding, child: child),
      ),
    );
    return content;
  }
}

/// Signature luminous cyan-teal pill CTA button.
class CyanPillButton extends StatelessWidget {
  const CyanPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.compact = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null;
    return Opacity(
      opacity: disabled ? 0.5 : 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF22CBE0), Color(0xFF0E90A8)],
          ),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: AppTheme.cyanGlow.withValues(alpha: 0.55),
          ),
          boxShadow: [
            BoxShadow(
              color: AppTheme.cyanGlow.withValues(alpha: 0.25),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(28),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 14 : 20,
                vertical: compact ? 9 : 13,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: compact ? 16 : 18, color: Colors.white),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: compact ? 12.5 : 14,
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
}

/// Circular outline icon button matching the top bar & card badges in the reference.
class CircleOutlineIcon extends StatelessWidget {
  const CircleOutlineIcon({
    super.key,
    required this.icon,
    this.size = 38,
    this.iconSize = 18,
    this.onTap,
    this.tint,
  });

  final IconData icon;
  final double size;
  final double iconSize;
  final VoidCallback? onTap;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = tint ?? (isDark ? Colors.white : const Color(0xFF0B2538));
    final border = isDark
        ? Colors.white.withValues(alpha: 0.24)
        : const Color(0xFF0C8CA0).withValues(alpha: 0.28);
    final bg = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFF0C8CA0).withValues(alpha: 0.08);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: bg,
        border: Border.all(color: border),
      ),
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Center(child: Icon(icon, size: iconSize, color: fg)),
        ),
      ),
    );
  }
}

/// Glowing CyberShield energy orb inspired by the third reference screen.
class CyberEnergyOrb extends StatelessWidget {
  const CyberEnergyOrb({super.key, this.size = 148, this.icon = Icons.shield});

  final double size;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppTheme.cyanGlow.withValues(alpha: 0.35),
                  blurRadius: size * 0.28,
                  spreadRadius: 2,
                ),
              ],
            ),
          ),
          CustomPaint(
            size: Size.square(size),
            painter: _CyberOrbPainter(),
          ),
          Icon(
            icon,
            size: size * 0.32,
            color: Colors.white.withValues(alpha: 0.95),
          ),
        ],
      ),
    );
  }
}

class _CyberOrbPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Dark cosmic core
    final corePaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.25, -0.25),
        radius: 0.95,
        colors: const [
          Color(0xFF28E7F5),
          Color(0xFF0A4E6E),
          Color(0xFF06162E),
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius * 0.88, corePaint);

    // Glowing orbital energy arcs
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = const Color(0xFF67E8F9).withValues(alpha: 0.78);

    canvas.save();
    canvas.translate(center.dx, center.dy);
    for (final angle in const [-0.45, 0.55, 1.35]) {
      canvas.save();
      canvas.rotate(angle);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: radius * 1.65,
          height: radius * 0.72,
        ),
        ringPaint,
      );
      canvas.restore();
    }

    // Starlight speckles inside orb
    final dotPaint = Paint()..color = Colors.white.withValues(alpha: 0.85);
    final rng = math.Random(42);
    for (var i = 0; i < 18; i++) {
      final a = rng.nextDouble() * math.pi * 2;
      final r = rng.nextDouble() * radius * 0.74;
      canvas.drawCircle(
        Offset(math.cos(a) * r, math.sin(a) * r),
        1.1 + rng.nextDouble() * 1.2,
        dotPaint,
      );
    }
    canvas.restore();

    // Outer luminous rim
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = AppTheme.cyanGlow.withValues(alpha: 0.65);
    canvas.drawCircle(center, radius * 0.88, rimPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
