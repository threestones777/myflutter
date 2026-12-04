import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/pages/home_page.dart';
import 'package:intaroado/pages/language_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'localized_app.dart';

void main() {
  const channel = MethodChannel('intaroado/network_control');
  const jd = 'com.jingdong.app.mall';
  const meituan = 'com.sankuai.meituan';
  const taobao = 'com.taobao.taobao';
  const flash = 'me.ele';
  const taobaoDeals = 'com.taobao.litetao';
  const baiduDrive = 'com.baidu.netdisk';
  const quark = 'com.quark.browser';
  const standaloneDrive = 'com.quark.clouddrive';
  const neteaseMusic = 'com.netease.cloudmusic';
  const xunlei = 'com.xunlei.downloadprovider';
  const originalApps = [jd, meituan, taobao, flash];
  const newApps = [taobaoDeals, baiduDrive, quark, neteaseMusic, xunlei];
  const installed = [jd, taobao, ...newApps];

  testWidgets('The network tab controls only the installed target apps', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 680);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final updates = <List<String>>[];
    var blocked = <String>[];
    var deny = false;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'setBlockedApps') {
        final requested = List<String>.from(call.arguments as List);
        updates.add(requested);
        if (deny) throw PlatformException(code: 'permission_denied');
        blocked = requested;
      }
      return {
        'installed': [...installed, standaloneDrive, 'unrelated.app'],
        'blocked': blocked,
        'requested': blocked,
        'lockdown': false,
      };
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => LanguageProvider(null),
        child: localizedApp(HomePage()),
      ),
    );
    await tester.tap(find.text('联网控制'));
    await tester.pumpAndSettle();

    expect(find.byType(SwitchListTile), findsNothing);
    expect(find.text('夸克'), findsOneWidget);
    expect(find.byKey(const ValueKey(standaloneDrive)), findsNothing);
    for (final package in [...originalApps, ...newApps]) {
      expect(find.byKey(ValueKey(package)), findsOneWidget);
    }
    Color? cardColor(String package) =>
        tester.widget<Material>(find.byKey(ValueKey(package))).color;

    final jdCard = find.byKey(const ValueKey(jd));
    var previousRowY = double.negativeInfinity;
    for (final row in [
      [jd, meituan, taobao],
      [flash, taobaoDeals, baiduDrive],
      [quark, neteaseMusic, xunlei],
    ]) {
      final positions = [
        for (final package in row)
          tester.getTopLeft(find.byKey(ValueKey(package))),
      ];
      final rowY = positions.first.dy;
      expect(rowY, greaterThan(previousRowY));
      expect(positions.map((position) => position.dy), everyElement(rowY));
      expect(positions[1].dx, greaterThan(positions[0].dx));
      expect(positions[2].dx, greaterThan(positions[1].dx));
      previousRowY = rowY;
    }
    expect(tester.getCenter(find.text('京东')).dx, tester.getCenter(jdCard).dx);

    final allowedColor = cardColor(jd);
    expect(cardColor(taobao), allowedColor);
    expect(cardColor(meituan), isNot(allowedColor));
    await tester.tap(find.byKey(const ValueKey(meituan)));
    await tester.pumpAndSettle();
    expect(updates, isEmpty);

    deny = true;
    await tester.tap(find.text('全部禁止联网'));
    await tester.pumpAndSettle();
    expect(updates.single, installed);
    expect(cardColor(jd), allowedColor);
    expect(cardColor(taobao), allowedColor);

    deny = false;
    await tester.tap(find.text('全部禁止联网'));
    await tester.pumpAndSettle();
    expect(updates.last, installed);
    final blockedColor = cardColor(jd);
    expect(blockedColor, isNot(allowedColor));
    expect(cardColor(taobao), blockedColor);
    expect(cardColor(quark), blockedColor);

    await tester.tap(find.byKey(const ValueKey(jd)));
    await tester.pumpAndSettle();
    expect(updates.last, [taobao, ...newApps]);
    expect(cardColor(jd), allowedColor);
    expect(cardColor(taobao), blockedColor);

    await tester.tap(find.text('全部允许联网'));
    await tester.pumpAndSettle();
    expect(updates.last, isEmpty);
    expect(cardColor(taobao), allowedColor);
  });
}
