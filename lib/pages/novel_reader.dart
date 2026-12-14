import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_read/flutter_read.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../services/novel_service.dart';

class _ReaderTheme {
  const _ReaderTheme({
    required this.background,
    required this.text,
    required this.surface,
    required this.accent,
  });

  final Color background;
  final Color text;
  final Color surface;
  final Color accent;
}

const List<_ReaderTheme> _readerThemes = [
  _ReaderTheme(
    background: Color(0xFFF7F0E1),
    text: Color(0xFF3D332A),
    surface: Color(0xFFEFE5D0),
    accent: Color(0xFF8A6D46),
  ),
  _ReaderTheme(
    background: Color(0xFFFFFFFF),
    text: Color(0xFF1F2328),
    surface: Color(0xFFF2F3F5),
    accent: Color(0xFF1C3C31),
  ),
  _ReaderTheme(
    background: Color(0xFFE7F3E7),
    text: Color(0xFF25362A),
    surface: Color(0xFFD8EBD8),
    accent: Color(0xFF3B7A4A),
  ),
  _ReaderTheme(
    background: Color(0xFF16181C),
    text: Color(0xFFC9CCD1),
    surface: Color(0xFF23262C),
    accent: Color(0xFF8FA3B8),
  ),
];

/// 基于 flutter_read 的沉浸式 txt 阅读器。
///
/// 大文本处理策略：
/// - 解码与章节正则在 isolate 中完成，只保留一份正文字符串；
/// - 用 flutter_read 的 `startReadChapter` 按章加载，不一次性解析整本书；
/// - 仅当前章节生成逐字排版对象，避免整本 200 万+ 字带来的内存压力。
class NovelReaderPage extends StatefulWidget {
  const NovelReaderPage({super.key, required this.book});

  final NovelBook book;

  @override
  State<NovelReaderPage> createState() => _NovelReaderPageState();
}

