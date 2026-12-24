import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';

/// 全局顶部 toast：悬浮圆角卡片样式，取代 Material SnackBar。
class AppToast {
  AppToast._();

  static OverlayEntry? _entry;

  static void show(
    BuildContext context,
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    dismiss();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _ToastView(
        message: message,
        actionLabel: actionLabel,
        onAction: onAction,
        onDismissed: () {
          if (identical(_entry, entry)) _entry = null;
          if (entry.mounted) entry.remove();
        },
      ),
    );
    _entry = entry;
    overlay.insert(entry);
  }

  static void dismiss() {
    final entry = _entry;
    _entry = null;
    if (entry != null && entry.mounted) entry.remove();
  }
}

class _ToastView extends StatefulWidget {
  const _ToastView({
    required this.message,
    required this.actionLabel,
    required this.onAction,
    required this.onDismissed,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback onDismissed;

  @override
  State<_ToastView> createState() => _ToastViewState();
}

class _ToastViewState extends State<_ToastView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _curve;
  late final Animation<Offset> _slide;
  Timer? _timer;
  bool _hiding = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _curve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, -0.5),
      end: Offset.zero,
    ).animate(_curve);
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.dismissed && _hiding) {
        widget.onDismissed();
      }
    });
    _controller.forward();
    _timer = Timer(
      widget.actionLabel == null
          ? const Duration(milliseconds: 2600)
          : const Duration(milliseconds: 4200),
      _hide,
    );
  }

  void _hide() {
    _timer?.cancel();
    _timer = null;
    if (!mounted || _hiding) return;
    _hiding = true;
    _controller.reverse();
  }

  void _runAction() {
    final action = widget.onAction;
    _hide();
    action?.call();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final isDark = palette.isDark;
    final fill = isDark
        ? Color.lerp(palette.surface, Colors.white, 0.10)!
        : Color.lerp(palette.surface, Colors.white, 0.70)!;
    final textColor = isDark
        ? Color.lerp(palette.text, Colors.white, 0.25)!
        : palette.text;
    final text = Text(
      widget.message,
      style: TextStyle(
        fontSize: 14.5,
        height: 1.35,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.1,
        color: textColor,
      ),
    );
    final actionLabel = widget.actionLabel;
    final card = DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.glassBorder, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.42 : 0.16),
            blurRadius: 20,
            spreadRadius: -2,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: actionLabel == null
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              child: text,
            )
          : Padding(
              padding: const EdgeInsets.fromLTRB(16, 5, 8, 5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: text,
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    key: const ValueKey('app-toast-action'),
                    behavior: HitTestBehavior.opaque,
                    onTap: _runAction,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
                      ),
                      child: Text(
                        actionLabel,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: palette.link,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
    return Align(
      alignment: Alignment.topCenter,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: SlideTransition(
            position: _slide,
            child: FadeTransition(
              opacity: _curve,
              child: Semantics(
                container: true,
                liveRegion: true,
                child: Material(
                  type: MaterialType.transparency,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: IntrinsicWidth(
                      child: GestureDetector(
                        key: const ValueKey('app-toast'),
                        behavior: HitTestBehavior.opaque,
                        onTap: _hide,
                        child: card,
                      ),
                    ),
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
