import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import './pages/language_provider.dart';
import './pages/home_page.dart';
import './pages/second_page.dart';
import './pages/photo.dart';
import './pages/chat.dart';
import './pages/html.dart';
import 'pages/video.dart';
import 'pages/not_found.dart';
import 'pages/splash_screen.dart';

void main() {
  runApp(
    ChangeNotifierProvider(
      create: (context) => LanguageProvider(),
      child: MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  var _themeColor = Colors.teal; //当前路由主题色

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'InTaroAdo',
      theme: ThemeData(
        scaffoldBackgroundColor: Color(0xffffffff),
        primarySwatch: _themeColor, //用于导航栏、FloatingActionButton的背景色等
        iconTheme: IconThemeData(color: _themeColor), //用于Icon颜色
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.teal, // 主色
          primary: Colors.teal, // 主要按钮颜色
          secondary: Colors.orange, // 次要按钮颜色
          onPrimary: Colors.white, // 主按钮上的文字颜色
          onSecondary: Colors.white, // 次按钮上的文字颜色
        ),
      ),
      initialRoute: '/splash', // 设置初始路由为启动页
      routes: {
        '/splash': (context) => SplashScreen(), // 添加启动页路由
        '/': (context) => HomePage(), // 首页路由
        '/second': (context) => SecondPage(),
        '/photo': (context) => ImagePickerWidget(),
        '/chat': (context) => ChatPage(),
        '/html': (context) {
          // 从路由参数中获取视频地址
          final arguments = ModalRoute.of(context)!.settings.arguments
              as Map<String, dynamic>?;
          final url = arguments?['url'] as String? ?? '';
          final title = arguments?['title'] as String? ?? '';
          return WebViewPage(title: title, url: url);
        },
        '/video': (context) {
          // 从路由参数中获取视频地址
          final arguments = ModalRoute.of(context)!.settings.arguments
              as Map<String, dynamic>?;
          final videoUrl = arguments?['videoUrl'] as String? ?? '';
          return MyVideoPlayer(videoUrl: videoUrl);
        },
      },
      // 404页面
      onUnknownRoute: (settings) {
        return MaterialPageRoute(
          builder: (context) => NotFoundPage(routeName: settings.name),
        );
      },
    );
  }
}
