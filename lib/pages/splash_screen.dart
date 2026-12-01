import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

// 启动页组件
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _navigateToHome();
  }

  Future<void> _navigateToHome() async {
    // 模拟初始化过程，延迟2秒
    await Future.delayed(const Duration(seconds: 2));

    if (!mounted) return;

    // 使用 pushNamedAndRemoveUntil 清除所有路由，跳转到首页
    Navigator.of(context).pushNamedAndRemoveUntil(
      '/',
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.teal, // 使用主题色作为背景
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 应用图标或logo
            Icon(
              Icons.apps,
              size: 80,
              color: Colors.white,
            ),
            SizedBox(height: 20),
            // 应用名称
            Text(
              'InTaroAdo',
              style: TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 10),
            // 版本信息
            Text(
              AppLocalizations.of(context).splashVersion('1.0.0'),
              style: TextStyle(
                color: Colors.white70,
                fontSize: 16,
              ),
            ),
            SizedBox(height: 40),
            // 加载指示器
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}
