import 'dart:async';

import 'package:flutter_read/flutter_read.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../services/novel_service.dart';
import '../services/reading_document.dart';
import '../services/system_fonts.dart';
import '../widgets/page_curl_reader.dart';
import '../widgets/reader_settings.dart';
import '../widgets/reading_block_view.dart';

/// 目录底部的快速跳转按钮：按当前滚动位置在「去当前 / 去底部 / 去顶部」间切换。
enum NovelCatalogJumpAction { current, bottom, top }

/// 根据目录滚动位置决定当前应显示的快速跳转动作。
NovelCatalogJumpAction catalogJumpActionForScroll({
  required double pixels,
  required double maxScrollExtent,
  required double currentChapterOffset,
  required double viewportDimension,
}) {
  if (maxScrollExtent > 1 && pixels >= maxScrollExtent - 1) {
    return NovelCatalogJumpAction.top;
  }
  if ((pixels - currentChapterOffset).abs() <= viewportDimension / 2) {
    return NovelCatalogJumpAction.bottom;
  }
  return NovelCatalogJumpAction.current;
}

/// 快速跳转动作对应的滚动目标。
double catalogJumpTargetFor({
  required NovelCatalogJumpAction action,
  required double currentChapterOffset,
  required double maxScrollExtent,
}) {
  switch (action) {
    case NovelCatalogJumpAction.current:
      return currentChapterOffset.clamp(0.0, maxScrollExtent).toDouble();
    case NovelCatalogJumpAction.bottom:
      return maxScrollExtent;
    case NovelCatalogJumpAction.top:
      return 0;
  }
}

/// TXT、EPUB、DOCX 和 PDF 文字模式共用的沉浸式阅读器。
///
/// 大文本处理策略：
/// - 解码与章节正则在 isolate 中完成，只保留一份正文字符串；
/// - 用 flutter_read 的 `startReadChapter` 按章加载，不一次性解析整本书；
/// - 仅当前章节生成逐字排版对象，避免整本 200 万+ 字带来的内存压力。
class NovelReaderPage extends StatefulWidget {
  const NovelReaderPage({
    super.key,
    required this.book,
    this.onExit,
    this.onReady,
    this.onShowOriginal,
  });

  final NovelBook book;

  /// 自定义退出回调：由书架播放“合书”过渡并在合适时机弹出本页。
  final Future<void> Function()? onExit;

  /// 首屏内容已可读，书架可据此提前结束“翻书打开”过渡。
  final VoidCallback? onReady;

  /// 仅 PDF 重排模式提供返回原版的入口。
  final VoidCallback? onShowOriginal;

  @override
  State<NovelReaderPage> createState() => _NovelReaderPageState();
}

class _NovelReaderPageState extends State<NovelReaderPage> {
  late final ReaderLifecycle _lifecycle;
  static final RegExp _chapterNumberPattern = RegExp(r'第\s*([0-9]+)\s*[章节回卷]');
  static const String _indentPrefix = '\u3000\u3000';

  ReadController? _controller;
  StreamSubscription<BookProgress>? _progressSub;
  ParsedNovel? _novel;

  bool get _isPdf => widget.onShowOriginal != null;

  // TXT 仍用 flutter_read 左右滑动。图文和仿真翻页共用按块分页器。
  bool get _usesPaginator =>
      _settings.pageTurnMode == 2 ||
      (_settings.pageTurnMode == 0 && _novel?.document != null);

  int _chapterIndex = 0;
  int _savedChapter = 0;
  int _savedSentence = 0;
  int _savedWord = 0;
  double _savedPercent = 0;
  int _requestId = 0;

  final Set<int> _registeredChapters = <int>{};
  final Map<int, int> _sentenceCounts = <int, int>{};

  /// 上下滑动模式使用独立的滚动视图，与 flutter_read 的分页模式互斥。
  final ScrollController _verticalScroll = ScrollController();
  List<ReadingBlock> _verticalParagraphs = const [];
  bool _chapterSwitchLock = false;

  /// 图文与仿真翻页由独立阅读组件持有分页状态，这里只记录进入时的位置和控制器。
  final NovelCurlReaderController _curlController = NovelCurlReaderController();
  int _curlChapter = 0;
  int _curlSentence = 0;
  int _curlWord = 0;

  ReaderSettings _settings = const ReaderSettings();
  String? _fontFamily;
  int _fontRequest = 0;
  int _sliderChapter = 0;
  bool _toolbarVisible = false;
  bool _loading = true;
  bool _empty = false;
  bool _exiting = false;
  bool _readyNotified = false;
  String? _error;
  Timer? _saveTimer;

  ReaderTheme get _theme => _settings.theme;

