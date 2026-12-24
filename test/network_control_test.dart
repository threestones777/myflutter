import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/pages/home_page.dart';
import 'package:intaroado/pages/language_provider.dart';
import 'package:intaroado/services/phone_sms_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'localized_app.dart';

void main() {
  const channel = MethodChannel('intaroado/network_control');
  const jd = 'com.jingdong.app.mall';
  const meituan = 'com.sankuai.meituan';
  const taobao = 'com.taobao.taobao';
  const settings = 'com.android.settings';

  Map<String, Object?> app(
    String package,
    String label, {
    bool system = false,
  }) => {'package': package, 'label': label, 'system': system, 'icon': null};

  testWidgets(
    'Network control opened from the phone menu manages installed apps per transport',
    (tester) async {
      tester.view.physicalSize = const Size(360, 680);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var wifi = <String>[];
      var mobile = <String>[];
      var appliedWifi = <String>[];
      var appliedMobile = <String>[];
      final updates = <Map<String, List<String>>>[];
      var deny = false;
      Map<String, Object?> status() => {
        'installed': [jd, meituan, taobao, settings],
        'wifi': wifi,
        'mobile': mobile,
        'appliedWifi': appliedWifi,
        'appliedMobile': appliedMobile,
        'lockdown': false,
      };
      final apps = [
        app(jd, '京东'),
        app(meituan, '美团'),
        app(taobao, '淘宝'),
        app(settings, '设置', system: true),
      ];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        switch (call.method) {
          case 'getApps':
            return apps;
          case 'getStatus':
            return status();
          case 'setRules':
            final args = Map<Object?, Object?>.from(call.arguments as Map);
            final nextWifi = (args['blockedWifi'] as List).cast<String>();
            final nextMobile = (args['blockedMobile'] as List).cast<String>();
            updates.add({'wifi': nextWifi, 'mobile': nextMobile});
            if (deny) throw PlatformException(code: 'permission_denied');
            wifi = List.of(nextWifi);
            mobile = List.of(nextMobile);
            appliedWifi = List.of(nextWifi);
            appliedMobile = List.of(nextMobile);
            return status();
          default:
            return null;
        }
      });
      messenger.setMockMethodCallHandler(PhoneSmsService.channel, (call) async {
        switch (call.method) {
          case 'getState':
            return {
              'supported': true,
              'phoneDefault': true,
              'smsDefault': true,
              'callLogGranted': true,
              'callLogWriteGranted': true,
              'smsGranted': true,
              'callGranted': true,
              'contactsGranted': false,
            };
          case 'getCallLog':
            return {'entries': <Object?>[], 'hasMore': false, 'total': 0};
          case 'getConversations':
            return <Object?>[];
          default:
            return null;
        }
      });
      messenger.setMockMethodCallHandler(
        const MethodChannel('intaroado/contacts'),
        (call) async {
          switch (call.method) {
            case 'getState':
              return {
                'supported': true,
                'readGranted': false,
                'writeGranted': false,
              };
            default:
              return null;
          }
        },
      );
      addTearDown(() {
        messenger.setMockMethodCallHandler(channel, null);
        messenger.setMockMethodCallHandler(PhoneSmsService.channel, null);
        messenger.setMockMethodCallHandler(
          const MethodChannel('intaroado/contacts'),
          null,
        );
      });

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => LanguageProvider(null),
          child: localizedApp(HomePage()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('联网控制'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('phone-sms-more')));
      await tester.pumpAndSettle();
      expect(find.text('骚扰拦截'), findsOneWidget);
      expect(find.text('联网控制'), findsOneWidget);
      expect(
        tester.getCenter(find.text('联网控制')).dy,
        greaterThan(tester.getCenter(find.text('骚扰拦截')).dy),
      );
      await tester.tap(find.text('联网控制'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('network-back')), findsOneWidget);
      expect(find.text('联网控制'), findsOneWidget);
      expect(find.text('数据'), findsOneWidget);
      expect(find.text('WLAN'), findsOneWidget);
      expect(find.text('3 个应用 · 0 个受限'), findsOneWidget);
      final statusBar = tester
          .widgetList<AnnotatedRegion<SystemUiOverlayStyle>>(
            find.ancestor(
              of: find.byKey(const ValueKey('network-page')),
              matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
            ),
          )
          .first;
      expect(statusBar.value.statusBarIconBrightness, Brightness.dark);
      expect(find.byKey(const ValueKey('network-filter-all')), findsOneWidget);
      expect(find.byKey(const ValueKey('network-filter-data')), findsOneWidget);
      expect(find.byKey(const ValueKey('network-filter-wifi')), findsOneWidget);

      // Uninstallable apps are listed first; system apps have their own tab.
      expect(find.text('京东'), findsOneWidget);
      expect(find.text('美团'), findsOneWidget);
      expect(find.text('淘宝'), findsOneWidget);
      expect(find.text('设置'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('network-tab-system')));
      await tester.pumpAndSettle();
      expect(find.text('设置'), findsOneWidget);
      expect(find.text('京东'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('network-tab-user')));
      await tester.pumpAndSettle();

      Finder circleIcon(String key, IconData icon) => find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byIcon(icon),
      );
      expect(circleIcon('network-data-$meituan', Icons.check), findsOneWidget);
      expect(circleIcon('network-wifi-$meituan', Icons.check), findsOneWidget);
      expect(circleIcon('network-all-data', Icons.check), findsOneWidget);
      expect(circleIcon('network-all-wifi', Icons.check), findsOneWidget);

      // Data and WLAN are controlled independently.
      await tester.tap(find.byKey(const ValueKey('network-data-$meituan')));
      await tester.pumpAndSettle();
      expect(updates.single['mobile'], [meituan]);
      expect(updates.single['wifi'], isEmpty);
      expect(circleIcon('network-data-$meituan', Icons.check), findsNothing);
      expect(circleIcon('network-wifi-$meituan', Icons.check), findsOneWidget);
      expect(circleIcon('network-all-data', Icons.remove), findsOneWidget);
      expect(find.text('3 个应用 · 1 个受限'), findsOneWidget);

      // Restricted chips filter the visible rows by transport.
      await tester.tap(find.byKey(const ValueKey('network-filter-data')));
      await tester.pumpAndSettle();
      expect(find.text('美团'), findsOneWidget);
      expect(find.text('京东'), findsNothing);
      expect(find.text('淘宝'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('network-filter-all')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('network-wifi-$taobao')));
      await tester.pumpAndSettle();
      expect(updates.last['wifi'], [taobao]);
      expect(updates.last['mobile'], [meituan]);
      expect(circleIcon('network-wifi-$taobao', Icons.check), findsNothing);
      expect(circleIcon('network-all-wifi', Icons.remove), findsOneWidget);

      // Tapping an app row opens the prototype-style detail sheet.
      await tester.tap(find.byKey(const ValueKey('network-app-$jd')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('network-detail-sheet')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('network-detail-sheet')),
          matching: find.text(jd),
        ),
        findsOneWidget,
      );
      expect(find.text('com.example.app'), findsNothing);
      Finder detailSwitch(String key) => find.descendant(
        of: find.byKey(const ValueKey('network-detail-sheet')),
        matching: find.byKey(ValueKey(key)),
      );
      expect(detailSwitch('network-detail-data'), findsOneWidget);
      expect(detailSwitch('network-detail-wifi'), findsOneWidget);
      expect(detailSwitch('network-detail-background'), findsOneWidget);
      expect(detailSwitch('network-detail-roaming'), findsOneWidget);
      await tester.tap(detailSwitch('network-detail-data'));
      await tester.pumpAndSettle();
      expect(circleIcon('network-data-$jd', Icons.check), findsNothing);
      expect(updates.last['mobile'], unorderedEquals([meituan, jd]));
      await tester.tapAt(const Offset(20, 100));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('network-detail-sheet')), findsNothing);

      // Header circle: mixed selection allows all, then blocks all in the tab.
      await tester.tap(find.byKey(const ValueKey('network-all-wifi')));
      await tester.pumpAndSettle();
      expect(updates.last['wifi'], isEmpty);
      expect(updates.last['mobile'], unorderedEquals([meituan, jd]));

      await tester.tap(find.byKey(const ValueKey('network-all-wifi')));
      await tester.pumpAndSettle();
      expect(updates.last['wifi'], unorderedEquals([jd, meituan, taobao]));
      expect(updates.last['mobile'], unorderedEquals([meituan, jd]));
      expect(circleIcon('network-all-wifi', Icons.check), findsNothing);
      expect(circleIcon('network-wifi-$jd', Icons.check), findsNothing);

      // A denied VPN request keeps the previous rules and reports the error.
      deny = true;
      await tester.tap(find.byKey(const ValueKey('network-data-$jd')));
      await tester.pumpAndSettle();
      expect(find.text('未获得 VPN 授权。'), findsOneWidget);
      expect(circleIcon('network-data-$jd', Icons.check), findsNothing);
      deny = false;
      await tester.tap(find.byKey(const ValueKey('network-data-$jd')));
      await tester.pumpAndSettle();
      expect(circleIcon('network-data-$jd', Icons.check), findsOneWidget);

      // Search filters the active tab.
      await tester.tap(find.byKey(const ValueKey('network-search')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('network-search-field')),
        '美团',
      );
      await tester.pumpAndSettle();
      expect(find.text('美团'), findsWidgets);
      expect(find.text('京东'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('network-search')));
      await tester.pumpAndSettle();
      expect(find.text('京东'), findsOneWidget);

      // Interrupted rules show the restore banner, which resends saved rules.
      appliedWifi = [];
      appliedMobile = [];
      await messenger.handlePlatformMessage(
        channel.name,
        const StandardMethodCodec().encodeMethodCall(
          MethodCall('statusChanged', status()),
        ),
        (_) {},
      );
      await tester.pumpAndSettle();
      expect(find.text('联网控制已中断，可恢复已保存的规则。'), findsOneWidget);
      await tester.tap(find.text('恢复规则'));
      await tester.pumpAndSettle();
      expect(updates.last['wifi'], unorderedEquals([jd, meituan, taobao]));
      expect(updates.last['mobile'], [meituan]);
      expect(find.text('联网控制已中断，可恢复已保存的规则。'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('network-back')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('network-back')), findsNothing);
      expect(
        find.byKey(const ValueKey('phone-sms-dialpad-entry')),
        findsWidgets,
      );
    },
  );
}
