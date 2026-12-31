import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:intaroado/pages/novel_shelf.dart';
import 'package:material_ui/material_ui.dart';

import 'localized_app.dart';

class _DeleteCardHarness extends StatelessWidget {
  const _DeleteCardHarness();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DismissibleNovelCard(
      deleteLabel: l10n.novelDelete,
      enabled: true,
      onDelete: () {},
      child: const KeyedSubtree(
        key: Key('swipe-card-root'),
        child: SizedBox(height: 100, width: 320),
      ),
    );
  }
}

void main() {
  testWidgets('Novel shelf card reveals delete action after swiping left', (
    tester,
  ) async {
    await tester.pumpWidget(localizedApp(const _DeleteCardHarness()));
    await tester.pumpAndSettle();

    final center = tester.getCenter(find.byKey(const Key('swipe-card-root')));
    final gesture = await tester.startGesture(center);
    await gesture.moveBy(const Offset(-90, 0));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.delete_outline), findsOneWidget);
  });

  testWidgets('Novel shelf card height follows its content', (tester) async {
    await tester.pumpWidget(
      localizedApp(
        KeyedSubtree(
          key: const Key('tall-card'),
          child: DismissibleNovelCard(
            deleteLabel: '删除',
            enabled: true,
            onDelete: () {},
            child: const SizedBox(height: 220, width: 320),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.getSize(find.byKey(const Key('tall-card'))).height, 220);
  });

  testWidgets('书架书封用书名和作者替换单字封面', (tester) async {
    await tester.pumpWidget(
      localizedApp(
        Center(
          child: SizedBox(
            width: 112,
            height: 140,
            child: BookCover(
              title: '移动城市种田指南',
              author: '人青草西',
              progress: 94,
              showDetails: true,
              theme: const CoverTheme(Color(0xFF6B7D9E), Color(0xFF2C3B58)),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('移动城市种田指南'), findsOneWidget);
    expect(find.text('人青草西'), findsOneWidget);
    expect(find.text('读过 94%'), findsNothing);
    expect(find.text('94%'), findsOneWidget);
    expect(find.text('移'), findsNothing);

    final coverRect = tester.getRect(find.byType(BookCover));
    final titleRect = tester.getRect(find.text('移动城市种田指南'));
    final authorRect = tester.getRect(find.text('人青草西'));
    final ringRect = tester.getRect(find.text('94%'));
    expect(titleRect.bottom, lessThanOrEqualTo(authorRect.top));
    // 圆环进度位于书封右下角。
    expect(ringRect.center.dx, greaterThan(coverRect.center.dx));
    expect(ringRect.center.dy, greaterThan(coverRect.center.dy));
    expect(coverRect.contains(ringRect.center), isTrue);
  });

  testWidgets('书封以背景图渲染并保留书名等信息', (tester) async {
    await tester.pumpWidget(
      localizedApp(
        Center(
          child: SizedBox(
            width: 112,
            height: 140,
            child: BookCover(
              title: '海虫来了',
              author: '人青草西',
              progress: 68,
              showDetails: true,
              theme: CoverTheme.images.first,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(Image), findsOneWidget);
    expect(find.text('海虫来了'), findsOneWidget);
    expect(find.text('人青草西'), findsOneWidget);
    expect(find.text('读过 68%'), findsNothing);
    expect(find.text('68%'), findsOneWidget);
  });

  test('书封背景图按书籍顺序循环分配', () {
    expect(CoverTheme.forIndex(0).image, 'assets/covers/cover_orange.jpg');
    expect(CoverTheme.forIndex(1).image, 'assets/covers/cover_red.jpg');
    expect(CoverTheme.forIndex(2).image, 'assets/covers/cover_blue.jpg');
    expect(CoverTheme.forIndex(3).image, 'assets/covers/cover_green.jpg');
    expect(CoverTheme.forIndex(4).image, 'assets/covers/cover_orange.jpg');
    expect(CoverTheme.forIndex(5).image, 'assets/covers/cover_red.jpg');
  });

  test('书封四张背景图资源存在且文字对比度足够', () async {
    expect(CoverTheme.images, hasLength(4));
    final paths = CoverTheme.images.map((theme) => theme.image).toSet();
    expect(paths, hasLength(4));
    const background = Color(0xFFFBF6EE);
    for (final theme in CoverTheme.images) {
      final file = File(theme.image!);
      expect(await file.exists(), isTrue, reason: theme.image);
      expect(await file.length(), greaterThan(1024), reason: theme.image);
      final ink = theme.foreground;
      final inkLuminance = ink.computeLuminance();
      final bgLuminance = background.computeLuminance();
      final ratio =
          (math.max(inkLuminance, bgLuminance) + 0.05) /
          (math.min(inkLuminance, bgLuminance) + 0.05);
      expect(ratio, greaterThanOrEqualTo(4.5), reason: theme.image);
    }
  });
}
