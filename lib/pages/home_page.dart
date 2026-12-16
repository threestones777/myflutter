import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:intaroado/services/contacts_service.dart';
import 'package:intaroado/services/phone_sms_service.dart';
import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';
import '../widgets/protruding_bottom_bar.dart';
import './mine_page.dart';
import './novel_shelf.dart';
import './phone_sms.dart';

class HomePage extends StatefulWidget {
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  int _currentIndex = 0;
  final Set<int> _visitedTabs = {0};
  late final AnimationController _tabController;
  double _tabFrom = 0;
  final GlobalKey<NovelShelfPageState> _novelShelfKey =
      GlobalKey<NovelShelfPageState>();

  @override
  void initState() {
    super.initState();
    _tabController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
      value: 1,
    );
    PhoneSmsService.setEventHandler((call) async {
      if (!mounted) return;
      if (call.method == 'dialIntent' && call.arguments is String) {
        _selectTab(0);
        PhoneSmsService.incomingDial.value = call.arguments as String;
      } else if (call.method == 'openIntent' && call.arguments is Map) {
        _selectTab(0);
        PhoneSmsService.incomingOpen.value = PhoneSmsOpenTarget.fromMap(
          Map<Object?, Object?>.from(call.arguments as Map),
        );
      }
    });
    ContactsService.setEventHandler((call) async {
      if (!mounted) return;
      if (call.method == 'contactIntent' && call.arguments is Map) {
        _selectTab(0);
        ContactsService.incomingOpen.value = ContactOpenTarget.fromMap(
          Map<Object?, Object?>.from(call.arguments as Map),
        );
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    // The splash transition replaces this page with a new one; keep the
    // shared channel handler so dial intents still reach the new instance.
    super.dispose();
  }

  double get _tabPosition {
    final t = Curves.easeOutCubic.transform(_tabController.value);
    return _tabFrom + (_currentIndex - _tabFrom) * t;
  }

  void _selectTab(int index) {
    if (index == _currentIndex) return;
    _tabFrom = _tabPosition;
    setState(() {
      _currentIndex = index;
      _visitedTabs.add(index);
    });
    _tabController.forward(from: 0);
  }

  void _importNovel() {
    _novelShelfKey.currentState?.importBooks();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final onMain = palette.onMain.computeLuminance() > 0.45
        ? Brightness.dark
        : Brightness.light;
    final onBackground = palette.bg.computeLuminance() > 0.45
        ? Brightness.dark
        : Brightness.light;

    final List<Widget> pages = [
      const PhoneSmsPage(),
      const MinePage(),
      NovelShelfPage(key: _novelShelfKey),
    ];
    final showImport = _currentIndex == 2 && !kIsWeb;
    final navItems = [
      ProtrudingNavItem(
        key: const ValueKey('nav-phone-sms'),
        icon: Icons.phone,
        label: l10n.phoneSms,
      ),
      ProtrudingNavItem(
        key: const ValueKey('nav-mine'),
        icon: Icons.person_outline,
        activeIcon: Icons.person,
        label: l10n.mine,
      ),
      ProtrudingNavItem(
        key: const ValueKey('nav-novels'),
        icon: Icons.auto_stories,
        label: l10n.myNovels,
      ),
    ];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarIconBrightness: onBackground,
        statusBarBrightness: onBackground == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
        systemNavigationBarIconBrightness: onMain,
      ),
      child: Scaffold(
        body: Stack(
          children: [
            Positioned.fill(
              child: SafeArea(
                bottom: false,
                child: ColoredBox(
                  color: palette.bg,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      for (var i = 0; i < pages.length; i++)
                        if (_visitedTabs.contains(i))
                          Positioned.fill(
                            key: ValueKey('tab-page-$i'),
                            child: Offstage(
                              offstage: i != _currentIndex,
                              child: TickerMode(
                                enabled: i == _currentIndex,
                                child: pages[i],
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
              ),
            ),
            if (showImport)
              Positioned(
                left: 0,
                right: 0,
                bottom: 30,
                child: Center(
                  child: FloatingActionButton(
                    heroTag: 'novel-import',
                    tooltip: l10n.novelImport,
                    backgroundColor: palette.main,
                    foregroundColor: palette.onMain,
                    onPressed: _importNovel,
                    child: const Icon(Icons.add),
                  ),
                ),
              ),
          ],
        ),
        bottomNavigationBar: AnimatedBuilder(
          animation: _tabController,
          builder: (context, _) {
            return ProtrudingBottomNav(
              position: _tabPosition,
              currentIndex: _currentIndex,
              palette: palette,
              items: navItems,
              onTap: _selectTab,
            );
          },
        ),
      ),
    );
  }
}
