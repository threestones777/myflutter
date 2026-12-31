import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';

@immutable
class GlassNavItem {
  const GlassNavItem({
    required this.key,
    required this.icon,
    required this.label,
    IconData? selectedIcon,
  }) : selectedIcon = selectedIcon ?? icon;

  final Key key;
  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

class GlassBottomBar extends StatefulWidget {
  const GlassBottomBar({
    super.key,
    required this.currentIndex,
    required this.items,
    required this.onTap,
    this.boundedBackdrop = false,
  }) : assert(currentIndex >= 0 && currentIndex < items.length);

  final int currentIndex;
  final List<GlassNavItem> items;
  final ValueChanged<int> onTap;
  final bool boundedBackdrop;

  @override
  State<GlassBottomBar> createState() => _GlassBottomBarState();
}

class _GlassBottomBarState extends State<GlassBottomBar> {
  static const _lensInset = 4.0;
  ui.FragmentShader? _shader;
  ui.ImageFilter? _refraction;

  @override
  void initState() {
    super.initState();
    if (ui.ImageFilter.isShaderFilterSupported) _loadRefraction();
  }

  Future<void> _loadRefraction() async {
    try {
      final program = await ui.FragmentProgram.fromAsset(
        'shaders/nav_glass.frag',
      );
      if (!mounted) return;
      final shader = _shader = program.fragmentShader();
      final filter = ui.ImageFilter.shader(
        shader,
        filterQuality: FilterQuality.low,
      );
      setState(() => _refraction = filter);
    } on Exception catch (error) {
      debugPrint('Using blurred navigation backdrop: $error');
    }
  }

  @override
  void dispose() {
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final insets = MediaQuery.paddingOf(context);
    // 横屏时按两侧较大的安全区居中，底部手势区留在胶囊之外。
    final side = math.max(insets.left, insets.right) + 16;
    final scale = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 2);
    final height = 50 + scale.scale(12) * 1.2;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness: palette.backdropIconBrightness,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          side,
          0,
          side,
          math.max(12, insets.bottom),
        ),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: _buildGlass(
              palette,
              height,
              _buildTabs(context, palette, height, scale),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGlass(AppPalette palette, double height, Widget child) {
    final radius = BorderRadius.circular(height / 2);
    final tint = Color.lerp(palette.bg, palette.main, .10)!;
    final edge = Color.lerp(
      tint,
      palette.glassHighlight,
      .56,
    )!.withValues(alpha: .79);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: palette.glassShadow.withValues(
              alpha: palette.isDark ? .22 : .10,
            ),
            blurRadius: 16,
            spreadRadius: -2,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            // GLES 合成自定义滤镜时可能丢失模糊，分层确保文字先折射再模糊。
            if (_refraction case final filter?)
              Positioned.fill(
                child: BackdropFilter(
                  // 限定采样区域时跳过自定义折射，保留同一棵组件树和选中动画。
                  enabled: !widget.boundedBackdrop,
                  filter: filter,
                  child: const SizedBox.expand(),
                ),
              ),
            BackdropFilter(
              filterConfig: ImageFilterConfig.blur(
                sigmaX: 11,
                sigmaY: 11,
                bounded: widget.boundedBackdrop,
              ),
              child: DecoratedBox(
                key: const ValueKey('nav-glass-surface'),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      edge,
                      tint.withValues(alpha: palette.isDark ? .75 : .61),
                      edge,
                    ],
                  ),
                  borderRadius: radius,
                  border: Border.all(
                    color: palette.isDark
                        ? palette.glassBorder
                        : Colors.white60,
                    width: 1.2,
                  ),
                ),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabs(
    BuildContext context,
    AppPalette palette,
    double height,
    TextScaler scale,
  ) {
    // 浅色主色（如元气早餐的金黄）需要更深的前景，保证小字号可读。
    final active = palette.isDark
        ? HSLColor.fromColor(palette.accent)
              .withSaturation(.96)
              .withLightness(.78)
              .toColor()
        : Color.lerp(
            palette.main,
            Colors.black,
            .1 + .86 * palette.main.computeLuminance(),
          )!;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth / widget.items.length;
          final index = Directionality.of(context) == TextDirection.rtl
              ? widget.items.length - 1 - widget.currentIndex
              : widget.currentIndex;
          final target = Rect.fromLTWH(
            index * width,
            0,
            width,
            height,
          ).deflate(_lensInset);
          return Stack(
            fit: StackFit.expand,
            children: [
              IgnorePointer(
                child: TweenAnimationBuilder<Rect>(
                  tween: _LensTween(end: target),
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 350),
                  curve: Curves.easeInOutCubic,
                  builder: (context, rect, child) => Stack(
                    children: [Positioned.fromRect(rect: rect, child: child!)],
                  ),
                  child: _GlassLens(
                    key: const ValueKey('nav-lens'),
                    color: active,
                  ),
                ),
              ),
              Material(
                type: MaterialType.transparency,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, item) in widget.items.indexed)
                      Expanded(
                        child: _Tab(
                          key: item.key,
                          item: item,
                          active: active,
                          selected: i == widget.currentIndex,
                          scale: scale,
                          onTap: () => widget.onTap(i),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 高光移动时沿行进方向拉长，到达目标时恢复，快速连点从当前位置续接。
class _LensTween extends Tween<Rect> {
  _LensTween({required super.end});

  @override
  Rect lerp(double t) {
    final rect = Rect.lerp(begin, end, t)!;
    final stretch =
        math.min(36.0, (begin!.center.dx - end!.center.dx).abs() * .22) *
        4 *
        t *
        (1 - t);
    return Rect.fromCenter(
      center: rect.center,
      width: rect.width + stretch,
      height: rect.height - stretch * .1,
    );
  }
}

class _GlassLens extends StatelessWidget {
  const _GlassLens({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final edge = color.withValues(alpha: .17);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(40),
        color: palette.isDark ? null : palette.main.withValues(alpha: .12),
        gradient: palette.isDark
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [edge, color.withValues(alpha: .10), edge],
              )
            : null,
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    super.key,
    required this.item,
    required this.active,
    required this.selected,
    required this.scale,
    required this.onTap,
  });

  final GlassNavItem item;
  final Color active;
  final bool selected;
  final TextScaler scale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final inactive = palette.isDark
        ? Color.lerp(palette.onMain, palette.surface, .12)!
        : Color.lerp(palette.text, const Color(0xff344155), .5)!;
    final icon = Icon(
      selected ? item.selectedIcon : item.icon,
      size: 26,
      color: selected ? active : Color.lerp(inactive, palette.surface, .16),
    );
    return Semantics(
      selected: selected,
      button: true,
      child: Tooltip(
        message: item.label,
        child: InkWell(
          customBorder: const StadiumBorder(),
          splashColor: active.withValues(alpha: .13),
          highlightColor: active.withValues(alpha: .06),
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              icon,
              const SizedBox(height: 3),
              Text(
                item.label,
                maxLines: 1,
                textScaler: scale,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.2,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? active : inactive,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
