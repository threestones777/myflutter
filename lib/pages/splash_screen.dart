import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';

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
    // 模拟初始化过程，延迟1秒
    await Future.delayed(const Duration(seconds: 1));

    if (!mounted) return;

    // 使用 pushNamedAndRemoveUntil 清除所有路由，跳转到首页
    Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Scaffold(
      backgroundColor: palette.main,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.apps, size: 80, color: palette.onMain),
            const SizedBox(height: 20),
            Text(
              'InTaroAdo',
              style: TextStyle(
                color: palette.onMain,
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              AppLocalizations.of(context).splashVersion('1.0.0'),
              style: TextStyle(
                color: palette.onMain.withValues(alpha: 0.7),
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 40),
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(palette.onMain),
            ),
          ],
        ),
      ),
    );
  }
}
