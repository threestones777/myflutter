import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:material_ui/material_ui.dart';

import '../services/novel_service.dart';
import '../services/reading_document.dart';
import 'reader_settings.dart';
import 'reading_block_view.dart';

const double _padLeft = 22;
const double _padTop = 30;
const double _padRight = 22;
const double _padBottom = 58;
const double _titleGap = 18;
const double _paragraphExtraGap = 6;

/// 仿真翻页阅读器向外汇报的当前位置。
@immutable
class NovelCurlPosition {
  const NovelCurlPosition({
    required this.chapter,
    required this.sentence,
    required this.word,
    required this.chapterFraction,
  });

  final int chapter;
  final int sentence;
  final int word;

  /// 本章内的阅读进度（0-1）。
  final double chapterFraction;
}

/// 供阅读器页面调用仿真翻页阅读器的章节切换。
class NovelCurlReaderController {
  _NovelCurlReaderState? _state;

  void openChapter(int index, {bool atEnd = false}) {
    _state?.openChapter(index, atEnd: atEnd);
  }

  void _attach(_NovelCurlReaderState state) {
    _state = state;
  }

  void _detach(_NovelCurlReaderState state) {
    if (identical(_state, state)) {
      _state = null;
    }
  }
}

/// 逐页排版的阅读器。文档的覆盖翻页和仿真翻页共用相同的段落位置。
class NovelCurlReader extends StatefulWidget {
  const NovelCurlReader({
    super.key,
    required this.novel,
    required this.settings,
    required this.initialChapter,
    required this.initialSentence,
    required this.initialWord,
    required this.onPosition,
    required this.onToggleMenu,
    this.controller,
    this.emptyLabel,
    this.fontFamily,
  });

  final ParsedNovel novel;
  final ReaderSettings settings;
  final int initialChapter;
  final int initialSentence;
  final int initialWord;
  final ValueChanged<NovelCurlPosition> onPosition;
  final VoidCallback onToggleMenu;
  final NovelCurlReaderController? controller;

  /// 空章节时居中显示的提示文案。
  final String? emptyLabel;

  /// 已加载的系统字体族名；为空时使用默认字体。
  final String? fontFamily;

  @override
  State<NovelCurlReader> createState() => _NovelCurlReaderState();
}

