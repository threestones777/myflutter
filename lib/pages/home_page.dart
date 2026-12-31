import 'package:flutter/services.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:intaroado/services/contacts_service.dart';
import 'package:intaroado/services/phone_sms_service.dart';
import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';
import '../services/notes_store.dart';
import '../widgets/glass.dart';
import '../widgets/glass_bottom_bar.dart';
import './mine_page.dart';
import './novel_shelf.dart';
import './phone_sms.dart';

class HomePage extends StatefulWidget {
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _currentIndex = 0;
  final Set<int> _visitedTabs = {0};
  final _notesStore = NotesStore();

  @override
  void initState() {
    super.initState();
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
    _notesStore.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    if (index == _currentIndex) return;
    setState(() {
      _currentIndex = index;
      _visitedTabs.add(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);

    final List<Widget> pages = [
      const PhoneSmsPage(),
      MinePage(notesStore: _notesStore),
      const NovelShelfPage(),
    ];
    final navItems = [
      GlassNavItem(
        key: const ValueKey('nav-phone-sms'),
        icon: Icons.phone_outlined,
        selectedIcon: Icons.phone_rounded,
        label: l10n.phoneSms,
      ),
      GlassNavItem(
        key: const ValueKey('nav-mine'),
        icon: Icons.person_outline_rounded,
        selectedIcon: Icons.person_rounded,
        label: l10n.mine,
      ),
      GlassNavItem(
        key: const ValueKey('nav-novels'),
        icon: Icons.auto_stories_outlined,
        selectedIcon: Icons.auto_stories_rounded,
        label: l10n.myNovels,
      ),
    ];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: palette.backdropOverlay,
      child: Scaffold(
        backgroundColor: palette.bg,
        extendBody: true,
        endDrawer: MineSettingsDrawer(notesStore: _notesStore),
        endDrawerEnableOpenDragGesture: false,
        body: Stack(
          fit: StackFit.expand,
          children: [
            GlassBackdrop(palette: palette),
            SafeArea(
              bottom: false,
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
          ],
        ),
        bottomNavigationBar: GlassBottomBar(
          currentIndex: _currentIndex,
          // 通讯和我的只模糊底栏区域，避免顶栏和头像的颜色映入选中项。
          boundedBackdrop: _currentIndex == 0 || _currentIndex == 1,
          items: navItems,
          onTap: _selectTab,
        ),
      ),
    );
  }
}
