import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:intaroado/pages/backup_security.dart';
import 'package:intaroado/services/app_theme.dart';
import 'package:material_ui/material_ui.dart';

Future<BuildContext> _host(WidgetTester tester, {String locale = 'zh'}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(320, 568);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    MaterialApp(
      locale: Locale(locale),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      theme: buildAppTheme(AppPalettes.festive),
      home: const Scaffold(),
    ),
  );
  await tester.pumpAndSettle();
  return tester.element(find.byType(Scaffold));
}

Finder _key(String name) => find.byKey(ValueKey(name));

Future<void> _tap(WidgetTester tester, String name) async {
  await tester.ensureVisible(_key(name));
  await tester.pumpAndSettle();
  await tester.tap(_key(name));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('窄屏弹出键盘时校验新密码，确认后保留首尾空格和记忆选项', (tester) async {
    final context = await _host(tester);
    final result = promptBackupPassword(context, confirm: true);
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 235);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    final password = _key('backup-password');
    expect(tester.widget<TextField>(password).obscureText, isTrue);
    await tester.enterText(password, '        ');
    await _tap(tester, 'backup-password-submit');
    expect(find.text('请输入备份密码'), findsOneWidget);
    await tester.enterText(password, '1234567');
    await _tap(tester, 'backup-password-submit');
    expect(
      tester.widget<TextField>(password).decoration!.errorText,
      '密码至少需要 8 个字符',
    );
    const original = ' 保留空格1234 ';
    final repeat = _key('backup-password-confirm');
    await tester.enterText(password, original);
    await tester.enterText(repeat, original.trim());
    await _tap(tester, 'backup-password-submit');
    expect(find.text('两次输入的密码不一致'), findsOneWidget);
    await tester.enterText(repeat, original);
    await _tap(tester, 'backup-password-remember');
    await _tap(tester, 'backup-password-submit');
    final input = await result;
    expect(input?.password, original);
    expect(input?.remember, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('英文导入重试只需要原密码，默认不覆盖记住的密码', (tester) async {
    final context = await _host(tester, locale: 'en');
    final result = promptBackupPassword(
      context,
      confirm: false,
      incorrect: true,
    );
    await tester.pumpAndSettle();
    expect(_key('backup-password-confirm'), findsNothing);
    expect(
      find.textContaining('incorrect or the backup is damaged'),
      findsOneWidget,
    );
    await tester.enterText(_key('backup-password'), 'old-password');
    await _tap(tester, 'backup-password-visibility');
    expect(
      find.textContaining('incorrect or the backup is damaged'),
      findsNothing,
    );
    expect(
      tester.widget<TextField>(_key('backup-password')).obscureText,
      isFalse,
    );
    await _tap(tester, 'backup-password-submit');
    final input = await result;
    expect(input?.password, 'old-password');
    expect(input?.remember, isFalse);
    expect(tester.takeException(), isNull);
  });

  for (final entry in {
    'backup-security-encryption': BackupSecurityAction.disable,
    'backup-security-forget': BackupSecurityAction.forget,
  }.entries) {
    testWidgets('${entry.value.name} 取消二次确认后仍可重新操作', (tester) async {
      final context = await _host(tester);
      final result = showBackupSecurity(
        context,
        enabled: true,
        remembered: true,
      );
      await tester.pumpAndSettle();
      expect(find.text('已记住'), findsOneWidget);
      await _tap(tester, entry.key);
      expect(_key('backup-security-confirm'), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(_key('backup-security-confirm'), findsNothing);
      await _tap(tester, entry.key);
      await _tap(tester, 'backup-security-confirm');
      expect(await result, entry.value);
      expect(tester.takeException(), isNull);
    });
  }
}
