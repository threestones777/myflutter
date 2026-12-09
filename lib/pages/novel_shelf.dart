import 'package:intaroado/l10n/app_localizations.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../services/novel_service.dart';
import 'novel_reader.dart';

/// 「我的小说」书架，只展示用户导入的 txt 文件。
class NovelShelfPage extends StatefulWidget {
  const NovelShelfPage({super.key});

  @override
  State<NovelShelfPage> createState() => _NovelShelfPageState();
}

class _NovelShelfPageState extends State<NovelShelfPage> {
  static const _coverColors = [
    Color(0xFF2E5E4E),
    Color(0xFF8C5A3B),
    Color(0xFF3F5671),
    Color(0xFF6B4E71),
  ];

  List<NovelBook> _books = const [];
  Map<String, NovelProgress?> _progress = const {};
  bool _loading = true;
  bool _importing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadBooks();
  }

  Future<void> _loadBooks() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final books = await NovelService.listBooks();
      final progress = <String, NovelProgress?>{};
      for (final book in books) {
        progress[book.id] = await NovelService.loadProgress(book.id);
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _books = books;
        _progress = progress;
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _error = '$error';
      });
    }
  }

  Future<void> _refreshProgress() async {
    final progress = <String, NovelProgress?>{};
    for (final book in _books) {
      progress[book.id] = await NovelService.loadProgress(book.id);
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _progress = progress;
    });
  }

  Future<void> _importBooks() async {
    if (_importing) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() {
      _importing = true;
    });
    try {
      final files = await FilePicker.pickFiles(
        dialogTitle: l10n.novelImport,
        type: FileType.custom,
        allowedExtensions: const ['txt'],
      );
      if (!mounted) {
        return;
      }
      var imported = 0;
      for (final file in files) {
        await NovelService.importBook(
          bytes: await file.readAsBytes(),
          fileName: file.name,
        );
        imported++;
      }
      if (imported == 0) {
        return;
      }
      await _loadBooks();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.novelImportSuccess(imported))),
      );
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.novelImportFailed('$error'))),
      );
    } finally {
      if (mounted) {
        setState(() {
          _importing = false;
        });
      }
    }
  }

  Future<void> _openBook(NovelBook book) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NovelReaderPage(book: book),
      ),
    );
    if (mounted) {
      _refreshProgress();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 40, color: Colors.grey.shade500),
              const SizedBox(height: 12),
              Text(
                l10n.novelLoadFailed(_error!),
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _loadBooks,
                child: Text(l10n.novelRetry),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadBooks,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          _buildHeader(l10n),
          const SizedBox(height: 18),
          if (_books.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 80),
              child: Column(
                children: [
                  Icon(
                    Icons.menu_book_outlined,
                    size: 44,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.novelShelfEmpty,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                ],
              ),
            )
          else
            ..._books.map(
              (book) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _buildBookCard(book, l10n),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHeader(AppLocalizations l10n) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          colors: [Color(0xFF1C3C31), Color(0xFF2E5E4E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.auto_stories, color: Color(0xFFC4F8E7), size: 36),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.myNovels,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'txt · ${_books.length}',
                  style: const TextStyle(
                    color: Color(0xFFC4F8E7),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          if (!kIsWeb)
            IconButton(
              tooltip: l10n.novelImport,
              onPressed: _importing ? null : _importBooks,
              icon: _importing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFFC4F8E7),
                      ),
                    )
                  : const Icon(
                      Icons.add_circle_outline,
                      color: Color(0xFFC4F8E7),
                      size: 26,
                    ),
            ),
        ],
      ),
    );
  }

  Widget _buildBookCard(NovelBook book, AppLocalizations l10n) {
    final progress = _progress[book.id];
    final hasProgress = progress != null && progress.percent > 0;
    final coverColor =
        _coverColors[book.title.hashCode.abs() % _coverColors.length];

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openBook(book),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFEDEDED)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0F000000),
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 58,
                height: 80,
                decoration: BoxDecoration(
                  color: coverColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.menu_book,
                  color: Colors.white,
                  size: 28,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      book.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF222222),
                      ),
                    ),
                    if (book.author.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        book.author,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      hasProgress
                          ? l10n.novelContinueReading(progress.percent.round())
                          : l10n.novelStartReading,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF2E5E4E),
                      ),
                    ),
                    if (hasProgress && progress.chapterTitle.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          progress.chapterTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Color(0xFFBDBDBD)),
            ],
          ),
        ),
      ),
    );
  }
}
