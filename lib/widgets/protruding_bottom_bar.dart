import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';

/// Bottom bar shape with a rounded bump around the floating button instead of
/// a notch. Ported from
/// https://www.cnblogs.com/asterlee/p/19123183 「Flutter实现闲鱼底部导航栏中间突出效果」.
class CircularCustomRectangle extends NotchedShape {
  const CircularCustomRectangle({this.inverted = false, this.protruded = true});

  /// Whether the bump is cut from the bottom edge instead of the top edge.
  final bool inverted;

  /// Whether the bar bulges out around the button ([true]) or is notched in.
  final bool protruded;

  @override
  Path getOuterPath(Rect host, Rect? guest) {
    if (guest == null || !host.overlaps(guest)) {
      return Path()..addRect(host);
    }
    if (protruded && guest.center.dy < 0) {
      return Path()..addRect(host);
    } else if (!protruded && guest.center.dy > 0) {
      return Path()..addRect(host);
    }

    final double r = guest.width / 2.0;
    if (guest.center.dy.abs() >= r) {
      return Path()..addRect(host);
    }
    final Radius radius = Radius.circular(r);
    final double invertMultiplier = inverted ? -1.0 : 1.0;
    final double protrudedMultiplier = protruded ? 1.0 : -1.0;

    // The points below are computed with the guest center as origin and the
    // y axis pointing up, then mapped back to host coordinates.
    final double d = math.sqrt(r * r - guest.center.dy * guest.center.dy);
    const double s1 = 15; // Transition length on the bar edge.
    const double s2 = 2; // Height of the transition start above the edge.
    final double a = -d - s2;
    final double b = guest.center.dy;

    // Tangent point P2 of the circle as seen from P1 (a, b).
    final double sqrtDeltax = b.abs() * r * math.sqrt(a * a + b * b - r * r);
    final double sqrtDeltay = a.abs() * r * math.sqrt(b * b + a * a - r * r);
    final double p2xA = ((a * r * r) - sqrtDeltax) / (a * a + b * b);
    final double p2xB = ((a * r * r) + sqrtDeltax) / (a * a + b * b);
    double p2yAtemp = ((b * r * r) - sqrtDeltay) / (a * a + b * b);
    double p2yBtemp = ((b * r * r) + sqrtDeltay) / (a * a + b * b);
    if (!(((p2xA * p2xA + p2yAtemp * p2yAtemp) - r * r).abs() < 5.0)) {
      final double temp = p2yAtemp;
      p2yAtemp = p2yBtemp;
      p2yBtemp = temp;
    }
    final double p2yA = p2yAtemp * invertMultiplier;
    final double p2yB = p2yBtemp * invertMultiplier;

    final List<Offset> p = List<Offset>.filled(6, Offset.zero);
    // P0/P1 mark the smooth shoulder on the bar edge; P3..P5 mirror P2..P0.
    p[0] = Offset(-d - s1, b);
    p[1] = Offset(a, b);
    p[2] = protrudedMultiplier * p2yA > protrudedMultiplier * p2yB
        ? Offset(p2xA, p2yA)
        : Offset(p2xB, p2yB);
    p[3] = Offset(-p[2].dx, p[2].dy);
    p[4] = Offset(-p[1].dx, p[1].dy);
    p[5] = Offset(-p[0].dx, p[0].dy);

    for (int i = 0; i < p.length; i += 1) {
      p[i] = Offset(p[i].dx + guest.center.dx, -p[i].dy + guest.center.dy);
    }

    final Path path = Path()..moveTo(host.left, host.top);
    if (!inverted) {
      path
        ..lineTo(p[0].dx, p[0].dy)
        ..quadraticBezierTo(p[1].dx, p[1].dy, p[2].dx, p[2].dy)
        ..arcToPoint(p[3], radius: radius, clockwise: protruded)
        ..quadraticBezierTo(p[4].dx, p[4].dy, p[5].dx, p[5].dy)
        ..lineTo(host.right, host.top)
        ..lineTo(host.right, host.bottom)
        ..lineTo(host.left, host.bottom);
    } else {
      path
        ..lineTo(host.right, host.top)
        ..lineTo(host.right, host.bottom)
        ..lineTo(p[5].dx, p[5].dy)
        ..quadraticBezierTo(p[4].dx, p[4].dy, p[3].dx, p[3].dy)
        ..arcToPoint(p[2], radius: radius, clockwise: protruded)
        ..quadraticBezierTo(p[1].dx, p[1].dy, p[0].dx, p[0].dy)
        ..lineTo(host.left, host.bottom);
    }
    return path..close();
  }
}

@immutable
class ProtrudingNavItem {
  const ProtrudingNavItem({
    required this.key,
    required this.icon,
    required this.label,
    this.activeIcon,
  });

  final Key key;
  final IconData icon;
  final IconData? activeIcon;
  final String label;
}

/// Bottom navigation bar whose selected tab is shown as a raised circular
/// button with a bump around it. [position] is the animated tab position, so
/// the bump and button slide between tabs when [currentIndex] changes.
class ProtrudingBottomNav extends StatelessWidget {
  const ProtrudingBottomNav({
    super.key,
    required this.position,
    required this.currentIndex,
    required this.items,
    required this.palette,
    required this.onTap,
  });

  final double position;
  final int currentIndex;
  final List<ProtrudingNavItem> items;
  final AppPalette palette;
  final ValueChanged<int> onTap;

