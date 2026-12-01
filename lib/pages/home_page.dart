import 'dart:io';

import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import './index.dart';
import './list_page.dart';
import './recharge.dart';
import './profile.dart';
import 'language_provider.dart';

class HomePage extends StatefulWidget {
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context);

    final List<Widget> pages = [
      Index(),
      ListPage(),
      RechargeFormPage(),
      ProfilePage(),
    ];
    return Scaffold(
      appBar: AppBar(
        leading: Builder(
          builder: (context) {
            return IconButton(
              icon: Icon(Icons.dashboard, color: Colors.white), //自定义图标
              onPressed: () {
                // 打开抽屉菜单
                Scaffold.of(context).openDrawer();
              },
            );
          },
        ),
        title: Text('InTaroAdo', style: TextStyle(color: Color(0xFFc4f8e7))),
        backgroundColor: Color(0xFF1c3c31),
        actions: [
          Tooltip(
            message: l10n.selectLanguage,
            child: TextButton(
              onPressed: () => _showLanguageDialog(context, locale),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    locale.languageCode == 'zh' ? l10n.chinese : l10n.english,
                    style: const TextStyle(color: Color(0xFFc4f8e7)),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.language, color: Colors.white),
                ],
              ),
            ),
          ),
        ],
      ),
      drawer: _buildDrawer(context),
      body: Container(color: Colors.white, child: pages[_currentIndex]),
      bottomNavigationBar: BottomNavigationBar(
        backgroundColor: Color(0xFF1c3c31),
        currentIndex: _currentIndex,
        type: BottomNavigationBarType.fixed,
        items: [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: l10n.home),
          BottomNavigationBarItem(
            icon: Icon(Icons.list),
            label: l10n.githubUsers,
          ),
          BottomNavigationBarItem(icon: Icon(Icons.post_add), label: l10n.form),
          BottomNavigationBarItem(
            icon: Icon(Icons.video_call),
            label: l10n.myVideos,
          ),
        ],
        selectedItemColor: Color(0xFFc4f8e7),
        unselectedItemColor: Colors.white,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Color(0xFF1c3c31),
        child: Icon(Icons.settings, color: Color(0xFFc4f8e7)),
        onPressed: () {
          Navigator.pushNamed(context, '/second');
        },
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }

  Widget _buildDrawer(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: BoxDecoration(color: Color(0xFF1c3c31)),
            child: Text(
              l10n.menuTitle,
              style: TextStyle(color: Colors.white, fontSize: 24),
            ),
          ),
          ListTile(
            leading: Icon(Icons.settings),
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
              setState(() {
                Navigator.pop(context);
                _currentIndex = 3;
              });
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

  Future<void> _showLanguageDialog(BuildContext context, Locale locale) async {
    var selection = locale;
    final result = await showDialog<Locale>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final l10n = AppLocalizations.of(context);
          return AlertDialog(
            backgroundColor: Colors.white,
            title: Text(l10n.selectLanguage),
            content: RadioGroup<Locale>(
              groupValue: selection,
              onChanged: (value) {
                if (value != null) setDialogState(() => selection = value);
              },
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RadioListTile<Locale>(
                    value: Locale('zh'),
                    title: Text('中文'),
                    activeColor: Color(0xFF1c3c31),
                  ),
                  RadioListTile<Locale>(
                    value: Locale('en'),
                    title: Text('English'),
                    activeColor: Color(0xFF1c3c31),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l10n.cancel),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, selection),
                child: Text(l10n.confirm),
              ),
            ],
          );
        },
      ),
    );
    if (result != null && context.mounted) {
      context.read<LanguageProvider>().changeLanguage(result);
    }
  }
}
