import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';

class SheetFrame extends StatelessWidget {
  const SheetFrame({
    super.key,
    required this.title,
    this.description,
    this.trailing,
    required this.child,
  });

  final String title;
  final String? description;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final topFill = Color.lerp(
      palette.surface,
      Colors.white,
      palette.isDark ? 0.08 : 0.35,
    )!.withValues(alpha: palette.isDark ? 0.82 : 0.88);
    final bodyFill = palette.surface.withValues(
      alpha: palette.isDark ? 0.86 : 0.90,
    );
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [topFill, bodyFill],
            ),
            border: Border(top: BorderSide(color: palette.glassBorder)),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 16),
              child: Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Container(
                              width: 38,
                              height: 5,
                              decoration: BoxDecoration(
                                color: palette.outline,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  title,
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.2,
                                    color: palette.text,
                                  ),
                                ),
                              ),
                              ?trailing,
                            ],
                          ),
                          if (description case final text?)
                            Padding(
                              padding: const EdgeInsets.only(
                                top: 2,
                                bottom: 12,
                              ),
                              child: Text(
                                text,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: palette.mutedText,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    child,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
