import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:intaroado/services/phone_sms_service.dart';
import 'package:material_ui/material_ui.dart';

import './call_blocker.dart';
import './network_control.dart';
import './novel_shelf.dart';
import './phone_sms.dart';

class HomePage extends StatefulWidget {
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const _navigationColor = Color(0xFF1c3c31);
  static const _actionColor = Color(0xFFc4f8e7);

  int _currentIndex = 0;
  final GlobalKey<NovelShelfPageState> _novelShelfKey =
      GlobalKey<NovelShelfPageState>();

  @override
  void initState() {
    super.initState();
    PhoneSmsService.setEventHandler((call) async {
      if (call.method == 'dialIntent' && call.arguments is String) {
        if (!mounted) return;
        setState(() => _currentIndex = 0);
        PhoneSmsService.incomingDial.value = call.arguments as String;
      }
    });
  }

  @override
  void dispose() {
    // The splash transition replaces this page with a new one; keep the
    // shared channel handler so dial intents still reach the new instance.
    super.dispose();
  }

  void _importNovel() {
    _novelShelfKey.currentState?.importBooks();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final List<Widget> pages = [
      const PhoneSmsPage(),
      const CallBlockerPage(),
      const NetworkControlPage(),
      NovelShelfPage(key: _novelShelfKey),
    ];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        drawer: _buildDrawer(context),
        body: SafeArea(
          bottom: false,
          child: ColoredBox(color: Colors.white, child: pages[_currentIndex]),
        ),
        bottomNavigationBar: BottomNavigationBar(
          backgroundColor: _navigationColor,
          currentIndex: _currentIndex,
          type: BottomNavigationBarType.fixed,
          items: [
            BottomNavigationBarItem(icon: Icon(Icons.phone), label: l10n.phoneSms),
            BottomNavigationBarItem(
              icon: Icon(Icons.shield_outlined),
              label: l10n.callBlocker,
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.wifi),
              label: l10n.networkControl,
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.auto_stories),
              label: l10n.myNovels,
            ),
          ],
          selectedItemColor: _actionColor,
          unselectedItemColor: Colors.white,
          onTap: (index) {
            setState(() {
              _currentIndex = index;
            });
          },
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
        floatingActionButton: Builder(
          builder: (context) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_currentIndex == 3 && !kIsWeb)
                FloatingActionButton(
                  heroTag: 'novel-import',
                  tooltip: l10n.novelImport,
                  backgroundColor: _navigationColor,
                  foregroundColor: _actionColor,
                  onPressed: _importNovel,
                  child: const Icon(Icons.add),
                ),
              const SizedBox(height: 12),
              FloatingActionButton(
                heroTag: 'menu',
                tooltip: MaterialLocalizations.of(context).openAppDrawerTooltip,
                backgroundColor: _navigationColor,
                foregroundColor: _actionColor,
                onPressed: Scaffold.of(context).openDrawer,
                child: const Icon(Icons.menu),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDrawer(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Builder(
      builder: (drawerContext) => PopScope<void>(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) Scaffold.of(drawerContext).closeDrawer();
        },
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: const SystemUiOverlayStyle(
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
          ),
          child: Drawer(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                DrawerHeader(
                  margin: EdgeInsets.zero,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  decoration: const BoxDecoration(color: _navigationColor),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      l10n.menuTitle,
                      style: const TextStyle(color: Colors.white, fontSize: 24),
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.settings_outlined),
                  title: Text(l10n.settings),
                  onTap: () {
                    Scaffold.of(drawerContext).closeDrawer();
                    Navigator.pushNamed(drawerContext, '/second');
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: Text(l10n.personalProfile),
                  onTap: () {
                    Navigator.pushNamed(context, '/myProfile');
                  },
                ),
                ListTile(
                  leading: Icon(Icons.photo),
                  title: Text(l10n.photos),
                  onTap: () {
                    Navigator.pushNamed(context, '/photo');
                  },
                ),
                ListTile(
                  leading: Icon(Icons.chat),
                  title: Text(l10n.chat),
                  onTap: () {
                    Navigator.pushNamed(context, '/chat');
                  },
                ),
                ListTile(
                  leading: Icon(Icons.dangerous),
                  title: Text('404'),
                  onTap: () {
                    Navigator.pushNamed(context, '/chat7');
                  },
                ),
                ListTile(
                  leading: Icon(Icons.password),
                  title: Text(l10n.oneTimePassword),
                  onTap: () {
                    Navigator.pushNamed(context, '/otp');
                  },
                ),
                ListTile(
                  leading: Icon(Icons.book_online),
                  title: Text(l10n.productDetails),
                  onTap: () {
                    Navigator.pushNamed(context, '/productDetails');
                  },
                ),
                ListTile(
                  leading: Icon(Icons.html),
                  title: Text(l10n.webPage),
                  onTap: () {
                    Navigator.pushNamed(
                      context,
                      '/html',
                      arguments: {
                        'title': l10n.notes,
                        'url': "https://share.note.youdao.com/s/Fj4O4upm",
                      },
                    );
                  },
                ),
                ListTile(
                  leading: Icon(Icons.video_call),
                  title: Text(l10n.video),
                  onTap: () {
                    Scaffold.of(drawerContext).closeDrawer();
                    Navigator.pushNamed(drawerContext, '/videos');
                  },
                ),
                ListTile(
                  leading: Icon(Icons.widgets),
                  title: Text('UI-GetWidget'),
                  onTap: () {
                    Navigator.pushNamed(context, '/getwidget');
                  },
                ),
                ListTile(
                  leading: Icon(Icons.exit_to_app),
                  title: Text(l10n.exitApp),
                  onTap: () {
                    _showExitConfirmationDialog(context);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showExitConfirmationDialog(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.confirmExit),
        content: Text(l10n.exitQuestion),
        actions: [
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min, // 让Row只占用最小空间
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(l10n.cancel),
                ),
                SizedBox(width: 16), // 添加间距
                TextButton(
                  onPressed: () {
                    Navigator.pop(context); // 关闭对话框
                    exit(0); // 这会立即终止应用程序
                  },
                  child: Text(l10n.confirmExit),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
