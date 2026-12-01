import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class MyProfilePage extends StatefulWidget {
  const MyProfilePage({super.key});

  @override
  State<MyProfilePage> createState() => _MyProfilePageState();
}

class _MyProfilePageState extends State<MyProfilePage> {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 顶部用户信息卡片
              Container(
                decoration: const BoxDecoration(
                  color: Color(0xFF6A1B9A),
                ),
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    const SizedBox(height: 40),
                    Image(
                      image: NetworkImage(
                          "https://img02.mockplus.cn/image/2022-12-07/312b96b0-757f-11ed-8f48-196e8401bd9a.png"),
                      width: 100.0,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.userWelcome('Faisal'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.myProfileSales,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'SAR 800,000.00',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                color: Color(0xfff7f7f7),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      // 统计信息卡片
                      _buildStatCard(
                        colors: const [Color(0xFFFFA726), Color(0xFFff5c3a)],
                        value: '87',
                        label: l10n.myProfileBrandBank,
                        textColor: Colors.white,
                      ),
                      const SizedBox(height: 8),
                      _buildStatCard(
                        colors: const [Color(0xFFc270f0), Color(0xFFd96ce2)],
                        value: '40',
                        label: l10n.myProfileBranches,
                        textColor: Colors.white,
                      ),
                      const SizedBox(height: 8),
                      _buildStatCard(
                        colors: const [Color(0xFF26d4ef), Color(0xFF00d0f1)],
                        value: '120',
                        label: l10n.myProfileRedeemed,
                        textColor: Colors.white,
                      ),
                      const SizedBox(height: 16),
                      // 底部功能按钮 - 使用ListView实现更好的横向滚动
                      SizedBox(
                        height: 120, // 设置固定高度
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            _buildBottomButton(
                              icon: Icons.card_giftcard,
                              value: '24',
                              label: l10n.myProfileReceived,
                            ),
                            const SizedBox(width: 12), // 按钮间距
                            _buildBottomButton(
                              icon: Icons.credit_card,
                              value: '20',
                              label: l10n.myProfileSent,
                            ),
                            const SizedBox(width: 12), // 按钮间距
                            _buildBottomButton(
                              icon: Icons.people,
                              value: '120',
                              label: l10n.myProfileFriends,
                            ),
                            const SizedBox(width: 12), // 按钮间距
                            _buildBottomButton(
                              icon: Icons.settings,
                              value: '15',
                              label: l10n.settings,
                            ),
                            const SizedBox(width: 12), // 按钮间距
                            _buildBottomButton(
                              icon: Icons.history,
                              value: '45',
                              label: l10n.myProfileHistory,
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        height: 120,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatCard({
    required List<Color> colors,
    required String value,
    required String label,
    required Color textColor,
  }) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            textAlign: TextAlign.left,
            style: TextStyle(
              color: textColor,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              color: textColor,
              fontSize: 18,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomButton({
    required IconData icon,
    required String value,
    required String label,
  }) {
    return Container(
      width: 100,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        // boxShadow: [
        //   BoxShadow(
        //     color: Color(0xffa9b7bd),
        //     blurRadius: 4,
        //     offset: const Offset(10, 10),
        //   ),
        // ],
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: const Color(0xFF6A1B9A), size: 28),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: Colors.grey,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
