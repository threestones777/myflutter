import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';

/// 跟随主题色的全屏柔光渐变背景，给毛玻璃表面提供可透出的层次。
class GlassBackdrop extends StatelessWidget {
  const GlassBackdrop({super.key, required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    if (!palette.isDark) {
      final top = Color.lerp(palette.main, palette.bg, 0.78)!;
      final bottom = Color.lerp(palette.bg, palette.main, 0.14)!;
      final transparent = Colors.white.withValues(alpha: 0);
      return IgnorePointer(
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [top, palette.bg, bottom],
                  stops: const [0.0, 0.42, 1.0],
                ),
              ),
            ),
            Positioned(
              top: -140,
              right: -90,
              width: 360,
              height: 360,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [Colors.white.withValues(alpha: 0.72), transparent],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 140,
              right: -130,
              width: 340,
              height: 340,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      palette.main.withValues(alpha: 0.18),
                      palette.main.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -160,
              left: -120,
              width: 380,
              height: 380,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      palette.main.withValues(alpha: 0.16),
                      palette.main.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -120,
              right: -100,
              width: 300,
              height: 300,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      palette.main.withValues(alpha: 0.12),
                      palette.main.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    final glow = Color.lerp(palette.accent, Colors.white, 0.35)!;
    final transparentGlow = glow.withValues(alpha: 0);
    final accent = palette.accent;
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [palette.heroStart, palette.main, palette.heroEnd],
                stops: const [0.0, 0.38, 1.0],
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: -60,
            right: -60,
            height: 460,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -1),
                  radius: 0.78,
                  colors: [
                    Colors.white.withValues(
                      alpha: palette.isDark ? 0.16 : 0.34,
                    ),
                    Colors.white.withValues(alpha: 0.04),
                    Colors.white.withValues(alpha: 0),
                  ],
                  stops: const [0.0, 0.55, 0.82],
                ),
              ),
            ),
          ),
          Positioned(
            top: 180,
            right: -120,
            width: 320,
            height: 320,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    glow.withValues(alpha: palette.isDark ? 0.18 : 0.30),
                    transparentGlow,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -140,
            left: -100,
            width: 340,
            height: 340,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    accent.withValues(alpha: palette.isDark ? 0.16 : 0.22),
                    accent.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 主题适配的毛玻璃面板：模糊背景、半透明主题填充、高光渐变与细边框。
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.borderRadius = 20,
    this.radiusOverride,
    this.blur = 18,
    this.shadow = true,
    this.fillColor,
    this.highlightColor,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final BorderRadiusGeometry? radiusOverride;
  final double blur;
  final bool shadow;
  final Color? fillColor;
  final Color? highlightColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final radius = radiusOverride ?? BorderRadius.circular(borderRadius);
    final surface = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            highlightColor ?? palette.glassHighlight,
            fillColor ?? palette.glassFill,
          ],
          stops: const [0.0, 0.7],
        ),
        border: Border.all(color: borderColor ?? palette.glassBorder),
        borderRadius: radius,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Padding(padding: padding, child: child),
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: shadow
            ? [
                BoxShadow(
                  color: palette.glassShadow,
                  blurRadius: 26,
                  spreadRadius: -14,
                  offset: const Offset(0, 12),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: blur > 0
            ? BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                child: surface,
              )
            : surface,
      ),
    );
  }
}
