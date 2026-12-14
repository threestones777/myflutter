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
}
