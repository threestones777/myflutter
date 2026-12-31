import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:intaroado/l10n/app_localizations.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart'
    show ValueListenable, ValueNotifier, kIsWeb;
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';
import '../services/book_format.dart';
import '../services/novel_service.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass.dart';
import '../widgets/reader_settings.dart';
import 'novel_reader.dart';
import 'pdf_reader.dart';

/// 「小说」书架，展示用户导入的本地书籍。
class NovelShelfPage extends StatefulWidget {
  const NovelShelfPage({super.key});

  @override
  State<NovelShelfPage> createState() => NovelShelfPageState();
}

class NovelShelfPageState extends State<NovelShelfPage> {
  final TextEditingController _searchController = TextEditingController();
  List<NovelBook> _books = const [];
  Map<String, NovelProgress?> _progress = const {};
  bool _loading = true;
  bool _importing = false;
  bool _openingBook = false;
  bool _closingBook = false;
  OverlayEntry? _bookOverlay;
  OverlayEntry? _bookCloseOverlay;
  Completer<void>? _bookOpenCompleter;
  Completer<void>? _bookCloseCompleter;
  String? _error;
  NovelBook? _pendingDeleteBook;
  String _query = '';
  String? _lastReadBookId;
  List<String> _replacedReadIds = const [];