  @override
  void initState() {
    super.initState();
    _lifecycle = ReaderLifecycle(
      saveProgress: _saveProgress,
      onResume: () {
        if (!_loading && !_exiting) {
          unawaited(_applyFontFamily(_settings.fontFamilyId, refresh: true));
        }
      },
    );
    _prepare();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _saveTimer?.cancel();
    _saveProgress();
    _progressSub?.cancel();
    _controller = null;
    _verticalScroll.dispose();
    super.dispose();
  }

  Future<void> _prepare() async {
    setState(() {
      _loading = true;
      _error = null;
      _empty = false;
    });
    try {
      final settings = await ReaderSettings.load();
      final progress = await NovelService.loadProgress(widget.book.id);
      if (!mounted) return;
      final novel = await NovelService.load(
        widget.book,
        pageLabel: _isPdf ? AppLocalizations.of(context).novelPdfPage : null,
      );
      final fontFamily = await SystemFontsService.readerFamily(
        settings.fontFamilyId,
        refresh: true,
      );
      if (!mounted) {
        return;
      }
      await NovelService.saveLastReadBookId(widget.book.id);
      if (!mounted) return;
      final chapterCount = novel.chapters.length;
      var chapter = progress?.chapter ?? 0;
      var sentence = progress?.sentenceIndex ?? 0;
      var word = progress?.wordIndex ?? 0;
      // 章节解析规则变化后旧的进度下标可能失效，按章节序号重新定位。
      if (chapterCount > 0 &&
          progress != null &&
          progress.total > 0 &&
          progress.total != chapterCount) {
        final migrated = _findChapterByNumber(novel, progress.chapterTitle);
        if (migrated >= 0) {
          chapter = migrated;
          sentence = 0;
          word = 0;
        }
      }
      chapter = chapterCount == 0
          ? 0
          : chapter.clamp(0, chapterCount - 1).toInt();

      _settings = settings;
      _fontFamily = fontFamily;
      _novel = novel;
      _chapterIndex = chapter;
      _sliderChapter = chapter;
      _savedChapter = chapter;
      _savedSentence = sentence;
      _savedWord = word;
      _savedPercent = chapterCount == 0 ? 0 : chapter / chapterCount * 100;

      await _progressSub?.cancel();
      _progressSub = null;
      _registeredChapters.clear();
      _sentenceCounts.clear();
      _controller = null;
      _verticalParagraphs = const [];
      if (novel.chapters.isEmpty) {
        setState(() {
          _loading = false;
          _empty = true;
          _toolbarVisible = true;
        });
        _notifyReady();
        return;
      }
      if (_settings.pageTurnMode == 1) {
        _loadVerticalChapter(chapter, sentenceIndex: sentence);
        return;
      }
      if (_usesPaginator) {
        _curlChapter = chapter;
        _curlSentence = sentence;
        _curlWord = word;
        setState(() {
          _loading = false;
          _empty = false;
        });
        _notifyReady();
        return;
      }
      _createController();
      await _startReading(chapter: chapter, sentence: sentence, word: word);
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _error = error is FormatException
            ? AppLocalizations.of(context).novelInvalidFile
            : '$error';
      });
      _notifyReady();
    }
  }

  int _findChapterByNumber(ParsedNovel novel, String title) {
    final number = _chapterNumber(title);
    if (number == null) {
      return -1;
    }
    for (var i = 0; i < novel.chapters.length; i++) {
      if (_chapterNumber(novel.chapters[i].title) == number) {
        return i;
      }
    }
    return -1;
  }

  int? _chapterNumber(String title) {
    final match = _chapterNumberPattern.firstMatch(title);
    return match == null ? null : int.tryParse(match.group(1)!);
  }

  ReadStyle _buildReadStyle() {
    final theme = _theme;
    return ReadStyle(
      textStyle: TextStyle(
        color: theme.text,
        fontFamily: _fontFamily,
        fontSize: _settings.fontSize,
        height: _settings.lineHeight,
      ),
      titleTextStyle: TextStyle(
        color: theme.text,
        fontFamily: _fontFamily,
        fontSize: _settings.fontSize + 6,
        fontWeight: FontWeight.w700,
        height: 1.4,
      ),
      textAlign: TextAlign.justify,
      titleTextAlign: TextAlign.left,
      bgColor: theme.background,
      sentenceSpacing: 16,
      lineSpacing: _settings.lineSpacing,
      wordSpacing: 2,
      padding: const EdgeInsets.fromLTRB(22, 30, 22, 58),
    );
  }

  Widget _buildPageLoading() {
    return const Center(
      child: SizedBox(
        width: 22,
        height: 22,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: Color(0xFF9E9E9E),
        ),
      ),
    );
  }

  ReadController _createController() {
    final controller = ReadController.create(
      enableTapPage: true,
      enableVerticalDrag: false,
      loadingWidget: _buildPageLoading(),
      readStyle: _buildReadStyle(),
      onEdgeCallback: _onEdge,
    );
    _progressSub = controller.onPageIndexChanged.listen(_onProgress);
    _controller = controller;
    return controller;
  }

  /// 去掉原文每行自带的空白，首行缩进由阅读设置统一控制。
  String _cleanParagraphLine(String rawLine) {
    final line = rawLine.endsWith('\r')
        ? rawLine.substring(0, rawLine.length - 1)
        : rawLine;
    return line.trim();
  }

  /// 把章节正文拆成段落，下标与 flutter_read 的句子下标保持一致，进度可跨模式复用。
  /// 上下滑动模式：按章渲染成可连续滚动的段落列表。
  void _loadVerticalChapter(
    int chapter, {
    int sentenceIndex = 0,
    bool atEnd = false,
  }) {
    final novel = _novel;
    if (novel == null || novel.chapters.isEmpty) {
      return;
    }
    final index = chapter.clamp(0, novel.chapters.length - 1).toInt();
    final paragraphs = NovelService.chapterBlocks(novel, index);
    final sentence = paragraphs.isEmpty
        ? 0
        : sentenceIndex.clamp(0, paragraphs.length - 1).toInt();
    final chapters = novel.chapters.length;
    _chapterIndex = index;
    _sliderChapter = index;
    _savedChapter = index;
    _savedSentence = sentence;
    _savedWord = 0;
    _savedPercent =
        (((index +
                        (paragraphs.isEmpty
                            ? 0
                            : (sentence + 1) / paragraphs.length)) /
                    chapters) *
                100)
            .clamp(0.0, 100.0)
            .toDouble();
    _verticalParagraphs = paragraphs;
    _chapterSwitchLock = true;
    setState(() {
      _loading = false;
      _error = null;
      _empty = paragraphs.isEmpty;
      if (_empty) {
        _toolbarVisible = true;
      }
    });
    _notifyReady();
    _scheduleSave();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_verticalScroll.hasClients) {
        _chapterSwitchLock = false;
        return;
      }
      final position = _verticalScroll.position;
      final max = position.maxScrollExtent;
      if (atEnd) {
        _verticalScroll.jumpTo(max);
      } else if (sentence > 0 && max > 0) {
        final ratio = (sentence / _verticalParagraphs.length).clamp(0.0, 1.0);
        _verticalScroll.jumpTo((max * ratio).clamp(0.0, max));
      } else {
        _verticalScroll.jumpTo(0);
      }
      _chapterSwitchLock = false;
    });
  }

  /// 按滚动比例估算当前段落，滚动停止时记录进度。
  void _syncVerticalProgress() {
    if (_settings.pageTurnMode != 1 || _verticalParagraphs.isEmpty) {
      return;
    }
    if (!_verticalScroll.hasClients) {
      return;
    }
    final position = _verticalScroll.position;
    final max = position.maxScrollExtent;
    final ratio = max <= 0 ? 0.0 : (position.pixels / max).clamp(0.0, 1.0);
    final total = _verticalParagraphs.length;
    final sentence = (ratio * total).floor().clamp(0, total - 1).toInt();
    final chapters = _novel?.chapters.length ?? 0;
    if (chapters == 0) {
      return;
    }
    _savedChapter = _chapterIndex;
    _savedSentence = sentence;
    _savedWord = 0;
    _savedPercent =
        (((_chapterIndex + (sentence + 1) / total) / chapters) * 100)
            .clamp(0.0, 100.0)
            .toDouble();
    _scheduleSave();
  }

  bool _onVerticalScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    if (notification is ScrollUpdateNotification ||
        notification is ScrollEndNotification) {
      _syncVerticalProgress();
    }
    if (notification is OverscrollNotification && !_chapterSwitchLock) {
      final novel = _novel;
      if (novel == null) {
        return false;
      }
      // 滑到章末继续上滑进入下一章，到章首继续下滑回到上一章。
      if (notification.overscroll > 4 &&
          _chapterIndex < novel.chapters.length - 1) {
        _chapterSwitchLock = true;
        _openChapter(_chapterIndex + 1);
      } else if (notification.overscroll < -4 && _chapterIndex > 0) {
        _chapterSwitchLock = true;
        _openChapter(_chapterIndex - 1, atEnd: true);
      }
    }
    return false;
  }

  Widget _buildVerticalReader(ReaderTheme theme) {
    final novel = _novel!;
    final paragraphs = _verticalParagraphs;
    final chapters = novel.chapters;
    final title = chapters.isEmpty
        ? ''
        : chapters[_chapterIndex.clamp(0, chapters.length - 1).toInt()].title;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _toggleToolbar,
      child: NotificationListener<ScrollNotification>(
        onNotification: _onVerticalScrollNotification,
        child: ListView.builder(
          controller: _verticalScroll,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(22, 30, 22, 58),
          itemCount: paragraphs.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Text(
                  title,
                  style: TextStyle(
                    color: theme.text,
                    fontFamily: _fontFamily,
                    fontSize: _settings.fontSize + 6,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                  ),
                ),
              );
            }
            return Padding(
              padding: EdgeInsets.only(bottom: _settings.lineSpacing + 6),
              child: ReadingBlockView(
                block: paragraphs[index - 1],
                settings: _settings,
                fontFamily: _fontFamily,
              ),
            );
          },
        ),
      ),
    );
  }

  /// 把章节正文转换成 flutter_read 需要的句子/字结构。
  /// 首行缩进通过在段首加入两个全角空格参与排版，并在进度中还原为正文下标。
  List<BookSentence> _buildSentences(ParsedNovel novel, int index) {
    final text = NovelService.chapterText(novel, index);
    final sentences = <BookSentence>[];
    var sentenceIndex = 0;
    var originalIndex = 0;
    for (final rawLine in text.split('\n')) {
      final line = _cleanParagraphLine(rawLine);
      if (line.isNotEmpty) {
        final words = <BookWord>[];
        var wordIndex = 0;
        if (_settings.firstLineIndent) {
          for (var i = 0; i < _indentPrefix.length; i++) {
            words.add(BookWord(_indentPrefix[i], wordIndex++));
          }
        }
        for (var i = 0; i < line.length; i++) {
          words.add(BookWord(line[i], wordIndex++));
        }
        sentences.add(BookSentence(words, sentenceIndex, originalIndex));
        sentenceIndex++;
      }
      originalIndex++;
    }
    return sentences;
  }

  Future<void> _startReading({
    required int chapter,
    int sentence = 0,
    int word = 0,
  }) async {
    final novel = _novel;
    final controller = _controller;
    if (novel == null || controller == null || novel.chapters.isEmpty) {
      return;
    }
    final index = chapter.clamp(0, novel.chapters.length - 1).toInt();
    final sentences = _buildSentences(novel, index);
    _sentenceCounts[index] = sentences.length;
    final safeSentence = sentences.isEmpty
        ? 0
        : sentence.clamp(0, sentences.length - 1).toInt();
    final words = sentences.isEmpty
        ? const <BookWord>[]
        : sentences[safeSentence].words;
    final prefixCount = words.isNotEmpty && _settings.firstLineIndent
        ? _indentPrefix.length
        : 0;
    final contentWordCount = words.length - prefixCount;
    final safeWord = contentWordCount <= 0
        ? 0
        : word.clamp(0, contentWordCount - 1).toInt();
    final chapterWord = words.isEmpty
        ? 0
        : (safeWord + prefixCount).clamp(0, words.length - 1).toInt();

    final requestId = ++_requestId;
    _chapterIndex = index;
    _savedChapter = index;
    _savedSentence = safeSentence;
    _savedWord = safeWord;
    _savedPercent = index / novel.chapters.length * 100;
    setState(() {
      _loading = true;
      _error = null;
      _empty = false;
    });
    try {
      final result = await controller.startReadChapter(
        ChapterSource(sentences, novel.chapters[index].title),
        ChapterData(
          chapterIndex: index,
          sentenceIndex: safeSentence,
          wordIndex: chapterWord,
        ),
      );
      if (!mounted || requestId != _requestId) {
        return;
      }
      _ensureNextChapterRegistered(index);
      setState(() {
        _loading = false;
        _empty = result == -2;
        if (_empty) {
          _toolbarVisible = true;
        }
      });
      _notifyReady();
    } on Object catch (error) {
      if (!mounted || requestId != _requestId) {
        return;
      }
      setState(() {
        _loading = false;
        _error = error is FormatException
            ? AppLocalizations.of(context).novelInvalidFile
            : '$error';
      });
      _notifyReady();
    }
  }

  /// 提前把下一章登记给 flutter_read，插件会把它排到当前章节之后并预渲染，
  /// 翻到下一章时不再临时 compute + 排版，从而避免长时间转圈。
  void _ensureNextChapterRegistered(int index) {
    final novel = _novel;
    final controller = _controller;
    if (novel == null || controller == null) {
      return;
    }
    final next = index + 1;
    if (next >= novel.chapters.length) {
      return;
    }
    if (!_registeredChapters.add(next)) {
      return;
    }
    final sentences = _buildSentences(novel, next);
    _sentenceCounts[next] = sentences.length;
    if (sentences.isEmpty) {
      return;
    }
    controller
        .addChapter(ChapterSource(sentences, novel.chapters[next].title), next)
        .catchError((Object _) => -1);
  }

  void _onProgress(BookProgress progress) {
    if (!mounted) {
      return;
    }
    final novel = _novel;
    final index = progress.chapterIndex;
    if (novel == null || index < 0 || index >= novel.chapters.length) {
      return;
    }
    // 主动跳章过程中忽略旧章节的残留进度事件。
    if (_loading && index != _chapterIndex) {
      return;
    }
    if (index != _chapterIndex || _sliderChapter != index) {
      _chapterIndex = index;
      _sliderChapter = index;
      setState(() {});
    }
    _ensureNextChapterRegistered(index);
    _savedChapter = index;
    _savedSentence = progress.sentenceIndex;
    final prefixCount = _settings.firstLineIndent ? _indentPrefix.length : 0;
    _savedWord = progress.wordIndex >= prefixCount
        ? progress.wordIndex - prefixCount
        : 0;
    final total = novel.chapters.length;
    final sentenceCount = _sentenceCounts[index] ?? 0;
    final chapterFraction = sentenceCount > 0
        ? ((progress.sentenceIndex + 1) / sentenceCount)
              .clamp(0.0, 1.0)
              .toDouble()
        : 0.0;
    _savedPercent = (((index + chapterFraction) / total) * 100)
        .clamp(0.0, 100.0)
        .toDouble();
    _scheduleSave();
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 1200), _saveProgress);
  }

  Future<void> _showOriginal() async {
    _saveTimer?.cancel();
    await _saveProgress();
    if (mounted) widget.onShowOriginal?.call();
  }

  Future<void> _saveProgress() async {
    final novel = _novel;
    if (novel == null || novel.chapters.isEmpty) {
      return;
    }
    final chapter = _savedChapter.clamp(0, novel.chapters.length - 1).toInt();
    await NovelService.saveProgress(
      widget.book.id,
      chapter: chapter,
      sentenceIndex: _savedSentence,
      wordIndex: _savedWord,
      total: novel.chapters.length,
      chapterTitle: novel.chapters[chapter].title,
      percent: _savedPercent.clamp(0.0, 100.0).toDouble(),
    );
  }

  void _openChapter(int index, {bool atEnd = false}) {
    final novel = _novel;
    if (novel == null || novel.chapters.isEmpty) {
      return;
    }
    final target = index.clamp(0, novel.chapters.length - 1).toInt();
    _saveTimer?.cancel();
    _saveProgress();
    if (_settings.pageTurnMode == 1) {
      _loadVerticalChapter(target, atEnd: atEnd);
      return;
    }
    if (_usesPaginator) {
      _curlController.openChapter(target, atEnd: atEnd);
      return;
    }
    _startReading(chapter: target);
  }

  /// 仿真翻页组件翻到新页面后同步进度，保持章节栏与存档一致。
  void _onCurlPosition(NovelCurlPosition position) {
    if (!mounted) {
      return;
    }
    final novel = _novel;
    if (novel == null || novel.chapters.isEmpty) {
      return;
    }
    final chapter = position.chapter
        .clamp(0, novel.chapters.length - 1)
        .toInt();
    _savedChapter = chapter;
    _savedSentence = position.sentence;
    _savedWord = position.word;
    _savedPercent =
        (((chapter + position.chapterFraction) / novel.chapters.length) * 100)
            .clamp(0.0, 100.0)
            .toDouble();
    if (_chapterIndex != chapter || _sliderChapter != chapter) {
      setState(() {
        _chapterIndex = chapter;
        _sliderChapter = chapter;
      });
    }
    _scheduleSave();
  }

  void _onEdge(bool isLeft) {
    final novel = _novel;
    if (novel == null) {
      return;
    }
    if (isLeft) {
      if (_chapterIndex > 0) {
        _openChapter(_chapterIndex - 1);
      }
    } else if (_chapterIndex < novel.chapters.length - 1) {
      _openChapter(_chapterIndex + 1);
    }
  }

  void _toggleToolbar() {
    setState(() {
      _toolbarVisible = !_toolbarVisible;
    });
  }

  /// 只通知一次：首帧绘制完成后再让书架收起打开动画。
  void _notifyReady() {
    if (_readyNotified) {
      return;
    }
    _readyNotified = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.onReady?.call();
      }
    });
  }

  Future<void> _handleExit() async {
    if (_exiting) {
      return;
    }
    if (widget.onExit == null) {
      Navigator.of(context).maybePop();
      return;
    }
    _exiting = true;
    _saveTimer?.cancel();
    try {
      await _saveProgress();
      if (mounted) await widget.onExit!();
    } finally {
      _exiting = false;
    }
  }

  Future<void> _showReaderSettings(ReaderSettingsSection section) {
    return showReaderSettings(
      context,
      section: section,
      settings: _settings,
      onChanged: _applySettings,
      onFontReplaced: () => unawaited(_applyFontFamily(_settings.fontFamilyId)),
    );
  }

  void _applySettings(ReaderSettings next) {
    final previous = _settings;
    final modeChanged = next.pageTurnMode != previous.pageTurnMode;
    final fontChanged = next.fontFamilyId != previous.fontFamilyId;
    setState(() => _settings = next);
    unawaited(next.saveChanges(previous));
    if (fontChanged) unawaited(_applyFontFamily(next.fontFamilyId));
    if (modeChanged) {
      _switchPageTurnMode(next.pageTurnMode);
      return;
    }
    if (next.firstLineIndent != previous.firstLineIndent &&
        next.pageTurnMode == 0 &&
        _controller != null) {
      _reloadHorizontalReader();
      return;
    }
    if (next.fontSize != previous.fontSize ||
        next.themeIndex != previous.themeIndex ||
        next.lineSpacingIndex != previous.lineSpacingIndex) {
      _controller?.readStyle = _buildReadStyle();
    }
  }

  Future<void> _applyFontFamily(String id, {bool refresh = false}) async {
    final request = ++_fontRequest;
    final family = await SystemFontsService.readerFamily(id, refresh: refresh);
    if (!mounted ||
        request != _fontRequest ||
        _settings.fontFamilyId != id ||
        family == _fontFamily) {
      return;
    }
    setState(() => _fontFamily = family);
    if (_settings.pageTurnMode == 0) {
      _controller?.readStyle = _buildReadStyle();
    }
  }

  /// 首行缩进影响横向滑动的分页结构，切换后需要按当前段落位置重新排版。
  void _reloadHorizontalReader() {
    final chapter = _chapterIndex;
    final sentence = _savedSentence;
    final word = _savedWord;
    _progressSub?.cancel();
    _progressSub = null;
    _controller = null;
    _registeredChapters.clear();
    _sentenceCounts.clear();
    setState(() {});
    _createController();
    unawaited(_startReading(chapter: chapter, sentence: sentence, word: word));
  }

  /// 在左右翻页、上下滑动与仿真翻页之间切换，保留当前章节和章内位置。
  void _switchPageTurnMode(int mode) {
    _saveTimer?.cancel();
    _saveProgress();
    final chapter = _chapterIndex;
    final sentence = _savedSentence;
    final word = _savedWord;
    if (_usesPaginator) {
      _progressSub?.cancel();
      _progressSub = null;
      _controller = null;
      _verticalParagraphs = const [];
      _curlChapter = chapter;
      _curlSentence = sentence;
      _curlWord = word;
      setState(() {});
      return;
    }
    _curlSentence = 0;
    _curlWord = 0;
    _progressSub?.cancel();
    _progressSub = null;
    _controller = null;
    if (mode == 1) {
      setState(() {});
      _loadVerticalChapter(chapter, sentenceIndex: sentence);
      return;
    }
    _verticalParagraphs = const [];
    _createController();
    unawaited(_startReading(chapter: chapter, sentence: sentence, word: word));
  }

  Future<void> _showCatalog() async {
    final novel = _novel;
    if (novel == null || novel.chapters.isEmpty) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final theme = _theme;
    const itemExtent = 48.0;
    final scrollController = ScrollController();
    final jumpAction = ValueNotifier<NovelCatalogJumpAction>(
      NovelCatalogJumpAction.current,
    );

    void updateJumpAction() {
      if (!scrollController.hasClients) {
        return;
      }
      final position = scrollController.position;
      final currentOffset = (_chapterIndex * itemExtent)
          .clamp(0.0, position.maxScrollExtent)
          .toDouble();
      final next = catalogJumpActionForScroll(
        pixels: position.pixels,
        maxScrollExtent: position.maxScrollExtent,
        currentChapterOffset: currentOffset,
        viewportDimension: position.viewportDimension,
      );
      if (jumpAction.value != next) {
        jumpAction.value = next;
      }
    }

    scrollController.addListener(updateJumpAction);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: theme.background,
      builder: (sheetContext) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!scrollController.hasClients) {
            return;
          }
          final target = (_chapterIndex * itemExtent)
              .clamp(0.0, scrollController.position.maxScrollExtent)
              .toDouble();
          scrollController.jumpTo(target);
          updateJumpAction();
        });
        return SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * 0.72,
          child: Stack(
            children: [
              Positioned.fill(
                child: Column(
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: theme.text.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                      child: Row(
                        children: [
                          Text(
                            l10n.novelCatalog,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: theme.text,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            _isPdf
                                ? '${_chapterIndex + 1} / ${novel.chapters.length}'
                                : l10n.novelChapterProgress(
                                    _chapterIndex + 1,
                                    novel.chapters.length,
                                  ),
                            style: TextStyle(
                              fontSize: 12,
                              color: theme.text.withValues(alpha: 0.6),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Divider(
                      height: 1,
                      color: theme.text.withValues(alpha: 0.08),
                    ),
                    Expanded(
                      child: RawScrollbar(
                        key: const ValueKey<String>('catalog-scrollbar'),
                        controller: scrollController,
                        thumbVisibility: true,
                        trackVisibility: true,
                        interactive: true,
                        thickness: 4,
                        radius: const Radius.circular(2),
                        thumbColor: theme.accent.withValues(alpha: 0.9),
                        trackColor: theme.accent.withValues(alpha: 0.12),
                        mainAxisMargin: 6,
                        crossAxisMargin: 2,
                        child: ListView.builder(
                          controller: scrollController,
                          itemExtent: itemExtent,
                          padding: const EdgeInsets.only(bottom: 52),
                          itemCount: novel.chapters.length,
                          itemBuilder: (context, index) {
                            final selected = index == _chapterIndex;
                            return InkWell(
                              onTap: () {
                                Navigator.of(sheetContext).pop();
                                _openChapter(index);
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        novel.chapters[index].title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: selected
                                              ? FontWeight.w600
                                              : FontWeight.normal,
                                          color: selected
                                              ? theme.accent
                                              : theme.text.withValues(
                                                  alpha: 0.85,
                                                ),
                                        ),
                                      ),
                                    ),
                                    if (selected)
                                      Icon(
                                        Icons.bookmark,
                                        size: 16,
                                        color: theme.accent,
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 10,
                child: ValueListenableBuilder<NovelCatalogJumpAction>(
                  valueListenable: jumpAction,
                  builder: (context, action, _) {
                    late final String label;
                    late final IconData icon;
                    switch (action) {
                      case NovelCatalogJumpAction.current:
                        label = l10n.novelCatalogGoCurrent;
                        icon = Icons.menu_book;
                      case NovelCatalogJumpAction.bottom:
                        label = l10n.novelCatalogGoBottom;
                        icon = Icons.keyboard_arrow_down;
                      case NovelCatalogJumpAction.top:
                        label = l10n.novelCatalogGoTop;
                        icon = Icons.keyboard_arrow_up;
                    }
                    return Center(
                      child: InkWell(
                        key: ValueKey<String>('catalog-jump-${action.name}'),
                        onTap: () {
                          if (!scrollController.hasClients) {
                            return;
                          }
                          final position = scrollController.position;
                          final currentOffset = (_chapterIndex * itemExtent)
                              .clamp(0.0, position.maxScrollExtent)
                              .toDouble();
                          final target = catalogJumpTargetFor(
                            action: action,
                            currentChapterOffset: currentOffset,
                            maxScrollExtent: position.maxScrollExtent,
                          );
                          unawaited(
                            scrollController.animateTo(
                              target,
                              duration: const Duration(milliseconds: 320),
                              curve: Curves.easeOutCubic,
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: theme.background.withValues(alpha: 0.94),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: theme.text.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                icon,
                                size: 14,
                                color: theme.text.withValues(alpha: 0.75),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                label,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: theme.text.withValues(alpha: 0.75),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
    scrollController.removeListener(updateJumpAction);
    scrollController.dispose();
    jumpAction.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = _theme;
    final controller = _controller;
    final novel = _novel;
    final l10n = AppLocalizations.of(context);

    return PopScope(
      canPop: widget.onExit == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleExit();
        }
      },
      child: ReaderScaffold(
        theme: theme,
        body: Stack(
          children: [
            if (novel != null && _error == null && _settings.pageTurnMode == 1)
              Positioned.fill(
                child: SafeArea(
                  top: false,
                  child: AbsorbPointer(
                    absorbing: _toolbarVisible,
                    child: _buildVerticalReader(theme),
                  ),
                ),
              )
            else if (novel != null &&
                _error == null &&
                !_loading &&
                _usesPaginator)
              Positioned.fill(
                child: SafeArea(
                  top: false,
                  child: AbsorbPointer(
                    absorbing: _toolbarVisible,
                    child: NovelCurlReader(
                      key: ValueKey<String>('curl-${widget.book.id}'),
                      controller: _curlController,
                      novel: novel,
                      settings: _settings,
                      fontFamily: _fontFamily,
                      initialChapter: _curlChapter,
                      initialSentence: _curlSentence,
                      initialWord: _curlWord,
                      onPosition: _onCurlPosition,
                      onToggleMenu: _toggleToolbar,
                      emptyLabel: _isPdf
                          ? l10n.novelPdfNoText
                          : l10n.novelNoContent,
                    ),
                  ),
                ),
              )
            else if (controller != null && novel != null && _error == null)
              Positioned.fill(
                child: SafeArea(
                  top: false,
                  child: AbsorbPointer(
                    absorbing: _toolbarVisible,
                    child: ReadView(
                      key: ValueKey<ReadController>(controller),
                      readController: controller,
                      onMenu: _toggleToolbar,
                    ),
                  ),
                ),
              ),
            if (_toolbarVisible && !_loading && _error == null)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _toggleToolbar,
                ),
              ),
            if (_loading)
              Positioned.fill(
                child: AbsorbPointer(
                  child: ColoredBox(
                    color: theme.background,
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(color: theme.accent),
                          const SizedBox(height: 16),
                          Text(
                            l10n.novelLoading,
                            style: TextStyle(
                              color: theme.text.withValues(alpha: 0.6),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            if (_error != null)
              Positioned.fill(
                child: ColoredBox(
                  color: theme.background,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.error_outline,
                            size: 42,
                            color: theme.text.withValues(alpha: 0.4),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            l10n.novelLoadFailed(_error!),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: theme.text.withValues(alpha: 0.7),
                            ),
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: _prepare,
                            child: Text(l10n.novelRetry),
                          ),
                          if (_isPdf)
                            TextButton(
                              onPressed: _showOriginal,
                              child: Text(l10n.novelPdfOriginal),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            if (_empty && !_loading && !_usesPaginator)
              Positioned.fill(
                child: IgnorePointer(
                  child: Center(
                    child: Text(
                      _isPdf ? l10n.novelPdfNoText : l10n.novelNoContent,
                      style: TextStyle(
                        color: theme.text.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                ),
              ),
            if (_toolbarVisible && !_loading && _error == null)
              _buildTopBar(theme),
            if (_toolbarVisible && !_loading && _error == null)
              _buildBottomBar(theme),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(ReaderTheme theme) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Material(
        color: theme.background,
        elevation: 2,
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: 56,
            child: Row(
              children: [
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.book.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: theme.text,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_isPdf)
                  TextButton.icon(
                    onPressed: _showOriginal,
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                    label: Text(AppLocalizations.of(context).novelPdfOriginal),
                    style: TextButton.styleFrom(foregroundColor: theme.accent),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomBar(ReaderTheme theme) {
    final l10n = AppLocalizations.of(context);
    final chapterCount = _novel?.chapters.length ?? 0;
    final sliderMax = chapterCount > 0 ? chapterCount - 1 : 0;
    final sliderValue = _sliderChapter.clamp(0, sliderMax).toDouble();
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Material(
        color: theme.background,
        elevation: 8,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: _isPdf
                          ? l10n.novelPdfPrev
                          : l10n.novelPreviousChapter,
                      onPressed: _chapterIndex > 0
                          ? () => _openChapter(_chapterIndex - 1)
                          : null,
                      icon: Icon(Icons.skip_previous, color: theme.text),
                    ),
                    Expanded(
                      child: Tooltip(
                        message: _isPdf
                            ? l10n.novelPdfSlider
                            : l10n.novelChapterSlider,
                        child: Slider(
                          value: sliderValue,
                          min: 0,
                          max: sliderMax == 0 ? 1 : sliderMax.toDouble(),
                          divisions: sliderMax == 0 ? 1 : sliderMax,
                          onChanged: chapterCount > 1
                              ? (value) => setState(
                                  () => _sliderChapter = value.round(),
                                )
                              : null,
                          onChangeEnd: chapterCount > 1
                              ? (value) => _openChapter(value.round())
                              : null,
                          activeColor: theme.accent,
                          inactiveColor: theme.text.withValues(alpha: 0.2),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: _isPdf
                          ? l10n.novelPdfNext
                          : l10n.novelNextChapter,
                      onPressed: _chapterIndex < chapterCount - 1
                          ? () => _openChapter(_chapterIndex + 1)
                          : null,
                      icon: Icon(Icons.skip_next, color: theme.text),
                    ),
                  ],
                ),
                if (chapterCount > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      _isPdf
                          ? '${_sliderChapter + 1} / $chapterCount'
                          : l10n.novelChapterProgress(
                              _sliderChapter + 1,
                              chapterCount,
                            ),
                      style: TextStyle(
                        fontSize: 11,
                        color: theme.text.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildToolAction(
                      Icons.list,
                      l10n.novelCatalog,
                      _showCatalog,
                      theme,
                    ),
                    _buildToolAction(
                      Icons.text_fields,
                      l10n.novelFont,
                      () => _showReaderSettings(ReaderSettingsSection.font),
                      theme,
                    ),
                    _buildToolAction(
                      Icons.brightness_6,
                      l10n.novelAppearance,
                      () =>
                          _showReaderSettings(ReaderSettingsSection.appearance),
                      theme,
                    ),
                    _buildToolAction(
                      Icons.arrow_back,
                      l10n.novelBack,
                      _handleExit,
                      theme,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildToolAction(
    IconData icon,
    String label,
    VoidCallback onTap,
    ReaderTheme theme,
  ) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 22, color: theme.text),
              const SizedBox(height: 4),
              Text(label, style: TextStyle(fontSize: 11, color: theme.text)),
            ],
          ),
        ),
      ),
    );
  }
}
