import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'language_provider.dart';
import './carousel.dart';
import './hot_events.dart';
import './notes.dart';
import './image.dart';

class Index extends StatefulWidget {
  @override
  State<Index> createState() => _IndexState();
}

class _IndexState extends State<Index> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List tabs = ["笔记", "历史", "图片"];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: tabs.length, vsync: this);
    _tabController.addListener(() {
      setState(() {}); // Update the UI when tab changes
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final languageProvider = Provider.of<LanguageProvider>(context);

    return SingleChildScrollView(
      child: Column(
        children: <Widget>[
          // Header with logo, search, and favorite
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20.0, 10),
            child: Flex(
              direction: Axis.horizontal,
              children: <Widget>[
                Expanded(
                  flex: 1,
                  child: SizedBox(
                    height: 50.0,
                    child: Image.asset(
                      'assets/logo.jpg',
                      width: 45,
                      height: 45,
                    ),
                  ),
                ),
                Expanded(
                  flex: 4,
                  child: SizedBox(
                    height: 80.0,
                    child: SearchInput(),
                  ),
                ),
                Expanded(
                  flex: 1,
                  child: SizedBox(
                    height: 50.0,
                    child: Icon(Icons.favorite),
                  ),
                ),
              ],
            ),
          ),

          SizedBox(height: 20),

          // Carousel
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20.0, 10),
            child: CustomCarousel(),
          ),

          // Current language display
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text("当前语言: ${languageProvider.selectedLang}"),
          ),

          // Tab bar
          TabBar(
            // 选中 Tab 的文字颜色
            labelColor: Color(0xFF1c3c31),
            // 未选中 Tab 的文字颜色
            unselectedLabelColor: Color(0xFF000000),
            // 底部指示器颜色
            indicatorColor: Color(0xFF1c3c31),
            controller: _tabController,
            tabs: tabs.map((e) => Tab(text: e)).toList(),
          ),
          // Tab content - using IndexedStack to maintain state
          SizedBox(
            // height: 300, // 设置一个固定高度以确保内容可滚动
            child: IndexedStack(
              index: _tabController.index,
              children: [
                NotesPage(),
                Center(child: Text("历史内容")),
                // Center(child: Text("历史内容")),
                ImagePage(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
