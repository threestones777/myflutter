import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/services/app_theme.dart';
import 'package:intaroado/widgets/glass_bottom_bar.dart';
import 'package:material_ui/material_ui.dart';

const _items = [
  GlassNavItem(
    key: ValueKey('comms'),
    icon: Icons.phone_rounded,
    label: 'Comms',
  ),
  GlassNavItem(key: ValueKey('me'), icon: Icons.person_rounded, label: 'Me'),
  GlassNavItem(
    key: ValueKey('books'),
    icon: Icons.auto_stories_rounded,
    label: 'Novels',
  ),
];

Future<void> _render(
  WidgetTester tester, {
  AppPalette palette = AppPalettes.sky,
  int selected = 1,
  EdgeInsets insets = EdgeInsets.zero,
  double scale = 1,
  bool reducedMotion = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(palette),
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: insets,
            viewPadding: insets,
            textScaler: TextScaler.linear(scale),
            disableAnimations: reducedMotion,
          ),
          child: Scaffold(
            extendBody: true,
            body: const SizedBox.expand(key: ValueKey('body')),
            bottomNavigationBar: GlassBottomBar(
              currentIndex: selected,
              items: _items,
              onTap: (_) {},
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('八种主题的玻璃底栏同步背景、选中图标、文字和系统导航键明暗', (tester) async {
    final colors = <Color>{};
    final backgrounds = <LinearGradient>{};
    for (final palette in AppPalettes.all) {
      await _render(tester, palette: palette);
      await tester.pumpAndSettle();

      final surface = tester.widget<DecoratedBox>(
        find.byKey(const ValueKey('nav-glass-surface')),
      );
      final decoration = surface.decoration as BoxDecoration;
      final gradient = decoration.gradient! as LinearGradient;
      expect(gradient.colors.first, gradient.colors.last, reason: palette.id);
      backgrounds.add(gradient);
      final label = tester.widget<Text>(find.text('Me')).style!.color!;
      final inactive = tester.widget<Text>(find.text('Comms')).style!.color!;
      final icon = tester.widget<Icon>(find.byIcon(Icons.person_rounded));
      expect(icon.color, label);
      expect(label, isNot(inactive));
      for (final tint in gradient.colors) {
        expect(tint.a, inExclusiveRange(0, 1), reason: palette.id);
        final background = Color.alphaBlend(tint, palette.bg);
        expect(
          ThemeData.estimateBrightnessForColor(background),
          palette.brightness,
          reason: palette.id,
        );
        for (final text in [label, inactive]) {
          expect(
            ThemeData.estimateBrightnessForColor(
              Color.alphaBlend(text, background),
            ),
            palette.backdropIconBrightness,
            reason: palette.id,
          );
        }
      }
      final overlay = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
        find.descendant(
          of: find.byType(GlassBottomBar),
          matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
        ),
      );
      expect(
        overlay.value.systemNavigationBarIconBrightness,
        palette.backdropIconBrightness,
        reason: palette.id,
      );
      expect(find.byType(BackdropFilter), findsWidgets);
      colors.add(label);
    }
    expect(colors, hasLength(AppPalettes.all.length));
    expect(backgrounds, hasLength(AppPalettes.all.length));
  });

  testWidgets('选中项白天仅用半透明纯色，夜晚保留玻璃渐变', (tester) async {
    final lens = find.byKey(const ValueKey('nav-lens'));
    for (final palette in AppPalettes.all) {
      await _render(tester, palette: palette);
      await tester.pumpAndSettle();
      final box = tester.widget<DecoratedBox>(
        find.descendant(of: lens, matching: find.byType(DecoratedBox)),
      );
      final fill = box.decoration as BoxDecoration;
      if (palette.isDark) {
        expect(fill.gradient, isA<LinearGradient>(), reason: palette.id);
        final colors = fill.gradient!.colors;
        expect(colors.first, colors.last, reason: palette.id);
        continue;
      }
      expect(fill.color?.a, inExclusiveRange(0, 1), reason: palette.id);
      expect(fill.gradient, isNull);
      expect(fill.border, isNull);
      expect(fill.boxShadow, isNull);
      expect(
        find.descendant(
          of: lens,
          matching: find.byWidgetPredicate(
            (w) => w is CustomPaint && w.foregroundPainter != null,
          ),
        ),
        findsNothing,
      );
    }
  });

  testWidgets('窄屏放大字号与横屏侧边安全区不遮挡入口，底部留白随手势区变化', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final (size, padding) in [
      (const Size(320, 660), const EdgeInsets.only(bottom: 34)),
      (const Size(740, 360), const EdgeInsets.only(left: 44, right: 28)),
    ]) {
      await tester.binding.setSurfaceSize(size);
      await _render(tester, insets: padding, scale: 2);
      await tester.pumpAndSettle();
      final body = tester.element(find.byKey(const ValueKey('body')));
      final bar = tester.getRect(find.byType(GlassBottomBar));
      final glass = tester.getRect(
        find.byKey(const ValueKey('nav-glass-surface')),
      );
      expect(bar.bottom, size.height);
      expect(MediaQuery.paddingOf(body).bottom, closeTo(bar.height, .01));
      final minBottom = math.max(10.0, padding.bottom);
      final minSide = math.max(padding.left, padding.right);
      expect(size.height - glass.bottom, greaterThanOrEqualTo(minBottom - .01));
      expect(glass.left, greaterThanOrEqualTo(minSide - .01));
      expect(size.width - glass.right, closeTo(glass.left, .01));
      for (final item in _items) {
        final bounds = tester.getRect(find.byKey(item.key));
        expect(bounds.left, greaterThanOrEqualTo(glass.left - .01));
        expect(bounds.right, lessThanOrEqualTo(glass.right + .01));
        expect(bounds.bottom, lessThanOrEqualTo(glass.bottom + .01));
        expect(bounds.height, greaterThanOrEqualTo(48));
        expect(find.text(item.label), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('悬浮胶囊左右对称，等宽入口与选中高光居中且两端留白一致', (tester) async {
    const size = Size(390, 844);
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final surface = find.byKey(const ValueKey('nav-glass-surface'));
    for (var i = 0; i < _items.length; i++) {
      await _render(tester, selected: i);
      await tester.pumpAndSettle();
      final glass = tester.getRect(surface);
      expect(glass.left, greaterThan(0));
      expect(size.width - glass.right, closeTo(glass.left, .01));
      final style =
          tester.widget<DecoratedBox>(surface).decoration as BoxDecoration;
      final radius = style.borderRadius!.resolve(
        Directionality.of(tester.element(surface)),
      );
      expect(radius, BorderRadius.circular(radius.topLeft.x));
      expect(radius.topLeft.x, greaterThanOrEqualTo(glass.height / 2 - .01));

      final tabs = [
        for (final item in _items) tester.getRect(find.byKey(item.key)),
      ];
      for (final tab in tabs) {
        expect(tab.width, closeTo(tabs.first.width, .01));
      }
      final lens = tester.getRect(find.byKey(const ValueKey('nav-lens')));
      expect(lens.center, offsetMoreOrLessEquals(tabs[i].center));
      final inset = lens.top - glass.top;
      expect(inset, greaterThan(0));
      expect(glass.bottom - lens.bottom, closeTo(inset, .01));
      if (i == 0) expect(lens.left - glass.left, closeTo(inset, .01));
      if (i == _items.length - 1) {
        expect(glass.right - lens.right, closeTo(inset, .01));
      }
    }
  });

  testWidgets('连续切换从高光当前位置续接，减少动画时直接对齐目标', (tester) async {
    final lens = find.byKey(const ValueKey('nav-lens'));
    await _render(tester, selected: 0);
    final width = tester.getSize(lens).width;
    await _render(tester, selected: 2);
    await tester.pump(const Duration(milliseconds: 160));
    final middle = tester.getCenter(lens);
    expect(tester.getSize(lens).width, greaterThan(width));
    await _render(tester, selected: 0);
    expect(tester.getCenter(lens), middle);
    await tester.pumpAndSettle();
    expect(
      tester.getCenter(lens),
      offsetMoreOrLessEquals(tester.getCenter(find.byKey(_items[0].key))),
    );
    await _render(tester, selected: 1, reducedMotion: true);
    await tester.pump();
    expect(
      tester.getCenter(lens),
      offsetMoreOrLessEquals(tester.getCenter(find.byKey(_items[1].key))),
    );
  });
}