  static const double barHeight = 56;
  static const double buttonSize = 52;
  static const double centerOffsetY = 10;
  static const double notchMargin = 6;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return SizedBox(
      height: barHeight + bottomInset,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final centerX = width * (position + 0.5) / items.length;
          final guestRect = Rect.fromCenter(
            center: Offset(centerX, centerOffsetY),
            width: buttonSize + notchMargin * 2,
            height: buttonSize + notchMargin * 2,
          );
          final activeItem = items[currentIndex];
          final barTop = Color.lerp(
            palette.main,
            Colors.white,
            0.18,
          )!.withValues(alpha: 0.80);
          final barBottom = Color.lerp(
            palette.main,
            Colors.black,
            0.10,
          )!.withValues(alpha: 0.88);
          final edgeColor = Colors.white.withValues(
            alpha: palette.isDark ? 0.18 : 0.42,
          );
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _BarShadowPainter(
                    guestRect: guestRect,
                    color: palette.glassShadow,
                  ),
                ),
              ),
              Positioned.fill(
                child: ClipPath(
                  clipper: _ProtrudingBarClipper(guestRect),
                  child: BackdropFilter(
                    filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [barTop, barBottom],
                        ),
                      ),
                      child: CustomPaint(
                        painter: _BarEdgePainter(
                          guestRect: guestRect,
                          color: edgeColor,
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: barHeight,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < items.length; i += 1)
                      Expanded(
                        child: _NavBarItem(
                          key: items[i].key,
                          item: items[i],
                          opacity: ((position - i).abs() / 0.5).clamp(0.0, 1.0),
                          selected: i == currentIndex,
                          palette: palette,
                          onTap: () => onTap(i),
                        ),
                      ),
                  ],
                ),
              ),
              Positioned(
                left: centerX - buttonSize / 2,
                top: centerOffsetY - buttonSize / 2,
                width: buttonSize,
                height: buttonSize,
                child: _RaisedNavButton(
                  key: const ValueKey('nav-active-button'),
                  item: activeItem,
                  index: currentIndex,
                  palette: palette,
                  onTap: () => onTap(currentIndex),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ProtrudingBarClipper extends CustomClipper<Path> {
  const _ProtrudingBarClipper(this.guestRect);

  final Rect guestRect;

  @override
  Path getClip(Size size) {
    return const CircularCustomRectangle().getOuterPath(
      Offset.zero & size,
      guestRect,
    );
  }

  @override
  bool shouldReclip(_ProtrudingBarClipper oldClipper) =>
      oldClipper.guestRect != guestRect;
}

class _BarShadowPainter extends CustomPainter {
  const _BarShadowPainter({required this.guestRect, required this.color});

  final Rect guestRect;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = const CircularCustomRectangle().getOuterPath(
      Offset.zero & size,
      guestRect,
    );
    canvas.save();
    canvas.translate(0, 4);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BarShadowPainter oldDelegate) =>
      oldDelegate.guestRect != guestRect || oldDelegate.color != color;
}

class _BarEdgePainter extends CustomPainter {
  const _BarEdgePainter({required this.guestRect, required this.color});

  final Rect guestRect;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = const CircularCustomRectangle().getOuterPath(
      Offset.zero & size,
      guestRect,
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_BarEdgePainter oldDelegate) =>
      oldDelegate.guestRect != guestRect || oldDelegate.color != color;
}

class _NavBarItem extends StatelessWidget {
  const _NavBarItem({
    super.key,
    required this.item,
    required this.opacity,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final ProtrudingNavItem item;
  final double opacity;
  final bool selected;
  final AppPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = palette.onMain.withValues(alpha: 0.62);
    return Semantics(
      button: true,
      selected: selected,
      child: InkResponse(
        onTap: onTap,
        containedInkWell: true,
        highlightShape: BoxShape.rectangle,
        splashColor: palette.onMain.withValues(alpha: 0.16),
        highlightColor: palette.onMain.withValues(alpha: 0.08),
        child: ExcludeSemantics(
          excluding: opacity <= 0.01,
          child: Opacity(
            opacity: opacity,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(item.icon, size: 24, color: color),
                const SizedBox(height: 3),
                Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.1,
                    fontWeight: FontWeight.w500,
                    color: color,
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

class _RaisedNavButton extends StatelessWidget {
  const _RaisedNavButton({
    super.key,
    required this.item,
    required this.index,
    required this.palette,
    required this.onTap,
  });

  final ProtrudingNavItem item;
  final int index;
  final AppPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: item.label,
      child: Semantics(
        button: true,
        selected: true,
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.lerp(palette.main, Colors.white, 0.18)!,
                Color.lerp(palette.main, Colors.black, 0.10)!,
              ],
            ),
            border: Border.all(
              color: Colors.white.withValues(
                alpha: palette.isDark ? 0.30 : 0.55,
              ),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: palette.glassShadow,
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox(
                width: ProtrudingBottomNav.buttonSize,
                height: ProtrudingBottomNav.buttonSize,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  transitionBuilder: (child, animation) {
                    return FadeTransition(
                      opacity: animation,
                      child: ScaleTransition(
                        scale: Tween<double>(
                          begin: 0.8,
                          end: 1.0,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: Icon(
                    item.activeIcon ?? item.icon,
                    key: ValueKey(index),
                    size: 27,
                    color: palette.onMain,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
