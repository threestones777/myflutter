import 'package:intaroado/l10n/app_localizations.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';
import '../services/novel_service.dart';
import 'novel_reader.dart';

/// 「小说」书架，展示用户导入的 txt 文件。
class NovelShelfPage extends StatefulWidget {
  const NovelShelfPage({super.key});

  @override
  State<NovelShelfPage> createState() => NovelShelfPageState();
}

class NovelShelfPageState extends State<NovelShelfPage> {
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
  NovelBook? _pendingDeleteBook;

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

  Future<void> importBooks() async {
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.novelImportFailed('$error'))));
    } finally {
      if (mounted) {
        setState(() {
          _importing = false;
        });
      }
    }
  }

  Future<void> _confirmDelete(NovelBook book) async {
    if (_pendingDeleteBook != null) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _pendingDeleteBook = book;
    });
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.novelDelete),
        content: Text(l10n.novelDeleteConfirm(book.title)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.novelDelete),
          ),
        ],
      ),
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _pendingDeleteBook = null;
    });
    if (confirmed != true) {
      return;
    }
    try {
      final deleteError = await NovelService.deleteBook(book);
      if (deleteError != null) {
        if (!mounted) {
          return;
        }
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.novelDeleteFailed(deleteError))),
        );
        return;
      }
      await _loadBooks();
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(SnackBar(content: Text(l10n.novelDeleteSuccess)));
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.novelDeleteFailed('$error'))),
      );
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
    final palette = AppPalette.of(context);
    if (_loading) {
      return Center(child: CircularProgressIndicator(color: palette.accent));
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 40, color: palette.mutedText),
              const SizedBox(height: 12),
              Text(
                l10n.novelLoadFailed(_error!),
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.textSecondary),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _loadBooks,
                style: FilledButton.styleFrom(
                  backgroundColor: palette.main,
                  foregroundColor: palette.onMain,
                ),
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
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 104),
        children: [
          if (_books.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 80),
              child: Column(
                children: [
                  Icon(
                    Icons.menu_book_outlined,
                    size: 44,
                    color: palette.mutedText,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.novelShelfEmpty,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: palette.textSecondary),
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

  Widget _buildBookCard(NovelBook book, AppLocalizations l10n) {
    final progress = _progress[book.id];
    final hasProgress = progress != null && progress.percent > 0;
    final displayedProgress =
        progress ??
        const NovelProgress(
          chapter: 0,
          sentenceIndex: 0,
          wordIndex: 0,
          total: 0,
          chapterTitle: '',
          percent: 0,
        );
    final coverColor =
        _coverColors[book.title.hashCode.abs() % _coverColors.length];

    return DismissibleNovelCard(
      deleteLabel: l10n.novelDelete,
      enabled: !kIsWeb && _pendingDeleteBook == null,
      onDelete: () => _confirmDelete(book),
      child: _buildBookCardContent(
        book,
        l10n,
        displayedProgress,
        hasProgress,
        coverColor,
      ),
    );
  }

  Widget _buildBookCardContent(
    NovelBook book,
    AppLocalizations l10n,
    NovelProgress progress,
    bool hasProgress,
    Color coverColor,
  ) {
    final palette = AppPalette.of(context);
    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openBook(book),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: palette.outline.withValues(alpha: 0.65)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: palette.isDark ? 0.22 : 0.06,
                ),
                blurRadius: 10,
                offset: const Offset(0, 4),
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
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: palette.text,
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
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      hasProgress
                          ? l10n.novelContinueReading(progress.percent.round())
                          : l10n.novelStartReading,
                      style: TextStyle(fontSize: 12, color: palette.accent),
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
                            color: palette.mutedText,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: palette.mutedText),
            ],
          ),
        ),
      ),
    );
  }
}

class DismissibleNovelCard extends StatefulWidget {
  const DismissibleNovelCard({
    required this.child,
    required this.deleteLabel,
    required this.enabled,
    required this.onDelete,
  });

  final Widget child;
  final String deleteLabel;
  final bool enabled;
  final VoidCallback onDelete;

  @override
  State<DismissibleNovelCard> createState() => DismissibleNovelCardState();
}

class DismissibleNovelCardState extends State<DismissibleNovelCard>
    with SingleTickerProviderStateMixin {
  static const double _deleteWidth = 76;
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _close() {
    _controller.reverse();
  }

  void _handleDelete() {
    _close();
    widget.onDelete();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Stack(
        children: [
          Positioned.fill(
            child: Align(
              alignment: Alignment.centerRight,
              child: SizedBox(
                width: _deleteWidth,
                child: Material(
                  color: palette.solidDanger,
                  child: InkWell(
                    onTap: _handleDelete,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.delete_outline, color: Colors.white),
                        const SizedBox(height: 4),
                        Text(
                          widget.deleteLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              return Transform.translate(
                offset: Offset(-_deleteWidth * _controller.value, 0),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _controller.value > 0.01 ? _close : null,
                  onHorizontalDragStart: widget.enabled
                      ? (_) => _controller.stop()
                      : null,
                  onHorizontalDragUpdate: widget.enabled
                      ? (details) {
                          final delta = -details.primaryDelta! / _deleteWidth;
                          _controller.value = (_controller.value + delta).clamp(
                            0.0,
                            1.0,
                          );
                        }
                      : null,
                  onHorizontalDragEnd: widget.enabled
                      ? (details) {
                          final shouldOpen = _controller.value > 0.5;
                          if (shouldOpen) {
                            _controller.forward();
                          } else {
                            _close();
                          }
                        }
                      : null,
                  child: child,
                ),
              );
            },
            child: widget.child,
          ),
        ],
      ),
    );
  }
}
