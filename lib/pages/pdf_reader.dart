import 'dart:async';

import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/novel_service.dart';
import '../services/pdf_book.dart';
import '../widgets/reader_settings.dart';
import 'novel_reader.dart';

/// 默认按原版打开，只有用户切换到阅读模式才提取全文。
class PdfReaderPage extends StatefulWidget {
  const PdfReaderPage({
    super.key,
    required this.book,
    this.onReady,
    this.onExit,
  });

  final NovelBook book;
  final VoidCallback? onReady;
  final Future<void> Function()? onExit;

  @override
  State<PdfReaderPage> createState() => _PdfReaderPageState();
}

class _PdfReaderPageState extends State<PdfReaderPage> {
  static const _directionKey = 'novel_pdf_horizontal';
  String get _modeKey => 'novel_pdf_reflow_${widget.book.id}';

  final _controller = PdfViewerController();
  ReaderLifecycle? _lifecycle;
  late SharedPreferences _prefs;
  ReaderTheme _theme = readerThemes.first;
  bool? _reflow;
  bool _horizontal = true;
  bool _toolbar = true;
  bool _readyNotified = false;
  bool _switching = false;
  bool _exiting = false;
  Object? _error;
  int _initialPage = 1;
  int _page = 1;
  int _count = 0;
  int? _preview;
  Future<void>? _saving;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final settings = await ReaderSettings.load();
      final progress = await NovelService.loadProgress(widget.book.id);
      if (!mounted) return;
      setState(() {
        _theme = settings.theme;
        _horizontal =
            _prefs.getBool(_directionKey) ?? settings.pageTurnMode != 1;
        _reflow = _prefs.getBool(_modeKey) ?? false;
        _initialPage = (progress?.chapter ?? 0) + 1;
        _count = 0;
        _toolbar = true;
        _preview = null;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
      _notifyReady();
    }
  }

