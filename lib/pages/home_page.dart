import 'package:material_ui/material_ui.dart';
// import 'package:flutter/services.dart';
import 'dart:io';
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
    final languageProvider = Provider.of<LanguageProvider>(context);

    final List<Widget> pages = [
      Index(),
      ListPage(),
      RechargeFormPage(),
      ProfilePage(),
    ];
    return Scaffold(
      appBar: AppBar(
        leading: Builder(builder: (context) {
          return IconButton(
            icon: Icon(Icons.dashboard, color: Colors.white), //自定义图标
            onPressed: () {
              // 打开抽屉菜单
              Scaffold.of(context).openDrawer();
            },
          );
        }),
        title: Text(
          'InTaroAdo',
          style: TextStyle(color: Color(0xFFc4f8e7)),
        ),
        backgroundColor: Color(0xFF1c3c31),
        actions: [
          Row(
            children: [
              Text(
                languageProvider.langs[languageProvider.selectedLang],
                style: TextStyle(color: Color(0xFFc4f8e7)),
              ),
              IconButton(
                icon: Icon(
                  Icons.language,
                  color: Color(0xFFffffff),
                ),
                onPressed: () {
                  _showShareDialog(context, languageProvider);
                },
              ),
            ],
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
          BottomNavigationBarItem(icon: Icon(Icons.home), label: '首页'),
          BottomNavigationBarItem(icon: Icon(Icons.list), label: 'GitHub用户'),
          BottomNavigationBarItem(icon: Icon(Icons.post_add), label: '表单'),
          BottomNavigationBarItem(icon: Icon(Icons.video_call), label: '我的视频'),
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
        child: Icon(
          Icons.settings,
          color: Color(0xFFc4f8e7),
        ),
        onPressed: () {
          Navigator.pushNamed(context, '/second');
        },
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }

  Widget _buildDrawer(BuildContext context) {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
              color: Color(0xFF1c3c31),
            ),
            child: Text(
              '菜单标题',
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
              ),
            ),
          ),
          ListTile(
            leading: Icon(Icons.settings),
            title: Text('个人资料'),
            onTap: () {
              Navigator.pushNamed(context, '/myProfile');
            },
          ),
          ListTile(
            leading: Icon(Icons.photo),
            title: Text('照片'),
            onTap: () {
              Navigator.pushNamed(context, '/photo');
            },
          ),
          ListTile(
            leading: Icon(Icons.chat),
            title: Text('聊天'),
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
            title: Text('一次性密码'),
            onTap: () {
              Navigator.pushNamed(context, '/otp');
            },
          ),
          ListTile(
            leading: Icon(Icons.book_online),
            title: Text('产品详情'),
            onTap: () {
              Navigator.pushNamed(context, '/productDetails');
            },
          ),
          ListTile(
            leading: Icon(Icons.html),
            title: Text('网页'),
            onTap: () {
              Navigator.pushNamed(
                context,
                '/html',
                arguments: {
                  'title': "笔记",
                  'url': "https://share.note.youdao.com/s/Fj4O4upm",
                },
              );
            },
          ),
          ListTile(
            leading: Icon(Icons.video_call),
            title: Text('视频'),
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
            title: Text('退出'),
            onTap: () {
              _showExitConfirmationDialog(context);
            },
          ),
        ],
      ),
    );
  }

  void _showExitConfirmationDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("确认退出"),
        content: Text("您确定要退出应用吗？"),
        actions: [
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min, // 让Row只占用最小空间
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text("取消"),
                ),
                SizedBox(width: 16), // 添加间距
                TextButton(
                  onPressed: () {
                    Navigator.pop(context); // 关闭对话框
                    exit(0); // 这会立即终止应用程序
                  },
                  child: Text("确认退出"),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showShareDialog(
      BuildContext context, LanguageProvider languageProvider) {
    showDialog(
      context: context,
      builder: (context) {
        int tempSelectedIndex = languageProvider.selectedLang;
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              backgroundColor: Color(0xFFffffff),
              title: Text(
                "选择语言",
                style: TextStyle(color: Color(0xFF1c3c31)),
              ),
              content: RadioGroup<int>(
                groupValue: tempSelectedIndex,
                onChanged: (value) {
                  if (value != null) setState(() => tempSelectedIndex = value);
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: languageProvider.langs.asMap().entries.map((entry) {
                    return RadioListTile<int>(
                      title: Text(
                        entry.value,
                        style: TextStyle(color: Color(0xFF1c3c31)),
                      ),
                      value: entry.key,
                      activeColor: Color(0xFF1c3c31),
                    );
                  }).toList(),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    "取消",
                    style: TextStyle(color: Color(0xFF1c3c31)),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    languageProvider.changeLanguage(tempSelectedIndex);
                    Navigator.pop(context);
                  },
                  child: Text("确认", style: TextStyle(color: Color(0xFF1c3c31))),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