class _NovelCurlReaderState extends State<NovelCurlReader>
    with SingleTickerProviderStateMixin {
  late int _chapter;
  late int _startSentence;
  late int _startWord;

  _LayoutSpec? _spec;
  final Map<int, _ChapterPaginator> _paginators = <int, _ChapterPaginator>{};
  _ChapterPaginator? _paginator;
  _Page? _page;
  int _pageIndex = 0;

  _CurlScene? _scene;
  double _p = 0;
  double _dragDx = 0;

  /// 0 未开始，1 向前翻，-1 向后翻，2 当前方向已到边界。
  int _dragDirection = 0;
  bool _animating = false;
  late final AnimationController _anim;
  int _animGeneration = 0;

  @override
  void initState() {
    super.initState();
    final count = widget.novel.chapters.length;
    _chapter = count == 0
        ? 0
        : widget.initialChapter.clamp(0, count - 1).toInt();
    _startSentence = widget.initialSentence;
    _startWord = widget.initialWord;
    _anim = AnimationController(vsync: this, value: 0)
      ..addListener(() {
        if (!mounted || _scene == null) {
          return;
        }
        setState(() => _p = _anim.value);
      });
    widget.controller?._attach(this);
  }

  @override
  void dispose() {
    widget.controller?._detach(this);
    _animGeneration++;
    _anim.dispose();
    super.dispose();
  }

  _ChapterPaginator _paginatorFor(int chapter) {
    final count = widget.novel.chapters.length;
    final safe = count == 0 ? 0 : chapter.clamp(0, count - 1).toInt();
    final cached = _paginators.remove(safe);
    if (cached != null) {
      _paginators[safe] = cached;
      return cached;
    }
    final novel = widget.novel;
    final paginator = _ChapterPaginator(
      chapterIndex: safe,
      spec: _spec!,
      title: novel.chapters.isEmpty ? '' : novel.chapters[safe].title,
      paragraphs: NovelService.chapterBlocks(novel, safe),
    );
    _paginators[safe] = paginator;
    while (_paginators.length > 4) {
      _paginators.remove(_paginators.keys.first);
    }
    return paginator;
  }

  void _ensureLayout(_LayoutSpec spec) {
    if (_spec == spec && _paginator != null) {
      return;
    }
    final preserve = _spec != null && _page != null;
    final sentence = preserve ? _page!.startSentence : _startSentence;
    final word = preserve ? _page!.startWord : _startWord;
    _stopMotion();
    _scene = null;
    _p = 0;
    _dragDirection = 0;
    _spec = spec;
    _paginators.clear();
    final paginator = _paginatorFor(_chapter);
    final index = paginator.pageIndexForPosition(sentence, word);
    _paginator = paginator;
    _pageIndex = index;
    _page = paginator.pageAt(index);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _notifyPosition();
      _warmNeighbors();
    });
  }

  void _stopMotion() {
    _animGeneration++;
    _animating = false;
    _anim.stop();
  }

  _PageRef? _currentRef() {
    final paginator = _paginator;
    final page = _page;
    if (paginator == null || page == null) {
      return null;
    }
    return _PageRef(
      chapter: _chapter,
      pageIndex: _pageIndex,
      paginator: paginator,
      page: page,
    );
  }

  _PageRef? _resolveNext(int chapter, int pageIndex) {
    final count = widget.novel.chapters.length;
    if (count == 0) {
      return null;
    }
    final paginator = _paginatorFor(chapter);
    final next = paginator.pageAt(pageIndex + 1);
    if (next != null) {
      return _PageRef(
        chapter: chapter,
        pageIndex: pageIndex + 1,
        paginator: paginator,
        page: next,
      );
    }
    for (var c = chapter + 1; c < count; c++) {
      final nextPaginator = _paginatorFor(c);
      final first = nextPaginator.pageAt(0);
      if (first != null) {
        return _PageRef(
          chapter: c,
          pageIndex: 0,
          paginator: nextPaginator,
          page: first,
        );
      }
    }
    return null;
  }

  _PageRef? _resolvePrevious(int chapter, int pageIndex) {
    final paginator = _paginatorFor(chapter);
    if (pageIndex > 0) {
      final previous = paginator.pageAt(pageIndex - 1);
      if (previous != null) {
        return _PageRef(
          chapter: chapter,
          pageIndex: pageIndex - 1,
          paginator: paginator,
          page: previous,
        );
      }
    }
    for (var c = chapter - 1; c >= 0; c--) {
      final previousPaginator = _paginatorFor(c);
      final last = previousPaginator.lastPageIndex();
      if (last != null) {
        final page = previousPaginator.pageAt(last);
        if (page != null) {
          return _PageRef(
            chapter: c,
            pageIndex: last,
            paginator: previousPaginator,
            page: page,
          );
        }
      }
    }
    return null;
  }

  _CurlScene? _buildForwardScene() {
    final current = _currentRef();
    if (current == null) {
      return null;
    }
    final next = _resolveNext(_chapter, _pageIndex);
    if (next == null) {
      return null;
    }
    return _CurlScene(forward: true, turn: current, under: next);
  }

  _CurlScene? _buildBackwardScene() {
    final current = _currentRef();
    if (current == null) {
      return null;
    }
    final previous = _resolvePrevious(_chapter, _pageIndex);
    if (previous == null) {
      return null;
    }
    return _CurlScene(forward: false, turn: previous, under: current);
  }

  void _notifyPosition() {
    final paginator = _paginator;
    final page = _page;
    if (paginator == null || page == null) {
      return;
    }
    widget.onPosition(
      NovelCurlPosition(
        chapter: _chapter,
        sentence: page.startSentence,
        word: page.startWord,
        chapterFraction: paginator.fractionAt(page),
      ),
    );
  }

  /// 预排版后续页面和下一章首页，翻页时不再临时排版。
  void _warmNeighbors() {
    if (!mounted || _scene != null || _spec == null) {
      return;
    }
    _resolveNext(_chapter, _pageIndex);
    if (_pageIndex > 0) {
      _paginator?.pageAt(_pageIndex - 1);
    }
  }

  void _applyRef(_PageRef ref) {
    _paginator = ref.paginator;
    _page = ref.page;
    _pageIndex = ref.pageIndex;
    _chapter = ref.chapter;
    setState(() {
      _scene = null;
      _p = 0;
      _dragDirection = 0;
    });
    _notifyPosition();
    _warmNeighbors();
  }

  void openChapter(int index, {bool atEnd = false}) {
    if (_spec == null) {
      return;
    }
    final count = widget.novel.chapters.length;
    if (count == 0) {
      return;
    }
    final target = index.clamp(0, count - 1).toInt();
    _stopMotion();
    _dragDirection = 0;
    final paginator = _paginatorFor(target);
    final pageIndex = atEnd ? (paginator.lastPageIndex() ?? 0) : 0;
    final page = paginator.pageAt(pageIndex);
    if (page == null) {
      return;
    }
    _paginator = paginator;
    _page = page;
    _pageIndex = pageIndex;
    _chapter = target;
    setState(() {
      _scene = null;
      _p = 0;
    });
    _notifyPosition();
    _warmNeighbors();
  }

  Future<void> _animateTo(double target, {required bool commit}) async {
    final scene = _scene;
    if (scene == null) {
      return;
    }
    final generation = ++_animGeneration;
    _animating = true;
    final distance = (target - _p).abs();
    final millis = widget.settings.pageTurnMode == 0
        ? (500 * distance).round().clamp(80, 500)
        : (140 + 240 * distance).round().clamp(140, 380);
    _anim.duration = Duration(milliseconds: millis);
    _anim.value = _p;
    try {
      await _anim
          .animateTo(
            target,
            duration: Duration(milliseconds: millis),
            curve: Curves.easeOutCubic,
          )
          .orCancel;
    } on TickerCanceled {
      return;
    }
    if (!mounted || generation != _animGeneration || _scene != scene) {
      return;
    }
    _animating = false;
    _finishScene(commit: commit);
  }

  void _finishScene({required bool commit}) {
    final scene = _scene;
    if (scene == null) {
      _animating = false;
      return;
    }
    final keepUnder = scene.forward == commit;
    final target = keepUnder ? scene.under : scene.turn;
    final unchanged =
        target.chapter == _chapter && target.pageIndex == _pageIndex;
    if (unchanged) {
      setState(() {
        _scene = null;
        _p = 0;
        _dragDirection = 0;
      });
      return;
    }
    _applyRef(target);
  }

  void _turnPage({required bool forward}) {
    if (_animating || _scene != null || _spec == null) {
      return;
    }
    final scene = forward ? _buildForwardScene() : _buildBackwardScene();
    if (scene == null) {
      return;
    }
    setState(() {
      _scene = scene;
      _p = forward ? 0.0 : 1.0;
      _dragDirection = 0;
    });
    unawaited(_animateTo(forward ? 1.0 : 0.0, commit: true));
  }

  void _handleTapUp(TapUpDetails details) {
    if (_animating || _scene != null) {
      return;
    }
    final spec = _spec;
    if (spec == null) {
      return;
    }
    final width = spec.width;
    if (width <= 0) {
      return;
    }
    final dx = details.localPosition.dx;
    if (dx < width / 3) {
      _turnPage(forward: false);
    } else if (dx > width * 2 / 3) {
      _turnPage(forward: true);
    } else {
      widget.onToggleMenu();
    }
  }

  void _handleDragStart(DragStartDetails details) {
    if (_animating) {
      return;
    }
    _dragDx = 0;
    _dragDirection = 0;
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (_animating || _dragDirection == 2) {
      return;
    }
    _dragDx += details.primaryDelta ?? 0;
    if (_dragDirection == 0) {
      if (_dragDx.abs() < 6) {
        return;
      }
      final forward = _dragDx < 0;
      final scene = forward ? _buildForwardScene() : _buildBackwardScene();
      if (scene == null) {
        _dragDirection = 2;
        return;
      }
      _dragDirection = forward ? 1 : -1;
      final width = _spec?.width ?? 0;
      final raw = width <= 0
          ? 0.0
          : (_dragDx.abs() / width).clamp(0.0, 1.0).toDouble();
      setState(() {
        _scene = scene;
        _p = forward ? raw : 1 - raw;
      });
      return;
    }
    final width = _spec?.width ?? 0;
    if (width <= 0) {
      return;
    }
    // 手指拖回起点时，不能把反方向的位移继续算作翻页距离。
    final raw = (-_dragDirection * _dragDx / width).clamp(0.0, 1.0);
    setState(() {
      _p = _dragDirection == 1 ? raw : 1 - raw;
    });
  }

  void _handleDragEnd(DragEndDetails details) {
    final scene = _scene;
    if (_animating || scene == null) {
      _dragDirection = 0;
      return;
    }
    final velocity = details.primaryVelocity ?? 0;
    final progress = scene.forward ? _p : 1 - _p;
    final toward = scene.forward ? velocity < 0 : velocity > 0;
    final threshold = widget.settings.pageTurnMode == 0 ? 0.5 : 0.3;
    final commit =
        progress >= threshold ||
        (toward && velocity.abs() > 380 && progress > 0.06);
    _dragDirection = 0;
    final target = scene.forward ? (commit ? 1.0 : 0.0) : (commit ? 0.0 : 1.0);
    unawaited(_animateTo(target, commit: commit));
  }

  void _handleDragCancel() {
    final scene = _scene;
    if (_animating || scene == null) {
      _dragDirection = 0;
      return;
    }
    _dragDirection = 0;
    unawaited(_animateTo(scene.forward ? 0.0 : 1.0, commit: false));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        if (!size.isFinite || size.isEmpty) {
          return const SizedBox.shrink();
        }
        final spec = _LayoutSpec(
          width: size.width,
          height: size.height,
          fontSize: widget.settings.fontSize,
          lineHeight: widget.settings.lineHeight,
          lineSpacing: widget.settings.lineSpacing,
          firstLineIndent: widget.settings.firstLineIndent,
          themeIndex: widget.settings.themeIndex,
          direction: Directionality.of(context),
          fontFamily: widget.fontFamily,
        );
        _ensureLayout(spec);
        final page = _page;
        if (page == null) {
          return ColoredBox(
            color: spec.theme.background,
            child: const SizedBox.expand(),
          );
        }
        final scene = _scene;
        final empty = _paginator?.paragraphs.isEmpty ?? false;
        final slide = widget.settings.pageTurnMode == 0;
        Widget surface(_Page page) =>
            _PageSurface(page: page, spec: spec, settings: widget.settings);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          dragStartBehavior: slide
              ? DragStartBehavior.down
              : DragStartBehavior.start,
          onTapUp: _handleTapUp,
          onHorizontalDragStart: _handleDragStart,
          onHorizontalDragUpdate: _handleDragUpdate,
          onHorizontalDragEnd: _handleDragEnd,
          onHorizontalDragCancel: _handleDragCancel,
          child: ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (scene == null)
                  surface(page)
                else ...[
                  IgnorePointer(child: surface(scene.under.page)),
                  if (slide)
                    Transform.translate(
                      offset: Offset(-size.width * _p, 0),
                      child: DecoratedBox(
                        decoration: const BoxDecoration(
                          boxShadow: [
                            BoxShadow(
                              color: Color(0x33000000),
                              spreadRadius: 0.2,
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        child: IgnorePointer(child: surface(scene.turn.page)),
                      ),
                    )
                  else ...[
                    ClipPath(
                      clipper: _FoldClipper(size: size, p: _p),
                      child: IgnorePointer(child: surface(scene.turn.page)),
                    ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _CurlOverlayPainter(p: _p, spec: spec),
                        ),
                      ),
                    ),
                  ],
                ],
                if (empty && widget.emptyLabel != null)
                  IgnorePointer(
                    child: Center(
                      child: Text(
                        widget.emptyLabel!,
                        style: TextStyle(
                          color: spec.theme.text.withValues(alpha: 0.6),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PageRef {
  _PageRef({
    required this.chapter,
    required this.pageIndex,
    required this.paginator,
    required this.page,
  });

  final int chapter;
  final int pageIndex;
  final _ChapterPaginator paginator;
  final _Page page;
}

class _CurlScene {
  _CurlScene({required this.forward, required this.turn, required this.under});

  final bool forward;
  final _PageRef turn;
  final _PageRef under;
}

@immutable
class _LayoutSpec {
  const _LayoutSpec({
    required this.width,
    required this.height,
    required this.fontSize,
    required this.lineHeight,
    required this.lineSpacing,
    required this.firstLineIndent,
    required this.themeIndex,
    required this.direction,
    this.fontFamily,
  });

  final double width;
  final double height;
  final double fontSize;
  final double lineHeight;
  final double lineSpacing;
  final bool firstLineIndent;
  final int themeIndex;
  final TextDirection direction;
  final String? fontFamily;

  ReaderTheme get theme => readerThemes[themeIndex];

  @override
  bool operator ==(Object other) {
    return other is _LayoutSpec &&
        other.width == width &&
        other.height == height &&
        other.fontSize == fontSize &&
        other.lineHeight == lineHeight &&
        other.lineSpacing == lineSpacing &&
        other.firstLineIndent == firstLineIndent &&
        other.themeIndex == themeIndex &&
        other.direction == direction &&
        other.fontFamily == fontFamily;
  }

  @override
  int get hashCode => Object.hash(
    width,
    height,
    fontSize,
    lineHeight,
    lineSpacing,
    firstLineIndent,
    themeIndex,
    direction,
    fontFamily,
  );
}

class _FirstLineLayout {
  _FirstLineLayout({
    required this.painter,
    required this.height,
    required this.end,
  });

  final TextPainter painter;
  final double height;
  final int end;
}

class _PageBlock {
  _PageBlock({
    required this.painter,
    required this.y,
    required this.height,
    required this.partial,
    this.xOffset = 0,
  }) : media = null;

  _PageBlock.media(this.media, this.y, this.height)
    : painter = null,
      partial = false,
      xOffset = 0;

  final TextPainter? painter;
  final ReadingBlock? media;
  final double y;
  final double height;
  final bool partial;
  final double xOffset;
}

class _Page {
  _Page({
    required this.index,
    required this.startSentence,
    required this.startWord,
    required this.blocks,
  });

  final int index;
  final int startSentence;
  final int startWord;
  final List<_PageBlock> blocks;
}

/// 按章节正文逐页排版：每次只生成请求到的那一页，避免整章一次性排版卡顿。
class _ChapterPaginator {
  _ChapterPaginator({
    required this.chapterIndex,
    required this.spec,
    required this.title,
    required this.paragraphs,
  });

  final int chapterIndex;
  final _LayoutSpec spec;
  final String title;
  final List<ReadingBlock> paragraphs;

  final List<_Page> _pages = <_Page>[];
  int _cursorSentence = 0;
  int _cursorWord = 0;
  bool _done = false;

  static const int _indentCharCount = 2;

  double get _contentWidth => math.max(1, spec.width - _padLeft - _padRight);
  double get _contentHeight => math.max(1, spec.height - _padTop - _padBottom);

  ReaderTheme get _theme => spec.theme;

  TextStyle get _bodyStyle => TextStyle(
    color: _theme.text,
    fontFamily: spec.fontFamily,
    fontSize: spec.fontSize,
    fontWeight: paragraphs[_cursorSentence].bold ? FontWeight.bold : null,
    fontStyle: paragraphs[_cursorSentence].italic ? FontStyle.italic : null,
    height: spec.lineHeight,
  );

  TextStyle get _titleStyle => TextStyle(
    color: _theme.text,
    fontFamily: spec.fontFamily,
    fontSize: spec.fontSize + 6,
    fontWeight: FontWeight.w700,
    height: 1.4,
  );

  TextPainter _layout(String text, TextStyle style, TextAlign align) {
    return _layoutWidth(text, style, align, _contentWidth);
  }

  TextPainter _layoutWidth(
    String text,
    TextStyle style,
    TextAlign align,
    double maxWidth,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: spec.direction,
      textAlign: align,
      strutStyle: StrutStyle(
        fontFamily: style.fontFamily,
        fontSize: style.fontSize,
        height: style.height,
        forceStrutHeight: true,
      ),
    )..layout(maxWidth: maxWidth);
    return painter;
  }

  /// 段首前两字留空单独排版：TextPainter 在两端对齐时会吞掉行首空白，
  /// 所以把首行按缩进后的宽度排版并整体右移，后续行仍按整行宽度两端对齐。
  _FirstLineLayout? _layoutIndentedFirstLine(String paragraph) {
    if (paragraph.isEmpty) {
      return null;
    }
    final indent = spec.fontSize * _indentCharCount;
    final lineWidth = math.max(_contentWidth - indent, _contentWidth * 0.3);
    final probe = _layoutWidth(
      paragraph,
      _bodyStyle,
      TextAlign.left,
      lineWidth,
    );
    final metrics = probe.computeLineMetrics();
    if (metrics.isEmpty) {
      return null;
    }
    var end = paragraph.length;
    if (metrics.length > 1) {
      final second = metrics[1];
      final midY = second.baseline - second.ascent / 2;
      end = probe
          .getPositionForOffset(Offset(0.1, midY))
          .offset
          .clamp(1, paragraph.length)
          .toInt();
    }
    var lineText = paragraph.substring(0, end);
    var painter = _layoutWidth(lineText, _bodyStyle, TextAlign.left, lineWidth);
    var lineMetrics = painter.computeLineMetrics();
    // 英文在行尾吞掉空格时偶尔会多出空行，收紧到确实只有一行。
    while (lineMetrics.length > 1 && end > 1) {
      end--;
      lineText = paragraph.substring(0, end);
      painter = _layoutWidth(lineText, _bodyStyle, TextAlign.left, lineWidth);
      lineMetrics = painter.computeLineMetrics();
    }
    if (lineMetrics.isEmpty) {
      return null;
    }
    final first = lineMetrics.first;
    return _FirstLineLayout(
      painter: painter,
      height: first.baseline + first.descent,
      end: end,
    );
  }

  void _generateNext() {
    if (_done) {
      return;
    }
    if (paragraphs.isEmpty) {
      if (_pages.isNotEmpty) {
        _done = true;
        return;
      }
      _pages.add(
        _Page(
          index: 0,
          startSentence: 0,
          startWord: 0,
          blocks: const <_PageBlock>[],
        ),
      );
      _done = true;
      return;
    }
    if (_pages.isNotEmpty && _cursorSentence >= paragraphs.length) {
      _done = true;
      return;
    }
    final pageIndex = _pages.length;
    final startSentence = _cursorSentence
        .clamp(0, paragraphs.length - 1)
        .toInt();
    final startWord = _cursorWord;
    final blocks = <_PageBlock>[];
    final contentHeight = _contentHeight;
    var y = 0.0;
    if (pageIndex == 0 && title.isNotEmpty) {
      final painter = _layout(title, _titleStyle, TextAlign.left);
      blocks.add(
        _PageBlock(
          painter: painter,
          y: y,
          height: painter.height,
          partial: false,
        ),
      );
      y += painter.height + _titleGap;
    }
    var guard = 0;
    while (_cursorSentence < paragraphs.length && guard++ < 2000) {
      final remaining = contentHeight - y;
      if (remaining <= 0.5) {
        break;
      }
      final block = paragraphs[_cursorSentence];
      if (block.image != null || block.table != null) {
        // 章首媒体随标题一起缩放，避免横屏时多出一张进度相同的标题页。
        // 后续媒体整块放置，空间不足时移至下一页。
        final height = math.min(
          ReadingBlockView.previewHeight(block, _contentWidth),
          _cursorSentence == 0 ? remaining : _contentHeight,
        );
        if (height > remaining && blocks.isNotEmpty) break;
        blocks.add(_PageBlock.media(block, y, height));
        _advanceParagraph();
        y += height + spec.lineSpacing + _paragraphExtraGap;
        continue;
      }
      final paragraph = block.text;
      if (_cursorWord > paragraph.length) {
        _cursorWord = paragraph.length;
      }
      if (paragraph.substring(_cursorWord).trim().isEmpty) {
        _cursorSentence++;
        _cursorWord = 0;
        continue;
      }
      if (_cursorWord == 0 && spec.firstLineIndent) {
        final firstLine = _layoutIndentedFirstLine(paragraph);
        if (firstLine == null) {
          _advanceParagraph();
          continue;
        }
        if (firstLine.height > remaining + 0.5 && blocks.isNotEmpty) {
          break;
        }
        blocks.add(
          _PageBlock(
            painter: firstLine.painter,
            y: y,
            height: firstLine.height,
            partial: firstLine.end < paragraph.length,
            xOffset: spec.fontSize * _indentCharCount,
          ),
        );
        y += firstLine.height;
        if (firstLine.end >= paragraph.length) {
          _cursorSentence++;
          _cursorWord = 0;
          if (_cursorSentence < paragraphs.length) {
            final gap = spec.lineSpacing + _paragraphExtraGap;
            if (y + gap < contentHeight - 0.5) {
              y += gap;
              continue;
            }
          }
          continue;
        }
        _cursorWord = firstLine.end;
        continue;
      }
      final remainingText = paragraph.substring(_cursorWord);
      final text = remainingText;
      final painter = _layout(text, _bodyStyle, TextAlign.justify);
      final metrics = painter.computeLineMetrics();
      if (metrics.isEmpty) {
        _advanceParagraph();
        continue;
      }
      final last = metrics.last;
      final totalHeight = last.baseline + last.descent;
      if (totalHeight <= remaining + 0.5) {
        blocks.add(
          _PageBlock(
            painter: painter,
            y: y,
            height: totalHeight,
            partial: false,
          ),
        );
        y += totalHeight;
        _cursorSentence++;
        _cursorWord = 0;
        if (_cursorSentence < paragraphs.length) {
          final gap = spec.lineSpacing + _paragraphExtraGap;
          if (y + gap < contentHeight - 0.5) {
            y += gap;
            continue;
          }
        }
        continue;
      }
      var fitLines = 0;
      var fitHeight = 0.0;
      for (var i = 0; i < metrics.length; i++) {
        final line = metrics[i];
        final bottom = line.baseline + line.descent;
        if (bottom <= remaining + 0.5) {
          fitLines = i + 1;
          fitHeight = bottom;
        } else {
          break;
        }
      }
      if (fitLines == 0) {
        if (blocks.isEmpty) {
          fitLines = 1;
          fitHeight = metrics.first.baseline + metrics.first.descent;
        } else {
          break;
        }
      }
      int splitOffset;
      if (fitLines >= metrics.length) {
        splitOffset = text.length;
      } else {
        final line = metrics[fitLines];
        final midY = line.baseline - line.ascent / 2;
        splitOffset = painter
            .getPositionForOffset(Offset(0.1, midY))
            .offset
            .clamp(0, text.length);
      }
      if (splitOffset <= 0) {
        splitOffset = text.length;
      }
      final contentSplit = splitOffset.clamp(0, remainingText.length).toInt();
      final partial = contentSplit < remainingText.length;
      blocks.add(
        _PageBlock(painter: painter, y: y, height: fitHeight, partial: partial),
      );
      final nextWord = _cursorWord + contentSplit;
      if (nextWord >= paragraph.length) {
        _cursorSentence++;
        _cursorWord = 0;
      } else {
        _cursorWord = nextWord;
      }
      break;
    }
    if (blocks.isEmpty &&
        startSentence == _cursorSentence &&
        startWord == _cursorWord) {
      if (_cursorSentence < paragraphs.length) {
        _advanceParagraph();
      } else {
        _done = true;
        return;
      }
    }
    _pages.add(
      _Page(
        index: pageIndex,
        startSentence: startSentence,
        startWord: startWord,
        blocks: blocks,
      ),
    );
    if (_cursorSentence >= paragraphs.length) {
      _done = true;
    }
  }

  void _advanceParagraph() {
    _cursorSentence++;
    _cursorWord = 0;
  }

  _Page? pageAt(int index) {
    if (index < 0) {
      return null;
    }
    while (_pages.length <= index && !_done) {
      _generateNext();
    }
    return index < _pages.length ? _pages[index] : null;
  }

  int? lastPageIndex() {
    while (!_done) {
      _generateNext();
    }
    return _pages.isEmpty ? null : _pages.length - 1;
  }

  int pageIndexForPosition(int sentence, int word) {
    if (paragraphs.isEmpty) {
      return 0;
    }
    final targetSentence = sentence.clamp(0, paragraphs.length - 1).toInt();
    var index = 0;
    while (true) {
      final current = pageAt(index);
      if (current == null) {
        final last = lastPageIndex();
        return last ?? 0;
      }
      final next = pageAt(index + 1);
      if (next == null) {
        return index;
      }
      if (targetSentence < next.startSentence ||
          (targetSentence == next.startSentence && word < next.startWord)) {
        return index;
      }
      index++;
    }
  }

  double fractionAt(_Page page) {
    final total = paragraphs.length;
    if (total == 0) {
      return 0;
    }
    final sentence = page.startSentence.clamp(0, total - 1).toInt();
    final length = paragraphs[sentence].text.length;
    final word = length == 0
        ? 0.0
        : (page.startWord / length).clamp(0.0, 0.999).toDouble();
    return ((sentence + word) / total).clamp(0.0, 1.0).toDouble();
  }
}

class _PageSurface extends StatelessWidget {
  const _PageSurface({
    required this.page,
    required this.spec,
    required this.settings,
  });

  final _Page page;
  final _LayoutSpec spec;
  final ReaderSettings settings;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox.expand(
        child: CustomPaint(
          painter: _PagePainter(page: page, spec: spec),
          child: Stack(
            children: [
              for (final block in page.blocks)
                if (block.media case final media?)
                  Positioned(
                    top: _padTop + block.y,
                    left: _padLeft,
                    right: _padRight,
                    height: block.height,
                    child: ReadingBlockView(
                      block: media,
                      settings: settings,
                      fontFamily: spec.fontFamily,
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PagePainter extends CustomPainter {
  _PagePainter({required this.page, required this.spec});

  final _Page page;
  final _LayoutSpec spec;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = spec.theme.background);
    final contentWidth = spec.width - _padLeft - _padRight;
    canvas.save();
    canvas.translate(_padLeft, _padTop);
    for (final block in page.blocks) {
      final painter = block.painter;
      if (painter == null) continue;
      canvas.save();
      canvas.clipRect(
        Rect.fromLTWH(
          block.xOffset,
          block.y,
          contentWidth - block.xOffset + 1,
          block.height + 0.5,
        ),
      );
      painter.paint(canvas, Offset(block.xOffset, block.y));
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PagePainter oldDelegate) {
    return oldDelegate.page != page || oldDelegate.spec != spec;
  }
}

/// 仿真卷页几何：把页面卷到半径固定的圆柱面上，用斜置折线从右下角卷向左侧。
class _CurlGeometry {
  _CurlGeometry._({
    required this.size,
    required this.tilt,
    required this.maxX,
    required this.maxY,
    required this.span,
    required this.totalAngle,
    required this.foldX,
    required this.theta,
    required this.radius,
    required this.flapWidth,
  });

  factory _CurlGeometry(Size size, double p) {
    const tilt = 0.17;
    const totalAngle = math.pi * 1.5;
    final cosT = math.cos(tilt);
    final sinT = math.sin(tilt);
    final maxX = (size.width / 2) * cosT + (size.height / 2) * sinT;
    final maxY = (size.width / 2) * sinT + (size.height / 2) * cosT;
    final span = maxX * 2;
    final radius = span / totalAngle;
    final foldX = maxX - span * p;
    final theta = totalAngle * p;
    final flapWidth = theta <= math.pi / 2 ? radius * math.sin(theta) : radius;
    return _CurlGeometry._(
      size: size,
      tilt: tilt,
      maxX: maxX,
      maxY: maxY,
      span: span,
      totalAngle: totalAngle,
      foldX: foldX,
      theta: theta,
      radius: radius,
      flapWidth: flapWidth,
    );
  }

  final Size size;
  final double tilt;
  final double maxX;
  final double maxY;
  final double span;
  final double totalAngle;
  final double foldX;
  final double theta;
  final double radius;
  final double flapWidth;

  Offset localToScreen(Offset local) {
    final cosT = math.cos(tilt);
    final sinT = math.sin(tilt);
    return Offset(
      size.width / 2 + local.dx * cosT - local.dy * sinT,
      size.height / 2 + local.dx * sinT + local.dy * cosT,
    );
  }
}

class _FoldClipper extends CustomClipper<Path> {
  _FoldClipper({required this.size, required this.p});

  final Size size;
  final double p;

  @override
  Path getClip(Size _) {
    if (p <= 0.0001) {
      return Path()..addRect(Offset.zero & size);
    }
    if (p >= 0.9999) {
      return Path();
    }
    final geo = _CurlGeometry(size, p);
    final far = size.longestSide * 3;
    final cosT = math.cos(geo.tilt);
    final sinT = math.sin(geo.tilt);
    final a = geo.localToScreen(Offset(geo.foldX, -far));
    final b = geo.localToScreen(Offset(geo.foldX, far));
    final left = Offset(-cosT * far, -sinT * far);
    return Path()
      ..moveTo(a.dx + left.dx, a.dy + left.dy)
      ..lineTo(b.dx + left.dx, b.dy + left.dy)
      ..lineTo(b.dx, b.dy)
      ..lineTo(a.dx, a.dy)
      ..close();
  }

  @override
  bool shouldReclip(covariant _FoldClipper oldClipper) {
    return oldClipper.p != p || oldClipper.size != size;
  }
}

class _CurlOverlayPainter extends CustomPainter {
  _CurlOverlayPainter({required this.p, required this.spec});

  final double p;
  final _LayoutSpec spec;

  @override
  void paint(Canvas canvas, Size size) {
    if (p <= 0.0005 || p >= 0.9995) {
      return;
    }
    final theme = spec.theme;
    final paper = theme.background;
    final isDark = paper.computeLuminance() < 0.35;
    final geo = _CurlGeometry(size, p.clamp(0.0, 1.0));
    final halfY = geo.maxY + 24;
    final shadowWidth = math.min(38.0, size.width * 0.1);

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(geo.tilt);

    // 卷起页面投到下一页上的折痕阴影。
    _horizontalGradient(
      canvas,
      Rect.fromLTRB(geo.foldX, -halfY, geo.foldX + shadowWidth, halfY),
      <Color>[
        Colors.black.withValues(alpha: isDark ? 0.42 : 0.26),
        Colors.black.withValues(alpha: 0),
      ],
      const <double>[0.0, 1.0],
    );

    // 折线左侧页面弯折处的环境暗部。
    _horizontalGradient(
      canvas,
      Rect.fromLTRB(geo.foldX - 24, -halfY, geo.foldX, halfY),
      <Color>[
        Colors.black.withValues(alpha: 0),
        Colors.black.withValues(alpha: isDark ? 0.18 : 0.08),
        Colors.black.withValues(alpha: isDark ? 0.42 : 0.26),
      ],
      const <double>[0.0, 0.72, 1.0],
    );

    if (geo.flapWidth > 0.5) {
      final left = geo.foldX - geo.flapWidth;
      final outerShadow = math.min(18.0, geo.flapWidth * 0.6);
      // 翻起的纸背在下方页面上留下的窄阴影。
      _horizontalGradient(
        canvas,
        Rect.fromLTRB(left - outerShadow, -halfY, left, halfY),
        <Color>[
          Colors.black.withValues(alpha: 0),
          Colors.black.withValues(alpha: isDark ? 0.36 : 0.22),
        ],
        const <double>[0.0, 1.0],
      );

      final edge = Color.lerp(paper, Colors.black, isDark ? 0.34 : 0.24)!;
      final softEdge = Color.lerp(paper, Colors.black, isDark ? 0.12 : 0.09)!;
      final highlight = Color.lerp(paper, Colors.white, isDark ? 0.12 : 0.34)!;
      final bright = Color.lerp(paper, Colors.white, isDark ? 0.20 : 0.56)!;
      final crease = Color.lerp(paper, Colors.black, isDark ? 0.34 : 0.24)!;
      final flapRect = Rect.fromLTRB(left, -halfY, geo.foldX, halfY);
      _horizontalGradient(
        canvas,
        flapRect,
        <Color>[edge, softEdge, bright, highlight, softEdge, crease],
        const <double>[0.0, 0.08, 0.28, 0.54, 0.84, 1.0],
      );
      // 纸卷上下两端的轻微压暗，增加立体感。
      _verticalGradient(
        canvas,
        flapRect,
        <Color>[
          Colors.black.withValues(alpha: isDark ? 0.20 : 0.10),
          Colors.black.withValues(alpha: 0),
          Colors.black.withValues(alpha: 0),
          Colors.black.withValues(alpha: isDark ? 0.24 : 0.15),
        ],
        const <double>[0.0, 0.14, 0.86, 1.0],
      );
      // 卷起纸张外沿的高光与折痕处的暗线。
      canvas.drawLine(
        Offset(left + 0.7, -halfY),
        Offset(left + 0.7, halfY),
        Paint()
          ..color = Colors.white.withValues(alpha: isDark ? 0.20 : 0.42)
          ..strokeWidth = 1.2,
      );
      canvas.drawLine(
        Offset(geo.foldX - 0.5, -halfY),
        Offset(geo.foldX - 0.5, halfY),
        Paint()
          ..color = Colors.black.withValues(alpha: isDark ? 0.4 : 0.2)
          ..strokeWidth = 1.0,
      );
    }
    canvas.restore();
  }

  void _horizontalGradient(
    Canvas canvas,
    Rect rect,
    List<Color> colors,
    List<double> stops,
  ) {
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: colors,
        stops: stops,
      ).createShader(rect);
    canvas.drawRect(rect, paint);
  }

  void _verticalGradient(
    Canvas canvas,
    Rect rect,
    List<Color> colors,
    List<double> stops,
  ) {
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: colors,
        stops: stops,
      ).createShader(rect);
    canvas.drawRect(rect, paint);
  }

  @override
  bool shouldRepaint(covariant _CurlOverlayPainter oldDelegate) {
    return oldDelegate.p != p || oldDelegate.spec != spec;
  }
}