  void _notifyReady() {
    if (_readyNotified) return;
    _readyNotified = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onReady?.call();
    });
  }

  void _viewerReady(PdfDocument document, PdfViewerController controller) {
    if (!mounted || _reflow != false) return;
    _lifecycle ??= ReaderLifecycle(saveProgress: _trackPage);
    setState(() {
      _count = document.pages.length;
      _page = controller.pageNumber ?? _initialPage.clamp(1, _count);
    });
    unawaited(NovelService.saveLastReadBookId(widget.book.id));
    _notifyReady();
  }

  // 只在页码变化时写入，原版查看同一页不会冲掉重排模式的句子和字偏移。
  void _trackPage([int? number]) {
    if (!mounted || _count == 0 || _reflow != false || !_controller.isReady) {
      return;
    }
    final page = number ?? _controller.pageNumber;
    if (page == null || page == _page) return;
    setState(() => _page = page);
    _saving = NovelService.saveProgress(
      widget.book.id,
      chapter: page - 1,
      sentenceIndex: 0,
      wordIndex: 0,
      total: _count,
      chapterTitle: AppLocalizations.of(context).novelPdfPage(page),
      percent: (page - 1) / _count * 100,
    );
  }

  Future<void> _switchMode(bool reflow) async {
    if (_switching || _exiting) return;
    _switching = true;
    try {
      _trackPage();
      await _saving;
      if (!mounted) return;
      await _prefs.setBool(_modeKey, reflow);
      if (!mounted) return;
      if (reflow) {
        _lifecycle?.dispose();
        _lifecycle = null;
        setState(() => _reflow = true);
      } else {
        // 重排阅读器已将当前位置存成 PDF 页码，在新的原版视图中恢复。
        await _open();
      }
    } finally {
      _switching = false;
    }
  }

  Future<void> _exit() async {
    if (_exiting || _switching) return;
    _exiting = true;
    try {
      _trackPage();
      await _saving;
      if (!mounted) return;
      if (widget.onExit != null) {
        await widget.onExit!();
      } else {
        await Navigator.of(context).maybePop();
      }
    } finally {
      _exiting = false;
    }
  }

  Future<void> _catalog() async {
    if (!_controller.isReady) return;
    final entries = await pdfOutline(_controller.document);
    if (!mounted || !_controller.isReady) return;
    final l10n = AppLocalizations.of(context);
    final selected = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: _theme.background,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView.builder(
          itemCount: entries.isEmpty ? _count : entries.length,
          itemBuilder: (context, index) {
            final node = entries.isEmpty ? null : entries[index];
            final number = node?.dest?.pageNumber ?? index + 1;
            final label = l10n.novelPdfPage(number);
            return ListTile(
              title: Text(node?.title ?? label),
              trailing: node == null ? null : Text(label),
              selected: _page == number,
              textColor: _theme.text,
              selectedColor: _theme.accent,
              selectedTileColor: _theme.surface,
              onTap: () => Navigator.pop(context, index),
            );
          },
        ),
      ),
    );
    if (!mounted || selected == null || !_controller.isReady) return;
    if (entries.isEmpty) {
      await _controller.goToPage(pageNumber: selected + 1);
    } else {
      await _controller.goToDest(entries[selected].dest!);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_reflow == true && _error == null) {
      return NovelReaderPage(
        book: widget.book,
        onReady: _notifyReady,
        onExit: widget.onExit,
        onShowOriginal: () => _switchMode(false),
      );
    }
    final l10n = AppLocalizations.of(context);
    final loading = Center(
      child: CircularProgressIndicator(color: _theme.accent),
    );
    return PopScope(
      canPop: widget.onExit == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exit();
      },
      child: ReaderScaffold(
        theme: _theme,
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (_error != null)
              _failure(_error!, _open)
            else if (_reflow == null)
              loading
            else
              PdfViewer.file(
                widget.book.path,
                controller: _controller,
                initialPageNumber: _initialPage,
                params: PdfViewerParams(
                  backgroundColor: _theme.background,
                  layoutStrategy: _horizontal
                      ? const SequentialPagesLayout(
                          scrollDirection: Axis.horizontal,
                          fitMode: PdfFitMode.fit,
                        )
                      : const SequentialPagesLayout(fitMode: PdfFitMode.fill),
                  paging: _horizontal ? const PdfPaging() : null,
                  onViewerReady: _viewerReady,
                  onPageChanged: _trackPage,
                  onDocumentLoadFinished: (_, success) {
                    if (!success) _notifyReady();
                  },
                  loadingBannerBuilder: (_, _, _) => loading,
                  errorBannerBuilder: (_, error, _, ref) => _failure(
                    error,
                    () => ref.resolveListenable().load(forceReload: true),
                  ),
                  onGeneralTap: (_, _, details) {
                    if (details.type != PdfViewerGeneralTapType.tap) {
                      return false;
                    }
                    setState(() => _toolbar = !_toolbar);
                    return true;
                  },
                ),
              ),
            if (_toolbar) ...[
              Positioned(
                left: 0,
                top: 0,
                right: 0,
                child: Material(
                  color: _theme.background,
                  child: SafeArea(
                    bottom: false,
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: l10n.novelBack,
                          onPressed: _exit,
                          icon: Icon(Icons.arrow_back, color: _theme.text),
                        ),
                        Expanded(
                          child: Text(
                            widget.book.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: _theme.text, fontSize: 16),
                          ),
                        ),
                        if (_count > 0)
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: _theme.accent,
                            ),
                            icon: const Icon(Icons.subject),
                            label: Text(l10n.novelPdfReflow),
                            onPressed: () => _switchMode(true),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_count > 0)
                Positioned(
                  left: 0,
                  bottom: 0,
                  right: 0,
                  child: _controls(l10n),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _controls(AppLocalizations l10n) {
    final target = _preview ?? _page;
    return Material(
      color: _theme.background,
      child: SafeArea(
        top: false,
        child: IconTheme(
          data: IconThemeData(color: _theme.text),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.format_list_bulleted),
                tooltip: l10n.novelCatalog,
                onPressed: _catalog,
              ),
              IconButton(
                icon: const Icon(Icons.chevron_left),
                tooltip: l10n.novelPdfPrev,
                onPressed: _page == 1
                    ? null
                    : () => _controller.goToPage(pageNumber: _page - 1),
              ),
              Expanded(
                child: Semantics(
                  label: l10n.novelPdfSlider,
                  child: Slider(
                    min: 1,
                    max: _count.toDouble(),
                    value: target.toDouble(),
                    activeColor: _theme.accent,
                    label: l10n.novelPdfPage(target),
                    divisions: _count > 1 ? _count - 1 : null,
                    onChanged: (value) =>
                        setState(() => _preview = value.round()),
                    onChangeEnd: (value) {
                      setState(() => _preview = null);
                      _controller.goToPage(pageNumber: value.round());
                    },
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                tooltip: l10n.novelPdfNext,
                onPressed: _page == _count
                    ? null
                    : () => _controller.goToPage(pageNumber: _page + 1),
              ),
              Text('$target / $_count', style: TextStyle(color: _theme.text)),
              IconButton(
                icon: Icon(_horizontal ? Icons.swap_vert : Icons.swap_horiz),
                tooltip: _horizontal
                    ? l10n.novelPageTurnVertical
                    : l10n.novelPageTurnHorizontal,
                onPressed: () {
                  setState(() => _horizontal = !_horizontal);
                  _prefs.setBool(_directionKey, _horizontal);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _failure(Object error, VoidCallback retry) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 72, horizontal: 24),
        child: Column(
          children: [
            Text(
              l10n.novelLoadFailed(error),
              style: TextStyle(color: _theme.text),
            ),
            TextButton(onPressed: retry, child: Text(l10n.novelRetry)),
          ],
        ),
      ),
    );
  }
}
