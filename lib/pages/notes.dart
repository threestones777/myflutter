import 'package:flutter/material.dart';
import 'dart:convert';

class NotesPage extends StatefulWidget {
  const NotesPage({Key? key}) : super(key: key);

  // 修改方法以支持数组和对象两种格式
  Future<dynamic> loadJsonData(BuildContext context, String path) async {
    try {
      final String jsonString =
          await DefaultAssetBundle.of(context).loadString(path);
      return jsonDecode(jsonString);
    } catch (e) {
      throw Exception('Failed to load JSON from $path: $e');
    }
  }

  @override
  _NotesPageState createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  List<dynamic> _notes = [];
  bool _isLoading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _loadNotes();
  }

  Future<void> _loadNotes() async {
    try {
      final data = await widget.loadJsonData(context, 'assets/json/notes.json');

      // 处理两种可能的 JSON 格式
      if (data is List<dynamic>) {
        // 如果是数组格式: [{}, {}, ...]
        setState(() {
          _notes = data;
          _isLoading = false;
        });
      } else if (data is Map<String, dynamic> && data.containsKey('notes')) {
        // 如果是对象格式: {"notes": [{}, {}, ...]}
        setState(() {
          _notes = data['notes'] ?? [];
          _isLoading = false;
        });
      } else {
        setState(() {
          _error = '无效的 JSON 格式';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = '加载失败: $e';
        _isLoading = false;
      });
    }
  }

  // 其他方法保持不变...
  Color _getColorFromHex(String hexColor) {
    hexColor = hexColor.replaceAll("#", "");
    if (hexColor.length == 6) {
      hexColor = "FF$hexColor";
    }
    return Color(int.parse(hexColor, radix: 16));
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: _buildContent(),
          )
        ],
      ),
    );
  }

  Widget _buildContent() {
    if (_isLoading) {
      return Center(child: CircularProgressIndicator());
    }

    if (_error.isNotEmpty) {
      return Center(child: Text(_error, style: TextStyle(color: Colors.red)));
    }

    if (_notes.isEmpty) {
      return Center(child: Text('没有找到笔记'));
    }

    return Wrap(
      spacing: 16.0,
      runSpacing: 16.0,
      alignment: WrapAlignment.spaceBetween,
      children: _notes.map((note) {
        return _buildNoteButton(note);
      }).toList(),
    );
  }

  Widget _buildNoteButton(dynamic note) {
    // 确保 note 是 Map 类型
    if (note is! Map<String, dynamic>) {
      return Container();
    }

    final String title = note['title'] ?? '无标题';
    final String url = note['url'] ?? '';
    final String colorHex = note['color'] ?? '#4285F4';
    final Color color = _getColorFromHex(colorHex);

    return InkWell(
      onTap: () {
        if (url.isNotEmpty) {
          Navigator.pushNamed(
            context,
            '/html',
            arguments: {
              'title': title,
              'url': url,
            },
          );
        }
      },
      child: Container(
        width: (MediaQuery.of(context).size.width - 48) / 2,
        height: 60.0,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12.0),
          boxShadow: [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 6.0,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Center(
          child: Text(
            title,
            style: TextStyle(
              color: Colors.white,
              fontSize: 16.0,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
