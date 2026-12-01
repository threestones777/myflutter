import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dio/dio.dart';
import 'package:url_launcher/url_launcher.dart';

class ListPage extends StatefulWidget {
  @override
  State<ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<ListPage> {
  final Dio _dio = Dio();
  bool _isLoading = false;
  List _data = [];
  String _error = '';
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = 'threestones'; // 默认搜索词
  String _total = ""; // 新增：总记录数

  @override
  void initState() {
    super.initState();
    // 设置输入框的初始值为默认搜索词
    _searchController.text = _searchQuery;
    _loadData();

    // 监听输入框变化，用于控制清除按钮的显示
    _searchController.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final response = await _dio.get(
          'https://api.github.com/search/users?q=$_searchQuery&per_page=100');
      setState(() {
        _data = response.data['items'];
        _total = response.data['total_count']?.toString() ?? "0"; // 获取总记录数
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _performSearch() {
    final query = _searchController.text.trim();
    if (query.isEmpty) {
      // 显示提示弹窗
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(AppLocalizations.of(context).searchNotice),
          content: Text(AppLocalizations.of(context).searchEnterQuery),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(MaterialLocalizations.of(context).okButtonLabel),
            ),
          ],
        ),
      );
      return;
    }

    setState(() {
      _searchQuery = query;
    });
    _loadData();
  }

  void _clearSearch() {
    _searchController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.searchTitle),
      ),
      body: Column(
        children: [
          // 搜索框
          Padding(
            padding: EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: l10n.githubSearchHint,
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(horizontal: 12),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: Icon(Icons.clear, size: 20),
                              onPressed: _clearSearch,
                            )
                          : null,
                    ),
                    onSubmitted: (value) => _performSearch(),
                  ),
                ),
                SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _performSearch,
                  child: Text(l10n.searchButton),
                ),
              ],
            ),
          ),
          // 总计信息 - 左对齐
          if (_data.isNotEmpty && !_isLoading)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  l10n.searchTotal(_total),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.blue,
                  ),
                ),
              ),
            ),
          SizedBox(height: 8),
          Expanded(
            child: _buildBody(),
          ),
        ],
      ),
      // floatingActionButton: FloatingActionButton(
      //   child: Icon(Icons.refresh),
      //   onPressed: _loadData,
      // ),
    );
  }

  Widget _buildBody() {
    final l10n = AppLocalizations.of(context);
    if (_isLoading) {
      return Center(child: CircularProgressIndicator());
    }

    if (_error.isNotEmpty) {
      return Center(child: Text(l10n.searchLoadFailed(_error)));
    }

    if (_data.isEmpty) {
      return Center(
          child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.no_accounts,
            color: Colors.redAccent,
            size: 64,
          ),
          SizedBox(
            height: 20,
          ),
          Text(l10n.searchNoUsers),
        ],
      ));
    }

    return SingleChildScrollView(
      padding: EdgeInsets.all(12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 12.0, // 水平间距
                  runSpacing: 16.0, // 垂直间距
                  alignment: WrapAlignment.spaceBetween, // 两端对齐
                  children: _data.map((item) {
                    return FractionallySizedBox(
                      widthFactor: 0.3, // 约1/3宽度，留一些间距
                      child: _buildUserCard(item),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildUserCard(Map<String, dynamic> item) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: EdgeInsets.all(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            // 头像
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    fullscreenDialog: true,
                    builder: (context) => Scaffold(
                      appBar: AppBar(
                        backgroundColor: Color(0xFF1c3c31),
                        leading: Builder(builder: (context) {
                          return IconButton(
                            icon: Icon(Icons.reply_all,
                                color: Colors.white), //自定义图标
                            onPressed: () {
                              Navigator.pop(context); //返回
                            },
                          );
                        }),
                        title: Text(
                          item['login'],
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                      body: Center(
                        child: Container(
                          width: 250,
                          height: 250,
                          decoration: BoxDecoration(
                            color: Colors.lightBlue,
                            borderRadius: BorderRadius.circular(70),
                            image: DecorationImage(
                              image: NetworkImage(item['avatar_url']),
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
              child: CircleAvatar(
                radius: 30,
                backgroundImage: NetworkImage(item['avatar_url']),
                backgroundColor: Colors.grey[300],
              ),
            ),

            SizedBox(height: 8),

            // 用户名
            Text(
              item['login'],
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),

            SizedBox(height: 4),

            // ID
            Text(
              '${item['id']}',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[600],
              ),
            ),

            SizedBox(height: 8),

            // 去看看按钮
            ElevatedButton(
              onPressed: () async {
                var url = item['html_url'];
                try {
                  if (await canLaunchUrl(Uri.parse(url))) {
                    await launchUrl(
                      Uri.parse(url),
                      mode: LaunchMode.externalApplication,
                    );
                  } else if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(AppLocalizations.of(context).searchLinkUnavailable)),
                    );
                  }
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(AppLocalizations.of(context).searchLinkError(e.toString()))),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Color(0xff437371),
                foregroundColor: Color(0xffc4f8e7),
                minimumSize: Size(double.infinity, 36),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              child: Icon(
                Icons.visibility,
                size: 24,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
