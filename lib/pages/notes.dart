import 'dart:convert';

import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class NotesPage extends StatefulWidget {
  const NotesPage({super.key});

  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  AssetBundle? _bundle;
  late Future<dynamic> _notesData;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bundle = DefaultAssetBundle.of(context);
    if (bundle != _bundle) {
      _bundle = bundle;
      _notesData = bundle.loadString('assets/json/notes.json').then(jsonDecode);
    }
  }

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
            child: FutureBuilder<dynamic>(
              future: _notesData,
              builder: _buildContent,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(BuildContext context, AsyncSnapshot<dynamic> snapshot) {
    final l10n = AppLocalizations.of(context);
    if (snapshot.connectionState != ConnectionState.done) {
      return const Center(child: CircularProgressIndicator());
    }

    if (snapshot.hasError) {
      return Center(
        child: Text(
          l10n.noteLoadFailed(snapshot.error.toString()),
          style: const TextStyle(color: Colors.red),
        ),
      );
    }

    final data = snapshot.data;
    final notes = data is Map<String, dynamic> && data.containsKey('notes')
        ? data['notes'] ?? []
        : data;
    if (notes is! List<dynamic>) {
      return Center(
        child: Text(
          l10n.invalidNoteFormat,
          style: const TextStyle(color: Colors.red),
        ),
      );
    }

    if (notes.isEmpty) {
      return Center(child: Text(l10n.noNotesFound));
    }

    return Wrap(
      spacing: 16.0,
      runSpacing: 16.0,
      alignment: WrapAlignment.spaceBetween,
      children: notes.map((note) {
        return _buildNoteButton(note);
      }).toList(),
    );
  }

  Widget _buildNoteButton(dynamic note) {
    // 确保 note 是 Map 类型
    if (note is! Map<String, dynamic>) {
      return Container();
    }

    final translatedTitle = Localizations.localeOf(context).languageCode == 'en'
        ? note['titleEn']
        : null;
    final String title =
        translatedTitle ??
        note['title'] ??
        AppLocalizations.of(context).untitled;
    final String url = note['url'] ?? '';
    final String colorHex = note['color'] ?? '#4285F4';
    final Color color = _getColorFromHex(colorHex);

    return InkWell(
      onTap: () {
        if (url.isNotEmpty) {
          Navigator.pushNamed(
            context,
            '/html',
            arguments: {'title': title, 'url': url},
          );
        }
      },
      child: Container(
        width: (MediaQuery.of(context).size.width - 48) / 2,
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(horizontal: 4),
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