  @override
  void initState() {
    super.initState();
    _loadBooks();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _bookOverlay?.remove();
    _bookOverlay = null;
    final completer = _bookOpenCompleter;
    _bookOpenCompleter = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
    _bookCloseOverlay?.remove();
    _bookCloseOverlay = null;
    final closeCompleter = _bookCloseCompleter;
    _bookCloseCompleter = null;
    if (closeCompleter != null && !closeCompleter.isCompleted) {
      closeCompleter.complete();
    }
    super.dispose();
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
      final lastReadId = await NovelService.loadLastReadBookId();
      final replacedIds = await NovelService.loadReplacedReadBookIds();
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
        _lastReadBookId = lastReadId;
        _replacedReadIds = replacedIds;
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
    final lastReadId = await NovelService.loadLastReadBookId();
    final replacedIds = await NovelService.loadReplacedReadBookIds();
    final progress = <String, NovelProgress?>{};
    for (final book in _books) {
      progress[book.id] = await NovelService.loadProgress(book.id);
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _progress = progress;
      _lastReadBookId = lastReadId;
      _replacedReadIds = replacedIds;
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
        allowedExtensions: BookFormat.extensions,
      );
      if (!mounted) {
        return;
      }
      if (files.isEmpty) return;
      var imported = 0;
      Object? failure;
      for (final file in files) {
        try {
          await NovelService.importStream(file.readAsByteStream(), file.name);
          imported++;
        } on Object catch (error) {
          failure = error;
        }
      }
      if (!mounted) return;
      if (imported == 0) {
        AppToast.show(
          context,
          failure is FormatException
              ? l10n.novelInvalidFile
              : l10n.novelImportFailed('$failure'),
        );
        return;
      }
      await _loadBooks();
      if (!mounted) return;
      final failed = files.length - imported;
      AppToast.show(
        context,
        failed == 0
            ? l10n.novelImportSuccess(imported)
            : l10n.novelImportPartial(imported, failed),
      );
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      AppToast.show(context, l10n.novelImportFailed('$error'));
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
    setState(() {
      _pendingDeleteBook = book;
    });
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.novelDelete),
        content: Text(l10n.novelDeleteConfirm(_cleanTitle(book.title))),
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
        AppToast.show(context, l10n.novelDeleteFailed(deleteError));
        return;
      }
      await _loadBooks();
      if (!mounted) {
        return;
      }
      AppToast.show(context, l10n.novelDeleteSuccess);
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      AppToast.show(context, l10n.novelDeleteFailed('$error'));
    }
  }

  Future<void> _openBook(NovelBook book) async {
    if (_openingBook) return;
    _openingBook = true;
    final l10n = AppLocalizations.of(context);
    final colors = _NovelColors.of(context);
    final navigator = Navigator.of(context);
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final progress = _progress[book.id];
    final hasProgress = progress != null && progress.percent > 0;
    final percent = (progress?.percent ?? 0).clamp(0, 100).round();
    final title = _cleanTitle(book.title);
    final author = book.author.trim().isEmpty
        ? l10n.novelUnknownAuthor
        : book.author.trim();
    final progressLabel = hasProgress
        ? l10n.novelReadPercent(percent)
        : l10n.novelNotStarted;

    if (overlay == null) {
      try {
        await _pushReader(navigator, book);
      } finally {
        _openingBook = false;
      }
      if (mounted) {
        _refreshProgress();
      }
      return;
    }

    ReaderSettings readerSettings;
    try {
      readerSettings = await ReaderSettings.load();
    } catch (_) {
      readerSettings = const ReaderSettings();
    }
    if (!mounted) {
      _openingBook = false;
      return;
    }

    final completer = Completer<void>();
    _bookOpenCompleter = completer;
    final ready = ValueNotifier<bool>(false);
    var readyDisposed = false;
    void markReady() {
      if (!readyDisposed) {
        ready.value = true;
      }
    }

    var readerFuture = Future<void>.value();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _BookOpenOverlay(
        title: title,
        author: author,
        chapterTitle: progress?.chapterTitle.trim() ?? '',
        progressLabel: progressLabel,
        percent: percent,
        accent: colors.accent,
        theme: _coverThemeFor(book),
        pageTheme: readerSettings.theme,
        ready: ready,
        onOpened: () {
          if (!mounted) return;
          readerFuture = _pushReader(
            navigator,
            book,
            pageTheme: readerSettings.theme,
            onReady: markReady,
          );
        },
        onFinished: () {
          if (_bookOverlay == entry) {
            _bookOverlay = null;
            entry.remove();
          }
          if (!completer.isCompleted) {
            completer.complete();
          }
        },
      ),
    );
    _bookOverlay = entry;
    overlay.insert(entry);
    try {
      await completer.future;
      await readerFuture;
    } finally {
      if (_bookOverlay == entry) {
        _bookOverlay = null;
        entry.remove();
      }
      if (_bookOpenCompleter == completer) {
        _bookOpenCompleter = null;
      }
      readyDisposed = true;
      ready.dispose();
      _openingBook = false;
    }
    if (mounted) {
      _refreshProgress();
    }
  }

  Future<void> _pushReader(
    NavigatorState navigator,
    NovelBook book, {
    ReaderTheme? pageTheme,
    VoidCallback? onReady,
  }) {
    final onExit = pageTheme == null
        ? null
        : () => _closeReading(navigator, book, pageTheme);
    return navigator.push<void>(
      PageRouteBuilder<void>(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, _, _) => book.format == BookFormat.pdf
            ? PdfReaderPage(book: book, onExit: onExit, onReady: onReady)
            : NovelReaderPage(book: book, onExit: onExit, onReady: onReady),
        transitionsBuilder: (_, _, _, child) => child,
      ),
    );
  }

  /// 退出阅读时反向播放：内页从全屏缩回、书封合拢，再露出书架。
  Future<void> _closeReading(
    NavigatorState navigator,
    NovelBook book,
    ReaderTheme pageTheme,
  ) async {
    if (_closingBook) return;
    _closingBook = true;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null || !mounted) {
      _closingBook = false;
      if (navigator.canPop()) {
        navigator.pop();
      }
      return;
    }
    final l10n = AppLocalizations.of(context);
    final colors = _NovelColors.of(context);
    final progress = _progress[book.id];
    final hasProgress = progress != null && progress.percent > 0;
    final percent = (progress?.percent ?? 0).clamp(0, 100).round();
    final title = _cleanTitle(book.title);
    final author = book.author.trim().isEmpty
        ? l10n.novelUnknownAuthor
        : book.author.trim();
    final progressLabel = hasProgress
        ? l10n.novelReadPercent(percent)
        : l10n.novelNotStarted;
    final completer = Completer<void>();
    _bookCloseCompleter = completer;
    final exited = ValueNotifier<bool>(false);
    var exitedDisposed = false;
    void markExited() {
      if (!exitedDisposed) {
        exited.value = true;
      }
    }

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _BookCloseOverlay(
        title: title,
        author: author,
        chapterTitle: progress?.chapterTitle.trim() ?? '',
        progressLabel: progressLabel,
        percent: percent,
        accent: colors.accent,
        theme: _coverThemeFor(book),
        pageTheme: pageTheme,
        exited: exited,
        onCovered: () {
          if (navigator.canPop()) {
            navigator.pop();
          }
          markExited();
        },
        onFinished: () {
          if (_bookCloseOverlay == entry) {
            _bookCloseOverlay = null;
            entry.remove();
          }
          if (!completer.isCompleted) {
            completer.complete();
          }
        },
      ),
    );
    _bookCloseOverlay = entry;
    overlay.insert(entry);
    try {
      await completer.future;
    } finally {
      if (_bookCloseOverlay == entry) {
        _bookCloseOverlay = null;
        entry.remove();
      }
      if (_bookCloseCompleter == completer) {
        _bookCloseCompleter = null;
      }
      exitedDisposed = true;
      exited.dispose();
      _closingBook = false;
    }
  }

  bool get _searching => _query.trim().isNotEmpty;

  List<NovelBook> get _visibleBooks {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _books;
    return _books
        .where(
          (book) =>
              book.title.toLowerCase().contains(q) ||
              book.author.toLowerCase().contains(q),
        )
        .toList();
  }

  NovelBook? _featuredBook(List<NovelBook> books) {
    if (books.isEmpty) return null;
    final lastReadId = _lastReadBookId;
    if (lastReadId != null) {
      for (final book in books) {
        if (book.id == lastReadId) return book;
      }
    }
    // 兼容旧数据：没有最近阅读记录时，选进度最多的书；都没进度则选第一本。
    NovelBook? furthest;
    var maxPercent = 0.0;
    for (final book in books) {
      final percent = _progress[book.id]?.percent ?? 0;
      if (percent > maxPercent) {
        maxPercent = percent;
        furthest = book;
      }
    }
    return furthest ?? books.first;
  }

  /// 被替换下来的当前阅读书排在最前，其余书保持原顺序。
  List<NovelBook> _shelfBooks(List<NovelBook> visible, NovelBook? featured) {
    final remaining = <String, NovelBook>{
      for (final book in visible)
        if (book.id != featured?.id) book.id: book,
    };
    final ordered = <NovelBook>[];
    final used = <String>{};
    for (final id in _replacedReadIds) {
      final book = remaining[id];
      if (book != null && used.add(id)) ordered.add(book);
    }
    for (final book in remaining.values) {
      if (used.add(book.id)) ordered.add(book);
    }
    return ordered;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = _NovelColors.of(context);
    return _loading
        ? Center(child: CircularProgressIndicator(color: colors.onBackdrop))
        : _error != null
        ? _buildError(l10n, colors)
        : _buildContent(l10n, colors);
  }

  Widget _buildError(AppLocalizations l10n, _NovelColors colors) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: GlassSurface(
            borderRadius: 22,
            blur: 16,
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline, size: 40, color: colors.ink3),
                const SizedBox(height: 12),
                Text(
                  l10n.novelLoadFailed(_error!),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colors.ink2),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _loadBooks,
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.brand,
                    foregroundColor: colors.onBrand,
                  ),
                  child: Text(l10n.novelRetry),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(AppLocalizations l10n, _NovelColors colors) {
    final visible = _visibleBooks;
    final featured = _searching ? null : _featuredBook(visible);
    final shelfBooks = _shelfBooks(visible, featured);

    return Column(
      children: [
        _buildTopBar(l10n, colors),
        Expanded(
          child: RefreshIndicator(
            color: colors.accent,
            onRefresh: _loadBooks,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                16,
                4,
                16,
                MediaQuery.paddingOf(context).bottom + 24,
              ),
              children: [
                if (featured != null) ...[
                  _buildHeroCard(featured, l10n, colors),
                  const SizedBox(height: 26),
                ],
                if (_books.isEmpty)
                  _buildEmptyShelf(l10n, colors)
                else if (visible.isEmpty)
                  _buildEmptySearch(l10n, colors)
                else
                  ..._buildShelfRows(shelfBooks, l10n, colors),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTopBar(AppLocalizations l10n, _NovelColors colors) {
    final palette = AppPalette.of(context);
    final hasQuery = _query.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [palette.heroStart, palette.heroEnd],
              ),
              boxShadow: [
                BoxShadow(
                  color: palette.main.withValues(alpha: 0.3),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(
              Icons.menu_book_rounded,
              color: palette.onMain,
              size: 19,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GlassSurface(
              borderRadius: 19,
              blur: 12,
              shadow: false,
              padding: const EdgeInsets.only(left: 14, right: 8),
              child: SizedBox(
                height: 38,
                child: Row(
                  children: [
                    Icon(Icons.search, size: 16, color: colors.ink3),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: (value) => setState(() => _query = value),
                        style: TextStyle(fontSize: 14, color: colors.ink),
                        cursorColor: colors.accent,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          hintText: l10n.novelSearchHint,
                          hintStyle: TextStyle(
                            fontSize: 14,
                            color: colors.ink3,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 10,
                          ),
                        ),
                      ),
                    ),
                    if (hasQuery)
                      GestureDetector(
                        onTap: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.close,
                            size: 15,
                            color: colors.ink3,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 2),
          PopupMenuButton<String>(
            tooltip: l10n.novelMoreActions,
            padding: EdgeInsets.zero,
            color: colors.surface,
            onSelected: (value) {
              if (value == 'import') {
                importBooks();
              } else {
                _loadBooks();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(value: 'import', child: Text(l10n.novelImport)),
              PopupMenuItem(value: 'refresh', child: Text(l10n.novelRefresh)),
            ],
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.glassFill,
                border: Border.all(color: palette.glassBorder),
              ),
              child: Icon(Icons.more_horiz, size: 20, color: palette.text),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyShelf(AppLocalizations l10n, _NovelColors colors) {
    return Padding(
      padding: const EdgeInsets.only(top: 44, bottom: 30),
      child: GlassSurface(
        borderRadius: 22,
        padding: const EdgeInsets.fromLTRB(20, 26, 20, 24),
        child: Column(
          children: [
            Icon(Icons.menu_book_outlined, size: 46, color: colors.ink3),
            const SizedBox(height: 12),
            Text(
              l10n.novelShelfEmpty,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: colors.ink2),
            ),
            const SizedBox(height: 22),
            SizedBox(width: 112, child: _buildAddTile(l10n, colors)),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptySearch(AppLocalizations l10n, _NovelColors colors) {
    return Padding(
      padding: const EdgeInsets.only(top: 44, bottom: 30),
      child: GlassSurface(
        borderRadius: 22,
        padding: const EdgeInsets.fromLTRB(20, 26, 20, 24),
        child: Column(
          children: [
            Text(
              l10n.novelSearchEmpty,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: colors.ink2,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.novelSearchEmptyHint,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: colors.ink3),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildShelfRows(
    List<NovelBook> books,
    AppLocalizations l10n,
    _NovelColors colors,
  ) {
    final items = <Widget>[
      for (final book in books) _buildBookTile(book, l10n),
      _buildAddTile(l10n, colors),
    ];
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += 3) {
      final end = i + 3 > items.length ? items.length : i + 3;
      rows.add(_buildShelfRow(items.sublist(i, end), colors));
    }
    return rows;
  }

  Widget _buildShelfRow(List<Widget> items, _NovelColors colors) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: -6,
            right: -6,
            top: 135,
            child: Container(
              height: 10,
              decoration: BoxDecoration(
                color: colors.glassFill,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: colors.glassBorder),
                boxShadow: [
                  BoxShadow(
                    color: colors.shadow,
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 12),
                Expanded(
                  child: i < items.length ? items[i] : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeroCard(
    NovelBook book,
    AppLocalizations l10n,
    _NovelColors colors,
  ) {
    final progress = _progress[book.id];
    final hasProgress = progress != null && progress.percent > 0;
    final percent = (progress?.percent ?? 0).clamp(0, 100).toDouble();
    final displayTitle = _cleanTitle(book.title);
    final author = book.author.trim();
    final chapterTitle = hasProgress ? progress.chapterTitle.trim() : '';
    return DismissibleNovelCard(
      deleteLabel: l10n.novelDelete,
      enabled: !kIsWeb && _pendingDeleteBook == null,
      onDelete: () => _confirmDelete(book),
      borderRadius: 18,
      child: GlassSurface(
        borderRadius: 18,
        child: InkWell(
          onTap: () => _openBook(book),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: 112,
                  height: 140,
                  child: BookCover(
                    title: displayTitle,
                    theme: _coverThemeFor(book),
                    showProgress: false,
                    showDetails: true,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: colors.ink,
                        ),
                      ),
                      if (author.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          author,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, color: colors.ink2),
                        ),
                      ],
                      if (chapterTitle.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          chapterTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, color: colors.ink2),
                        ),
                      ],
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: _ProgressBar(
                              percent: percent,
                              colors: colors,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${percent.round()}%',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: colors.pct,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBookTile(NovelBook book, AppLocalizations l10n) {
    final progress = _progress[book.id];
    final percent = (progress?.percent ?? 0).clamp(0, 100).round();
    final displayTitle = _cleanTitle(book.title);
    final author = book.author.trim();
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _openBook(book),
      child: SizedBox(
        height: 140,
        width: double.infinity,
        child: _PeelDeleteCover(
          deleteLabel: l10n.novelDelete,
          enabled: !kIsWeb && _pendingDeleteBook == null,
          onDelete: () => _confirmDelete(book),
          child: BookCover(
            title: displayTitle,
            author: author,
            theme: _coverThemeFor(book),
            progress: percent.toDouble(),
            showDetails: true,
          ),
        ),
      ),
    );
  }

  Widget _buildAddTile(AppLocalizations l10n, _NovelColors colors) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: importBooks,
      child: GlassSurface(
        borderRadius: 10,
        blur: 12,
        shadow: false,
        child: SizedBox(
          height: 140,
          width: double.infinity,
          child: CustomPaint(
            painter: _DashedBorderPainter(
              color: colors.glassBorder,
              radius: 10,
              strokeWidth: 1.5,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.add,
                    size: 26,
                    color: colors.onBackdrop.withValues(alpha: 0.62),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.novelAddBook,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: colors.onBackdrop.withValues(alpha: 0.86),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  CoverTheme _coverThemeFor(NovelBook book) {
    final index = _books.indexWhere((item) => item.id == book.id);
    final base = CoverTheme.forIndex(index);
    return CoverTheme(
      base.start,
      base.end,
      image: base.image,
      ink: book.cover == null ? base.ink : const Color(0xFF243D48),
      cover: book.cover,
      format: book.format,
    );
  }

  String _cleanTitle(String raw) {
    var title = raw.trim();
    const pairs = [
      ('《', '》'),
      ('【', '】'),
      ('「', '」'),
      ('『', '』'),
      ('(', ')'),
      ('（', '）'),
      ('[', ']'),
    ];
    for (final pair in pairs) {
      if (title.length > 2 &&
          title.startsWith(pair.$1) &&
          title.endsWith(pair.$2)) {
        title = title.substring(1, title.length - 1).trim();
        break;
      }
    }
    return title.isEmpty ? raw : title;
  }
}

class CoverTheme {
  const CoverTheme(
    this.start,
    this.end, {
    this.image,
    this.ink,
    this.cover,
    this.format,
  });

  final Uint8List? cover;
  final BookFormat? format;

  final Color start;
  final Color end;

  /// 书封背景图资源路径；为空时使用 start/end 渐变。
  final String? image;

  /// 背景图上的文字颜色；为空时使用白色。
  final Color? ink;

  Color get foreground => ink ?? Colors.white;

  /// 书架按顺序循环使用的四张书封背景图及其专属文字/翻页配色（4:5 竖图）。
  static const List<CoverTheme> images = [
    CoverTheme(
      Color(0xFFF2A65A),
      Color(0xFFDE7D30),
      image: 'assets/covers/cover_orange.jpg',
      ink: Color(0xFF7A3D0C),
    ),
    CoverTheme(
      Color(0xFFD96F61),
      Color(0xFFB93A2E),
      image: 'assets/covers/cover_red.jpg',
      ink: Color(0xFF841B15),
    ),
    CoverTheme(
      Color(0xFF7192CA),
      Color(0xFF2F559F),
      image: 'assets/covers/cover_blue.jpg',
      ink: Color(0xFF1C3B74),
    ),
    CoverTheme(
      Color(0xFFA5C18C),
      Color(0xFF5E8C4C),
      image: 'assets/covers/cover_green.jpg',
      ink: Color(0xFF335A2A),
    ),
  ];

  /// 按书籍在书架中的顺序依次取封面图，用完后循环。
  static CoverTheme forIndex(int index) {
    final safeIndex = index < 0 ? 0 : index;
    return images[safeIndex % images.length];
  }
}

/// 点击书籍后播放的“立体翻书 + 内页放大”过渡：
/// 书封绕左侧书脊翻开，露出内页，随后内页放大到全屏并交接到阅读器。
class _BookOpenOverlay extends StatefulWidget {
  const _BookOpenOverlay({
    required this.title,
    required this.author,
    required this.chapterTitle,
    required this.progressLabel,
    required this.percent,
    required this.accent,
    required this.theme,
    required this.pageTheme,
    required this.ready,
    required this.onOpened,
    required this.onFinished,
  });

  final String title;
  final String author;
  final String chapterTitle;
  final String progressLabel;
  final int percent;
  final Color accent;
  final CoverTheme theme;
  final ReaderTheme pageTheme;
  final ValueListenable<bool> ready;
  final VoidCallback onOpened;
  final VoidCallback onFinished;

  @override
  State<_BookOpenOverlay> createState() => _BookOpenOverlayState();
}

class _BookOpenOverlayState extends State<_BookOpenOverlay>
    with SingleTickerProviderStateMixin {
  static const double _openEnd = 0.40;
  static const double _pushPoint = 0.11;
  static const double _fadeStart = 0.84;
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1450),
  );
  bool _opened = false;
  bool _finished = false;
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_handleTick);
    _controller.addStatusListener(_handleStatus);
    widget.ready.addListener(_handleReady);
    if (widget.ready.value) {
      _finishEarly();
    } else {
      _controller.forward();
    }
  }

  void _handleTick() {
    if (!_opened && _controller.value >= _pushPoint) {
      _opened = true;
      widget.onOpened();
    }
  }

  void _handleReady() {
    if (widget.ready.value) {
      _finishEarly();
    }
  }

  /// 阅读器首屏已就绪：不再跑完整 1450ms，只做一次短淡出后交接。
  void _finishEarly() {
    if (_finishing || _finished) {
      return;
    }
    _finishing = true;
    _controller.animateTo(
      1,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
    );
  }

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_finished) {
      _finished = true;
      widget.onFinished();
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_handleTick);
    _controller.removeStatusListener(_handleStatus);
    widget.ready.removeListener(_handleReady);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pageTheme = widget.pageTheme;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        final openT = (t / _openEnd).clamp(0.0, 1.0);
        final curved = Curves.easeOutCubic.transform(openT);
        final zoomT = Curves.easeInOutCubic.transform(
          ((t - _openEnd) / (0.80 - _openEnd)).clamp(0.0, 1.0),
        );
        final fadeIn = Curves.easeOut.transform((t / 0.09).clamp(0.0, 1.0));
        final fadeOut =
            1.0 -
            Curves.easeIn.transform(
              ((t - _fadeStart) / (1 - _fadeStart)).clamp(0.0, 1.0),
            );
        final angle = curved * math.pi;
        final coverMatrix = Matrix4.identity()
          ..setEntry(3, 2, 0.0012)
          ..rotateY(angle);

        return Material(
          type: MaterialType.transparency,
          child: AbsorbPointer(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final screenWidth = constraints.maxWidth;
                final screenHeight = constraints.maxHeight;
                final width = math.min(screenWidth * 0.42, 204.0);
                final height = width * 1.42;
                final centerY = screenHeight / 2;
                final dim = Colors.black.withValues(alpha: 0.58 * fadeIn);
                final bgMix = Curves.easeInOut.transform(
                  (zoomT / 0.55).clamp(0.0, 1.0),
                );
                final backgroundColor = Color.lerp(
                  dim,
                  pageTheme.background,
                  bgMix,
                )!;
                final zoomMax = math.max(
                  screenWidth / width,
                  screenHeight / height,
                );
                final pageScale = 1 + (zoomMax - 1) * zoomT;
                final pageLeft =
                    screenWidth / 2 + width / 2 * (curved - 1 - zoomT);
                final spineRight =
                    screenWidth / 2 -
                    width / 2 +
                    width / 2 * curved -
                    width * 0.9 * zoomT;
                final coverOpacity = (1 - zoomT * 2).clamp(0.0, 1.0);

                return Opacity(
                  opacity: fadeOut,
                  child: ColoredBox(
                    color: backgroundColor,
                    child: Stack(
                      children: [
                        Positioned(
                          left: pageLeft,
                          top: centerY - height / 2,
                          child: Transform.scale(
                            scale: pageScale,
                            child: SizedBox(
                              width: width,
                              height: height,
                              child: _BookPagePreview(
                                title: widget.title,
                                author: widget.author,
                                chapterTitle: widget.chapterTitle,
                                progressLabel: widget.progressLabel,
                                percent: widget.percent,
                                accent: widget.accent,
                                theme: pageTheme,
                                angle: angle,
                                curved: curved,
                                zoomT: zoomT,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: spineRight,
                          top: centerY - height / 2,
                          child: Opacity(
                            opacity: coverOpacity,
                            child: SizedBox(
                              width: width,
                              height: height,
                              child: Transform(
                                alignment: Alignment.centerLeft,
                                transform: coverMatrix,
                                child: angle <= math.pi / 2
                                    ? BookCover(
                                        title: widget.title,
                                        theme: widget.theme,
                                        progress: widget.percent.toDouble(),
                                      )
                                    : _BookCoverBack(theme: widget.theme),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

/// 翻书过渡中显示的书页预览，正放（翻书）与倒放（合书）共用同一套布局。
class _BookPagePreview extends StatelessWidget {
  const _BookPagePreview({
    required this.title,
    required this.author,
    required this.chapterTitle,
    required this.progressLabel,
    required this.percent,
    required this.accent,
    required this.theme,
    required this.angle,
    required this.curved,
    required this.zoomT,
  });

  final String title;
  final String author;
  final String chapterTitle;
  final String progressLabel;
  final int percent;
  final Color accent;
  final ReaderTheme theme;
  final double angle;
  final double curved;
  final double zoomT;

  @override
  Widget build(BuildContext context) {
    final lift = math.sin(angle).abs();
    final secondary = Color.lerp(theme.text, theme.background, 0.28)!;
    final muted = Color.lerp(theme.text, theme.background, 0.45)!;
    final hairline = Color.lerp(theme.text, theme.background, 0.84)!;
    final track = Color.lerp(theme.text, theme.background, 0.86)!;
    final radius = BorderRadius.horizontal(
      left: Radius.circular(4 * (1 - zoomT)),
      right: Radius.circular(10 * (1 - zoomT)),
    );
    final spineAlpha = (0.08 + 0.24 * lift * (1 - curved * 0.35)) * (1 - zoomT);
    final contentOpacity = 1 - ((zoomT - 0.20) / 0.56).clamp(0.0, 1.0);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: theme.background,
        borderRadius: radius,
        border: Border.all(
          color: Color.lerp(
            theme.text,
            theme.background,
            0.72,
          )!.withValues(alpha: 0.55 * (1 - zoomT)),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22 * (1 - zoomT)),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Opacity(
            opacity: contentOpacity,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                math.max(16, title.length > 8 ? 18 : 20),
                22,
                16,
                18,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      height: 1.32,
                      color: theme.text,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: secondary),
                  ),
                  const SizedBox(height: 16),
                  Container(height: 1, color: hairline),
                  const SizedBox(height: 14),
                  if (chapterTitle.isNotEmpty) ...[
                    Text(
                      chapterTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.45,
                        color: secondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  const Spacer(),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: Container(
                      height: 5,
                      color: track,
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: (percent / 100).clamp(0.0, 1.0),
                        child: ColoredBox(color: accent),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    progressLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  stops: const [0.0, 0.35, 1.0],
                  colors: [
                    Colors.black.withValues(alpha: spineAlpha),
                    Colors.black.withValues(alpha: 0.02 * (1 - zoomT)),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 退出阅读时播放的“缩回 + 合书”反向过渡，先在遮罩内弹出阅读器再露出书架。
class _BookCloseOverlay extends StatefulWidget {
  const _BookCloseOverlay({
    required this.title,
    required this.author,
    required this.chapterTitle,
    required this.progressLabel,
    required this.percent,
    required this.accent,
    required this.theme,
    required this.pageTheme,
    required this.exited,
    required this.onCovered,
    required this.onFinished,
  });

  final String title;
  final String author;
  final String chapterTitle;
  final String progressLabel;
  final int percent;
  final Color accent;
  final CoverTheme theme;
  final ReaderTheme pageTheme;
  final ValueListenable<bool> exited;
  final VoidCallback onCovered;
  final VoidCallback onFinished;

  @override
  State<_BookCloseOverlay> createState() => _BookCloseOverlayState();
}

class _BookCloseOverlayState extends State<_BookCloseOverlay>
    with SingleTickerProviderStateMixin {
  static const double _coverPoint = 0.16;
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );
  bool _covered = false;
  bool _finished = false;
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_handleTick);
    _controller.addStatusListener(_handleStatus);
    widget.exited.addListener(_handleExited);
    if (widget.exited.value) {
      _finishEarly();
    } else {
      _controller.forward();
    }
  }

  void _handleTick() {
    if (!_covered && _controller.value >= _coverPoint) {
      _covered = true;
      widget.onCovered();
    }
  }

  void _handleExited() {
    if (widget.exited.value) {
      _finishEarly();
    }
  }

  /// 阅读页已弹出：只补一段短淡出，不再把剩余合书动画跑完。
  void _finishEarly() {
    if (_finishing || _finished) {
      return;
    }
    _finishing = true;
    _controller.animateTo(
      1,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
    );
  }

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_finished) {
      _finished = true;
      widget.onFinished();
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_handleTick);
    _controller.removeStatusListener(_handleStatus);
    widget.exited.removeListener(_handleExited);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pageTheme = widget.pageTheme;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        final intro = Curves.easeOut.transform((t / 0.14).clamp(0.0, 1.0));
        final endFade =
            1.0 -
            Curves.easeInOut.transform(((t - 0.82) / 0.18).clamp(0.0, 1.0));
        final zoomOut = Curves.easeInOutCubic.transform(
          ((t - 0.12) / 0.38).clamp(0.0, 1.0),
        );
        final zoomT = 1 - zoomOut;
        final closeT = Curves.easeInOutCubic.transform(
          ((t - 0.48) / 0.32).clamp(0.0, 1.0),
        );
        final curved = 1 - closeT;
        final angle = curved * math.pi;
        final coverMatrix = Matrix4.identity()
          ..setEntry(3, 2, 0.0012)
          ..rotateY(angle);

        return Material(
          type: MaterialType.transparency,
          child: AbsorbPointer(
            child: Opacity(
              opacity: intro * endFade,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final screenWidth = constraints.maxWidth;
                  final screenHeight = constraints.maxHeight;
                  final width = math.min(screenWidth * 0.42, 204.0);
                  final height = width * 1.42;
                  final centerY = screenHeight / 2;
                  final pageBackground = pageTheme.background;
                  final dim = Colors.black.withValues(alpha: 0.58);
                  final bgMix =
                      1.0 -
                      Curves.easeInOut.transform(
                        (zoomOut / 0.55).clamp(0.0, 1.0),
                      );
                  final backgroundColor = Color.lerp(
                    dim,
                    pageBackground,
                    bgMix,
                  )!;
                  final zoomMax = math.max(
                    screenWidth / width,
                    screenHeight / height,
                  );
                  final pageScale = 1 + (zoomMax - 1) * zoomT;
                  final pageLeft =
                      screenWidth / 2 + width / 2 * (curved - 1 - zoomT);
                  final spineRight =
                      screenWidth / 2 -
                      width / 2 +
                      width / 2 * curved -
                      width * 0.9 * zoomT;
                  final coverOpacity = (1 - zoomT * 2).clamp(0.0, 1.0);

                  return ColoredBox(
                    color: backgroundColor,
                    child: Stack(
                      children: [
                        Positioned(
                          left: pageLeft,
                          top: centerY - height / 2,
                          child: Transform.scale(
                            scale: pageScale,
                            child: SizedBox(
                              width: width,
                              height: height,
                              child: _BookPagePreview(
                                title: widget.title,
                                author: widget.author,
                                chapterTitle: widget.chapterTitle,
                                progressLabel: widget.progressLabel,
                                percent: widget.percent,
                                accent: widget.accent,
                                theme: pageTheme,
                                angle: angle,
                                curved: curved,
                                zoomT: zoomT,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: spineRight,
                          top: centerY - height / 2,
                          child: Opacity(
                            opacity: coverOpacity,
                            child: SizedBox(
                              width: width,
                              height: height,
                              child: Transform(
                                alignment: Alignment.centerLeft,
                                transform: coverMatrix,
                                child: angle <= math.pi / 2
                                    ? BookCover(
                                        title: widget.title,
                                        theme: widget.theme,
                                        progress: widget.percent.toDouble(),
                                      )
                                    : _BookCoverBack(theme: widget.theme),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 翻过 90° 后看到的书封背面，保持对称以免镜像观感突兀。
class _BookCoverBack extends StatelessWidget {
  const _BookCoverBack({required this.theme});

  final CoverTheme theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [theme.end, theme.start],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.22),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Center(
        child: Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.12),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.28),
              width: 1.2,
            ),
          ),
        ),
      ),
    );
  }
}

class _NovelColors {
  const _NovelColors({
    required this.bg,
    required this.surface,
    required this.ink,
    required this.ink2,
    required this.ink3,
    required this.brand,
    required this.onBrand,
    required this.onBackdrop,
    required this.accent,
    required this.soft,
    required this.line,
    required this.cardBorder,
    required this.pct,
    required this.addCover,
    required this.addBorder,
    required this.addText,
    required this.shadow,
    required this.searchBorder,
    required this.track,
    required this.glassFill,
    required this.glassBorder,
  });

  final Color bg;
  final Color surface;
  final Color ink;
  final Color ink2;
  final Color ink3;
  final Color brand;
  final Color onBrand;
  final Color onBackdrop;
  final Color accent;
  final Color soft;
  final Color line;
  final Color cardBorder;
  final Color pct;
  final Color addCover;
  final Color addBorder;
  final Color addText;
  final Color shadow;
  final Color searchBorder;
  final Color track;
  final Color glassFill;
  final Color glassBorder;

  factory _NovelColors.of(BuildContext context) {
    final palette = AppPalette.of(context);
    return _NovelColors(
      bg: palette.bg,
      surface: palette.surface,
      ink: palette.text,
      ink2: palette.textSecondary,
      ink3: palette.mutedText,
      brand: palette.main,
      onBrand: palette.onMain,
      onBackdrop: palette.onBackdrop,
      accent: palette.accent,
      soft: palette.field,
      line: palette.hairline,
      cardBorder: palette.outline.withValues(alpha: 0.45),
      pct: palette.textSecondary,
      addCover: palette.field,
      addBorder: palette.outline.withValues(alpha: 0.6),
      addText: palette.mutedText,
      shadow: Colors.black.withValues(alpha: palette.isDark ? 0.28 : 0.09),
      searchBorder: palette.outline.withValues(alpha: 0.35),
      track: palette.outline.withValues(alpha: 0.45),
      glassFill: palette.glassFill,
      glassBorder: palette.glassBorder,
    );
  }
}

class BookCover extends StatelessWidget {
  const BookCover({
    required this.title,
    required this.theme,
    this.author = '',
    this.progress = 0,
    this.showProgress = true,
    this.showDetails = false,
  });

  final String title;
  final CoverTheme theme;
  final String author;

  /// 阅读进度（0-100），显示在封面右下角的分段圆环中。
  final double progress;
  final bool showProgress;
  final bool showDetails;

  @override
  Widget build(BuildContext context) {
    final foreground = theme.foreground;
    final percent = progress.clamp(0, 100).toDouble();
    final textShadow = theme.image == null
        ? [
            Shadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ]
        : null;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [theme.start, theme.end],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (theme.cover != null)
            Image.memory(
              theme.cover!,
              cacheWidth: 360,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              semanticLabel: title,
              errorBuilder: (_, _, _) =>
                  Center(child: Text(title, textAlign: TextAlign.center)),
            )
          else if (theme.image != null)
            Image.asset(
              theme.image!,
              fit: BoxFit.cover,
              alignment: Alignment.bottomCenter,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          if (theme.cover != null &&
              theme.format == BookFormat.pdf &&
              showProgress)
            Align(
              alignment: Alignment.bottomCenter,
              child: ColoredBox(
                color: const Color(0xF0243D48),
                child: SizedBox(
                  width: double.infinity,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 45),
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            )
          else if (theme.cover == null)
            Padding(
              // 内嵌书封保留原图，其他封面在格式与进度之间显示书名。
              padding: EdgeInsets.only(
                top: theme.format == null ? 0 : 22,
                bottom: showProgress ? 30 : 0,
              ),
              child: Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: theme.image != null ? 6 : 10,
                  ),
                  child: Container(
                    padding: theme.image != null
                        ? const EdgeInsets.symmetric(horizontal: 6, vertical: 7)
                        : EdgeInsets.zero,
                    decoration: theme.image != null
                        ? BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.72),
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                          )
                        : null,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (showDetails) ...[
                          Flexible(
                            child: Text(
                              title,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                height: 1.3,
                                color: foreground.withValues(alpha: 0.96),
                                shadows: textShadow,
                              ),
                            ),
                          ),
                          if (author.trim().isNotEmpty) ...[
                            const SizedBox(height: 5),
                            Text(
                              author.trim(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w500,
                                color: foreground.withValues(alpha: 0.78),
                              ),
                            ),
                          ],
                        ] else
                          Text(
                            _glyphFor(title),
                            style: TextStyle(
                              fontSize: 46,
                              fontWeight: FontWeight.w700,
                              height: 1,
                              color: foreground.withValues(alpha: 0.94),
                              shadows: textShadow,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (theme.format != null)
            Positioned(
              left: 5,
              top: 5,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xB324333A),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  child: Text(
                    theme.format!.name.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ),
            ),
          if (showProgress)
            Positioned(
              right: 5,
              bottom: 5,
              child: _SegmentRingProgress(
                percent: percent,
                color: foreground,
                background: theme.image != null
                    ? Colors.white.withValues(alpha: 0.8)
                    : Colors.black.withValues(alpha: 0.32),
                size: 40,
              ),
            ),
        ],
      ),
    );
  }
}

/// 书封右下角的 12 段式圆环进度（参考 DawnUI Segment Ring）。
class _SegmentRingProgress extends StatelessWidget {
  const _SegmentRingProgress({
    required this.percent,
    required this.color,
    required this.background,
    this.size = 40,
  });

  final double percent;
  final Color color;
  final Color background;
  final double size;

  @override
  Widget build(BuildContext context) {
    final value = percent.clamp(0, 100).toDouble();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: background),
      child: CustomPaint(
        painter: _SegmentRingPainter(percent: value, color: color),
        child: Center(
          child: Text(
            '${value.round()}%',
            style: TextStyle(
              fontSize: size * 0.24,
              fontWeight: FontWeight.w800,
              height: 1,
              color: color,
              fontFeatures: const [ui.FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

class _SegmentRingPainter extends CustomPainter {
  const _SegmentRingPainter({required this.percent, required this.color});

  final double percent;
  final Color color;

  static const int _segments = 12;

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height);
    final strokeWidth = side * 0.09;
    final radius = side * 0.38;
    final center = Offset(size.width / 2, size.height / 2);
    final rect = Rect.fromCircle(center: center, radius: radius);
    final lit = percent <= 0
        ? 0
        : (percent / 100 * _segments).round().clamp(1, _segments);
    final trackColor = color.withValues(alpha: 0.22);
    final litColor = color.withValues(alpha: 0.92);
    final segmentSweep = 7.6 * math.pi / 60;
    for (var i = 0; i < _segments; i++) {
      final startAngle = -math.pi / 2 + (i * 10 + 1.2) * math.pi / 60;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt
        ..color = i < lit ? litColor : trackColor;
      canvas.drawArc(rect, startAngle, segmentSweep, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SegmentRingPainter oldDelegate) =>
      oldDelegate.percent != percent || oldDelegate.color != color;
}

String _glyphFor(String title) {
  for (final rune in title.runes) {
    final char = String.fromCharCode(rune);
    if (!'《》【】「」『』()（）[]{}<>\'"“”‘’ \t\r\n·•-—_,，.。:：;；!！?？/\\'.contains(
      char,
    )) {
      return char.toUpperCase();
    }
  }
  return '书';
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.percent, required this.colors});

  final double percent;
  final _NovelColors colors;

  @override
  Widget build(BuildContext context) {
    final factor = (percent / 100).clamp(0.0, 1.0);
    return Container(
      height: 6,
      decoration: BoxDecoration(
        color: colors.track,
        borderRadius: BorderRadius.circular(3),
      ),
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: factor,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.accent,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({
    required this.color,
    required this.radius,
    required this.strokeWidth,
  });

  final Color color;
  final double radius;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final rrect = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(strokeWidth / 2),
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + 5), paint);
        distance += 10;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.radius != radius ||
      oldDelegate.strokeWidth != strokeWidth;
}

/// 书架书封：左滑时像贴纸一样从右下角揭开，露出下方的红色删除区。
class _PeelDeleteCover extends StatefulWidget {
  const _PeelDeleteCover({
    required this.child,
    required this.deleteLabel,
    required this.enabled,
    required this.onDelete,
  });

  final Widget child;
  final String deleteLabel;
  final bool enabled;
  final FutureOr<void> Function() onDelete;

  @override
  State<_PeelDeleteCover> createState() => _PeelDeleteCoverState();
}

class _PeelDeleteCoverState extends State<_PeelDeleteCover>
    with SingleTickerProviderStateMixin {
  late final AnimationController _peel = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  Size _size = const Size(112, 140);
  bool _handling = false;

  @override
  void dispose() {
    _peel.dispose();
    super.dispose();
  }

  void _animateTo(double target, {double velocity = 0}) {
    _peel.stop();
    final simulation = SpringSimulation(
      SpringDescription(mass: 1, stiffness: 260, damping: 22),
      _peel.value,
      target,
      velocity,
    );
    _peel.animateWith(simulation).orCancel.then<void>((_) {
      if (!mounted) return;
      _peel.value = target;
    }, onError: (Object _) {});
  }

  Future<void> _handleDelete() async {
    if (_handling) return;
    _handling = true;
    try {
      await Future.sync(widget.onDelete);
    } on Object {
      // 删除流程内部自行处理错误。
    } finally {
      _handling = false;
    }
    if (!mounted) return;
    // 取消删除时把书封重新贴回。
    _animateTo(0);
  }

  Future<void> _onTapRevealed() async {
    if (!widget.enabled || _handling) return;
    await _handleDelete();
  }

  void _onDragStart(DragStartDetails details) {
    _peel.stop();
    final current = _peel.value.clamp(0.0, 1.0).toDouble();
    if (current != _peel.value) {
      _peel.value = current;
    }
  }

  void _onDragUpdate(DragUpdateDetails details) {
    final span = math.max(96.0, _size.width);
    final delta = -(details.primaryDelta ?? 0) / span;
    _peel.value = (_peel.value + delta).clamp(0.0, 1.0).toDouble();
  }

  void _onDragEnd(DragEndDetails details) {
    final span = math.max(96.0, _size.width);
    final velocity = -(details.primaryVelocity ?? 0) / span;
    final fraction = _PeelGeometry.compute(_size, _peel.value).fraction;
    if (fraction > 0.45 || velocity > 1.5) {
      // 揭开后停住展示删除操作，由用户点击删除区再触发删除。
      _animateTo(1, velocity: math.max(0.0, velocity));
    } else {
      _animateTo(0, velocity: velocity);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 112.0;
        final height = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : 140.0;
        _size = Size(width, height);
        return AnimatedBuilder(
          animation: _peel,
          builder: (context, _) {
            final value = _peel.value.clamp(0.0, 1.0).toDouble();
            final revealed = value > 0.98;
            final geometry = value <= 0.001
                ? null
                : _PeelGeometry.compute(Size(width, height), value);
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.enabled && revealed ? _onTapRevealed : null,
              onHorizontalDragStart: widget.enabled ? _onDragStart : null,
              onHorizontalDragUpdate: widget.enabled ? _onDragUpdate : null,
              onHorizontalDragEnd: widget.enabled ? _onDragEnd : null,
              onHorizontalDragCancel: widget.enabled
                  ? () => _animateTo(0)
                  : null,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(
                      color: palette.solidDanger,
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.delete_outline,
                              color: Colors.white,
                              size: 26,
                            ),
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
                    if (geometry == null)
                      widget.child
                    else
                      Stack(
                        fit: StackFit.expand,
                        clipBehavior: Clip.none,
                        children: [
                          if (geometry.base.length >= 3)
                            ClipPath(
                              clipper: _PolygonClipper(geometry.base),
                              child: widget.child,
                            ),
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: _PeelFlapPainter(geometry),
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// Peel Reveal 的折角几何：折线是固定角与拖动“指针”连线的中垂线，翻起部分沿折线镜像。
class _PeelGeometry {
  const _PeelGeometry({
    required this.base,
    required this.flap,
    required this.crease,
    required this.foldCenter,
    required this.pointer,
    required this.fraction,
  });

  final List<Offset> base;
  final List<Offset> flap;
  final List<Offset> crease;
  final Offset foldCenter;
  final Offset pointer;
  final double fraction;

  static _PeelGeometry compute(Size size, double value) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) {
      return const _PeelGeometry(
        base: [],
        flap: [],
        crease: [],
        foldCenter: Offset.zero,
        pointer: Offset.zero,
        fraction: 0,
      );
    }
    final rect = [Offset.zero, Offset(w, 0), Offset(w, h), Offset(0, h)];
    final v = value.clamp(0.0, 1.0).toDouble();
    if (v <= 0.0001) {
      return _PeelGeometry(
        base: rect,
        flap: const [],
        crease: const [],
        foldCenter: Offset(w, h),
        pointer: Offset(w, h),
        fraction: 0,
      );
    }
    final corner = Offset(w, h);
    final pointer = Offset(w * (1 - 2 * v), h * (1 - 2 * v));
    final delta = corner - pointer;
    final length = delta.distance;
    if (length < 1e-4) {
      return _PeelGeometry(
        base: rect,
        flap: const [],
        crease: const [],
        foldCenter: corner,
        pointer: corner,
        fraction: 0,
      );
    }
    final normal = delta / length;
    final mid = (corner + pointer) / 2;
    final peel = _clipHalf(rect, mid, normal, 1);
    final base = _clipHalf(rect, mid, normal, -1);
    final flap = <Offset>[];
    for (final q in peel) {
      final d = 2 * ((q.dx - mid.dx) * normal.dx + (q.dy - mid.dy) * normal.dy);
      flap.add(Offset(q.dx - d * normal.dx, q.dy - d * normal.dy));
    }
    final crease = <Offset>[];
    for (final q in flap) {
      final d = (q.dx - mid.dx) * normal.dx + (q.dy - mid.dy) * normal.dy;
      if (d.abs() < 0.05) crease.add(q);
    }
    if (crease.length < 2) {
      for (final q in peel) {
        final d = (q.dx - mid.dx) * normal.dx + (q.dy - mid.dy) * normal.dy;
        if (d.abs() < 0.05) crease.add(q);
      }
    }
    return _PeelGeometry(
      base: base,
      flap: flap,
      crease: crease,
      foldCenter: mid,
      pointer: pointer,
      fraction: (_polygonArea(peel) / (w * h)).clamp(0.0, 1.0).toDouble(),
    );
  }

  static List<Offset> _clipHalf(
    List<Offset> poly,
    Offset mid,
    Offset normal,
    double keep,
  ) {
    double side(Offset q) =>
        keep * ((q.dx - mid.dx) * normal.dx + (q.dy - mid.dy) * normal.dy);
    final out = <Offset>[];
    for (var i = 0; i < poly.length; i++) {
      final a = poly[i];
      final b = poly[(i + 1) % poly.length];
      final sa = side(a);
      final sb = side(b);
      if (sa >= 0) out.add(a);
      if ((sa >= 0) != (sb >= 0)) {
        final t = sa / (sa - sb);
        out.add(Offset(a.dx + (b.dx - a.dx) * t, a.dy + (b.dy - a.dy) * t));
      }
    }
    return out;
  }

  static double _polygonArea(List<Offset> points) {
    if (points.length < 3) return 0;
    var sum = 0.0;
    for (var i = 0; i < points.length; i++) {
      final a = points[i];
      final b = points[(i + 1) % points.length];
      sum += a.dx * b.dy - b.dx * a.dy;
    }
    return sum.abs() / 2;
  }
}

class _PolygonClipper extends CustomClipper<Path> {
  const _PolygonClipper(this.points);

  final List<Offset> points;

  @override
  Path getClip(Size size) {
    final path = Path();
    if (points.length >= 3) {
      path.addPolygon(points, true);
    }
    return path;
  }

  @override
  bool shouldReclip(covariant _PolygonClipper oldClipper) => true;
}

class _PeelFlapPainter extends CustomPainter {
  const _PeelFlapPainter(this.geometry);

  final _PeelGeometry geometry;

  @override
  void paint(Canvas canvas, Size size) {
    if (geometry.flap.length < 3) return;
    final flapPath = Path()..addPolygon(geometry.flap, true);
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.5)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2.6);
    canvas.save();
    canvas.translate(2, 3);
    canvas.drawPath(flapPath, shadowPaint);
    canvas.restore();

    final gradient = ui.Gradient.linear(
      geometry.foldCenter,
      geometry.pointer,
      const [Color(0xFF9C9C9C), Color(0xFFF2F2F2), Color(0xFFD4D4D4)],
      const [0.0, 0.35, 1.0],
    );
    canvas.drawPath(flapPath, Paint()..shader = gradient);

    if (geometry.crease.length >= 2) {
      final creasePaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.75)
        ..strokeWidth = 0.8
        ..style = PaintingStyle.stroke;
      for (var i = 0; i + 1 < geometry.crease.length; i += 2) {
        canvas.drawLine(
          geometry.crease[i],
          geometry.crease[i + 1],
          creasePaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PeelFlapPainter oldDelegate) => true;
}

class DismissibleNovelCard extends StatefulWidget {
  const DismissibleNovelCard({
    required this.child,
    required this.deleteLabel,
    required this.enabled,
    required this.onDelete,
    this.borderRadius = 14,
    this.deleteHeight,
  });

  final Widget child;
  final String deleteLabel;
  final bool enabled;
  final VoidCallback onDelete;
  final double borderRadius;

  /// 删除操作区高度；为 null 时铺满整张卡片。
  final double? deleteHeight;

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
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: Stack(
        children: [
          Positioned(
            top: 0,
            right: 0,
            bottom: widget.deleteHeight == null ? 0 : null,
            height: widget.deleteHeight,
            child: SizedBox(
              width: _deleteWidth,
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, child) {
                  return Transform.translate(
                    offset: Offset(_deleteWidth * (1 - _controller.value), 0),
                    child: child,
                  );
                },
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
                  child: IgnorePointer(
                    ignoring: _controller.value > 0.01,
                    child: child,
                  ),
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
