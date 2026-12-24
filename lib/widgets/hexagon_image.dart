import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// 上下尖角的正六边形图片，底部带柔和投影。
class HexagonImage extends StatelessWidget {
  const HexagonImage({
    super.key,
    required this.assetPath,
    required this.size,
    required this.shadowColor,
    this.shadowOffset = 10,
    this.shadowBlur = 10,
  });

  final String assetPath;
  final double size;
  final Color shadowColor;
  final double shadowOffset;
  final double shadowBlur;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _HexagonShadowPainter(
          color: shadowColor,
          offset: shadowOffset,
          blur: shadowBlur,
        ),
        child: ClipPath(
          clipper: const _HexagonClipper(),
          child: Image.asset(assetPath, fit: BoxFit.cover),
        ),
      ),
    );
  }
}

class _HexagonClipper extends CustomClipper<Path> {
  const _HexagonClipper();

  @override
  Path getClip(Size size) {
    final double r = math.min(size.width / math.sqrt(3), size.height / 2);
    final double dx = r * math.sqrt(3) / 2;
    final double cx = size.width / 2;
    final double cy = size.height / 2;
    final points = <Offset>[
      Offset(cx, cy - r),
      Offset(cx + dx, cy - r / 2),
      Offset(cx + dx, cy + r / 2),
      Offset(cx, cy + r),
      Offset(cx - dx, cy + r / 2),
      Offset(cx - dx, cy - r / 2),
    ];
    return Path()..addPolygon(points, true);
  }

  @override
  bool shouldReclip(_HexagonClipper oldClipper) => false;
}

class _HexagonShadowPainter extends CustomPainter {
  const _HexagonShadowPainter({
    required this.color,
    required this.offset,
    required this.blur,
  });

  final Color color;
  final double offset;
  final double blur;

  @override
  void paint(Canvas canvas, Size size) {
    const clipper = _HexagonClipper();
    final path = clipper.getClip(size);
    canvas.save();
    canvas.translate(0, offset);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HexagonShadowPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.offset != offset ||
      oldDelegate.blur != blur;
}