class _NovelReaderPageState extends State<NovelReaderPage>
    with WidgetsBindingObserver {
  static final RegExp _chapterNumberPattern = RegExp(r'第\s*([0-9]+)\s*[章节回卷]');

  ReadController? _controller;
  StreamSubscription<BookProgress>? _progressSub;
  ParsedNovel? _novel;

  int _chapterIndex = 0;
  int _savedChapter = 0;
  int _savedSentence = 0;
  int _savedWord = 0;
  double _savedPercent = 0;
  int _requestId = 0;

  final Set<int> _registeredChapters = <int>{};
  final Map<int, int> _sentenceCounts = <int, int>{};

  double _fontSize = NovelService.defaultFontSize;
  int _themeIndex = 0;
  int _lineSpacingIndex = 1;
  int _sliderChapter = 0;
  bool _toolbarVisible = false;
  bool _loading = true;
  bool _empty = false;
  String? _error;
  Timer? _saveTimer;

  _ReaderTheme get _theme => _readerThemes[_themeIndex];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _enterImmersive();
    _prepare();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _saveTimer?.cancel();
    _saveProgress();
    _progressSub?.cancel();
    _controller = null;
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _saveProgress();
    } else if (state == AppLifecycleState.resumed) {
      _enterImmersive();
    }
  }

  void _enterImmersive() {
    // 全屏沉浸：同时隐藏状态栏和系统导航栏。
    // 系统手势仍可从屏幕边缘滑出系统栏，页面内也保留返回按钮。
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  Future<void> _prepare() async {
    setState(() {
      _loading = true;
      _error = null;
      _empty = false;
    });
    try {
      final fontSize = await NovelService.loadFontSize();
      final themeIndex = await NovelService.loadThemeIndex();
      final lineSpacingIndex = await NovelService.loadLineSpacingIndex();
      final progress = await NovelService.loadProgress(widget.book.id);
      final novel = await NovelService.load(widget.book);
      if (!mounted) {
        return;
      }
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

      _fontSize = fontSize
          .clamp(NovelService.minFontSize, NovelService.maxFontSize)
          .toDouble();
      _themeIndex = themeIndex.clamp(0, _readerThemes.length - 1).toInt();
      _lineSpacingIndex = lineSpacingIndex.clamp(0, 2).toInt();
      _novel = novel;
      _chapterIndex = chapter;
      _sliderChapter = chapter;
      _savedChapter = chapter;
      _savedSentence = sentence;
      _savedWord = word;
      _savedPercent = chapterCount == 0 ? 0 : chapter / chapterCount * 100;

      await _progressSub?.cancel();
      _registeredChapters.clear();
      _sentenceCounts.clear();
      final controller = ReadController.create(
        enableTapPage: true,
        enableVerticalDrag: false,
        loadingWidget: _buildPageLoading(),
        readStyle: _buildReadStyle(),
        onEdgeCallback: _onEdge,
      );
      _progressSub = controller.onPageIndexChanged.listen(_onProgress);
      setState(() {
        _controller = controller;
      });
      if (novel.chapters.isEmpty) {
        setState(() {
          _loading = false;
          _empty = true;
          _toolbarVisible = true;
        });
        return;
      }
      await _startReading(chapter: chapter, sentence: sentence, word: word);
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

  static const List<double> _lineSpacings = [4, 10, 18];
  static const List<double> _lineHeights = [1.45, 1.6, 1.8];

  ReadStyle _buildReadStyle() {
    final theme = _theme;
    final index = _lineSpacingIndex.clamp(0, 2);
    return ReadStyle(
      textStyle: TextStyle(
        color: theme.text,
        fontSize: _fontSize,
        height: _lineHeights[index],
      ),
      titleTextStyle: TextStyle(
        color: theme.text,
        fontSize: _fontSize + 6,
        fontWeight: FontWeight.w700,
        height: 1.4,
      ),
      textAlign: TextAlign.justify,
      titleTextAlign: TextAlign.left,
      bgColor: theme.background,
      sentenceSpacing: 16,
      lineSpacing: _lineSpacings[index],
      wordSpacing: 2,
      padding: const EdgeInsets.fromLTRB(22, 30, 22, 58),
    );
  }

  void _applyReadStyle() {
    _controller?.readStyle = _buildReadStyle();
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

  /// 把章节正文转换成 flutter_read 需要的句子/字结构。
  List<BookSentence> _buildSentences(ParsedNovel novel, int index) {
    final text = NovelService.chapterText(novel, index);
    final sentences = <BookSentence>[];
    var sentenceIndex = 0;
    var originalIndex = 0;
    for (final rawLine in text.split('\n')) {
      final line = rawLine.endsWith('\r')
          ? rawLine.substring(0, rawLine.length - 1)
          : rawLine;
      if (line.isNotEmpty) {
        final words = <BookWord>[];
        for (var i = 0; i < line.length; i++) {
          words.add(BookWord(line[i], i));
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
    final safeWord = words.isEmpty
        ? 0
        : word.clamp(0, words.length - 1).toInt();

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
          wordIndex: safeWord,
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
    } on Object catch (error) {
      if (!mounted || requestId != _requestId) {
        return;
      }
      setState(() {
        _loading = false;
        _error = '$error';
      });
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
    _savedWord = progress.wordIndex;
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

  void _saveProgress() {
    final novel = _novel;
    if (novel == null || novel.chapters.isEmpty) {
      return;
    }
    final chapter = _savedChapter.clamp(0, novel.chapters.length - 1).toInt();
    NovelService.saveProgress(
      widget.book.id,
      chapter: chapter,
      sentenceIndex: _savedSentence,
      wordIndex: _savedWord,
      total: novel.chapters.length,
      chapterTitle: novel.chapters[chapter].title,
      percent: _savedPercent.clamp(0.0, 100.0).toDouble(),
    );
  }

  void _openChapter(int index) {
    final novel = _novel;
    if (novel == null || novel.chapters.isEmpty) {
      return;
    }
    final target = index.clamp(0, novel.chapters.length - 1).toInt();
    _saveProgress();
    _startReading(chapter: target);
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

  void _changeFontSize(double delta) {
    final next = (_fontSize + delta)
        .clamp(NovelService.minFontSize, NovelService.maxFontSize)
        .toDouble();
    if (next == _fontSize) {
      return;
    }
    setState(() {
      _fontSize = next;
    });
    NovelService.saveFontSize(next);
    _applyReadStyle();
  }

  void _changeTheme(int index) {
    if (index == _themeIndex) {
      return;
    }
    setState(() {
      _themeIndex = index;
    });
    NovelService.saveThemeIndex(index);
    _applyReadStyle();
  }

  void _changeLineSpacing(int index) {
    if (index == _lineSpacingIndex) {
      return;
    }
    setState(() {
      _lineSpacingIndex = index;
    });
    NovelService.saveLineSpacingIndex(index);
    _applyReadStyle();
  }

  void _resetReaderSettings() {
    setState(() {
      _fontSize = NovelService.defaultFontSize;
      _themeIndex = 0;
      _lineSpacingIndex = 1;
    });
    NovelService.saveFontSize(_fontSize);
    NovelService.saveThemeIndex(0);
    NovelService.saveLineSpacingIndex(1);
    _applyReadStyle();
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

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: theme.background,
      builder: (sheetContext) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!scrollController.hasClients) {
            return;
          }
          final target = (_chapterIndex * itemExtent).clamp(
            0.0,
            scrollController.position.maxScrollExtent,
          );
          scrollController.jumpTo(target.toDouble());
        });
        return SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * 0.72,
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
                      l10n.novelChapterProgress(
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
              Divider(height: 1, color: theme.text.withValues(alpha: 0.08)),
              Expanded(
                child: ListView.builder(
                  controller: scrollController,
                  itemExtent: itemExtent,
                  itemCount: novel.chapters.length,
                  itemBuilder: (context, index) {
                    final selected = index == _chapterIndex;
                    return InkWell(
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        _openChapter(index);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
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
                                      : theme.text.withValues(alpha: 0.85),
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
            ],
          ),
        );
      },
    );
    scrollController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = _theme;
    final controller = _controller;
    final novel = _novel;
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: theme.background,
      body: Stack(
        children: [
          if (controller != null && novel != null && _error == null)
            Positioned.fill(
              child: SafeArea(
                top: false,
                child: ReadView(
                  key: ValueKey<ReadController>(controller),
                  readController: controller,
                  onMenu: _toggleToolbar,
                ),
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
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (_empty && !_loading)
            Positioned.fill(
              child: IgnorePointer(
                child: Center(
                  child: Text(
                    l10n.novelNoContent,
                    style: TextStyle(color: theme.text.withValues(alpha: 0.6)),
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
    );
  }

  Widget _buildTopBar(_ReaderTheme theme) {
    final l10n = AppLocalizations.of(context);
    final novel = _novel;
    final chapterCount = novel?.chapters.length ?? 0;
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
                IconButton(
                  icon: Icon(Icons.arrow_back, color: theme.text),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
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
                      if (chapterCount > 0)
                        Text(
                          l10n.novelChapterProgress(
                            _chapterIndex + 1,
                            chapterCount,
                          ),
                          style: TextStyle(
                            fontSize: 11,
                            color: theme.text.withValues(alpha: 0.55),
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.format_list_bulleted, color: theme.text),
                  tooltip: l10n.novelCatalog,
                  onPressed: _showCatalog,
                ),
                IconButton(
                  icon: Icon(Icons.settings_outlined, color: theme.text),
                  tooltip: l10n.novelSettings,
                  onPressed: () => _showReaderSettings(section: 2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomBar(_ReaderTheme theme) {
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
                      tooltip: l10n.novelPreviousChapter,
                      onPressed: _chapterIndex > 0
                          ? () => _openChapter(_chapterIndex - 1)
                          : null,
                      icon: Icon(Icons.skip_previous, color: theme.text),
                    ),
                    Expanded(
                      child: Tooltip(
                        message: l10n.novelChapterSlider,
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
                      tooltip: l10n.novelNextChapter,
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
                      l10n.novelChapterProgress(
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
                      () => _showReaderSettings(section: 0),
                      theme,
                    ),
                    _buildToolAction(
                      Icons.brightness_6,
                      l10n.novelAppearance,
                      () => _showReaderSettings(section: 1),
                      theme,
                    ),
                    _buildToolAction(
                      Icons.settings_outlined,
                      l10n.novelSettings,
                      () => _showReaderSettings(section: 2),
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
    _ReaderTheme theme,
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

  Widget _settingsLabel(String label, _ReaderTheme theme) {
    return Text(
      label,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: theme.text,
      ),
    );
  }

  Widget _stepButton(IconData icon, VoidCallback onTap, _ReaderTheme theme) {
    return IconButton.filledTonal(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      style: IconButton.styleFrom(
        foregroundColor: theme.text,
        backgroundColor: theme.surface,
      ),
    );
  }

  Widget _choiceChip(
    String label,
    bool selected,
    _ReaderTheme theme,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? theme.accent.withValues(alpha: 0.16)
              : theme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? theme.accent : Colors.transparent,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: selected ? theme.accent : theme.text,
              fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showReaderSettings({required int section}) async {
    final l10n = AppLocalizations.of(context);
    final theme = _theme;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: theme.background,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            void refresh() => setSheetState(() {});
            final title = switch (section) {
              0 => l10n.novelFont,
              1 => l10n.novelAppearance,
              _ => l10n.novelReaderSettings,
            };
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: theme.text.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: theme.text,
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (section == 0 || section == 2) ...[
                      _settingsLabel(l10n.novelFontSize, theme),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _stepButton(Icons.remove, () {
                            _changeFontSize(-2);
                            refresh();
                          }, theme),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Slider(
                              value: _fontSize,
                              min: NovelService.minFontSize,
                              max: NovelService.maxFontSize,
                              divisions:
                                  (NovelService.maxFontSize -
                                          NovelService.minFontSize)
                                      .round(),
                              onChanged: (value) {
                                _changeFontSize(value - _fontSize);
                                refresh();
                              },
                              activeColor: theme.accent,
                            ),
                          ),
                          const SizedBox(width: 12),
                          _stepButton(Icons.add, () {
                            _changeFontSize(2);
                            refresh();
                          }, theme),
                        ],
                      ),
                      const SizedBox(height: 20),
                      _settingsLabel(l10n.novelLineSpacing, theme),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          for (var i = 0; i < 3; i++)
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(right: i == 2 ? 0 : 8),
                                child: _choiceChip(
                                  [
                                    l10n.novelLineSpacingCompact,
                                    l10n.novelLineSpacingNormal,
                                    l10n.novelLineSpacingLoose,
                                  ][i],
                                  _lineSpacingIndex == i,
                                  theme,
                                  () {
                                    _changeLineSpacing(i);
                                    refresh();
                                  },
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                    if (section == 1 || section == 2) ...[
                      if (section == 2) const SizedBox(height: 24),
                      _settingsLabel(l10n.novelTheme, theme),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          for (var i = 0; i < _readerThemes.length; i++)
                            Padding(
                              padding: const EdgeInsets.only(right: 14),
                              child: GestureDetector(
                                onTap: () {
                                  _changeTheme(i);
                                  refresh();
                                },
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: _readerThemes[i].background,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: i == _themeIndex
                                          ? theme.accent
                                          : theme.text.withValues(alpha: 0.2),
                                      width: i == _themeIndex ? 3 : 1,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                    if (section == 2) ...[
                      const SizedBox(height: 28),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            _resetReaderSettings();
                            refresh();
                          },
                          icon: Icon(Icons.restart_alt, color: theme.text),
                          label: Text(
                            l10n.novelResetDefaults,
                            style: TextStyle(color: theme.text),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: theme.text.withValues(alpha: 0.3),
                            ),
                          ),
                        ),
                      ),
                    ],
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
