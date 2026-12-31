import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:pdfrx/pdfrx.dart';

import 'reading_document.dart';

/// 原版目录与文字重排共用 PDF 的物理页码（从 1 开始）。
Future<List<PdfOutlineNode>> pdfOutline(PdfDocument document) async {
  final entries = <PdfOutlineNode>[];
  try {
    final stack = (await document.loadOutline()).reversed.toList();
    while (stack.isNotEmpty) {
      final node = stack.removeLast();
      final page = node.dest?.pageNumber ?? 0;
      if (page >= 1 &&
          page <= document.pages.length &&
          node.title.trim().isNotEmpty) {
        entries.add(node);
      }
      stack.addAll(node.children.reversed);
    }
  } on Exception {
    // PDF 内的书签树可能损坏，正文和按页跳转仍可使用。
  }
  return entries;
}

/// PDFium 在后台提取文字并分析阅读顺序。逐页处理，避免同时保留全书字形坐标。
Future<ReadingDocument> parsePdf(String path) async {
  await pdfrxFlutterInitialize();
  final document = await PdfDocument.openFile(path);
  try {
    final titles = <int, String>{};
    for (final node in await pdfOutline(document)) {
      titles.putIfAbsent(node.dest!.pageNumber, () => node.title.trim());
    }
    final sections = <ReadingSection>[];
    for (final page in document.pages) {
      final text = await page.loadSearchText();
      // 图片页保留空节，确保从两种阅读模式切换时页码始终一一对应。
      sections.add(
        ReadingSection(
          title: titles[page.pageNumber] ?? page.pageNumber.toString(),
          blocks: _paragraphs(text ?? ''),
        ),
      );
    }
    return ReadingDocument(sections: sections);
  } finally {
    await document.dispose();
  }
}

final _sentenceEnd = RegExp(r'[。！？；：.!?:;”」』]$');
final _listItem = RegExp(r'^(?:[•·●◆▪■]|[(（]?\d+[)）.、]|第.{1,8}[章节])');
final _latinEnd = RegExp(r'[A-Za-z0-9]$');
final _latinStart = RegExp(r'^[A-Za-z0-9]');

/// 合并正文中的印刷换行，保留标题、列表、新段落和中英文单词间距。
List<ReadingBlock> _paragraphs(String text) {
  final result = <ReadingBlock>[];
  final current = StringBuffer();
  void flush() {
    if (current.isEmpty) return;
    result.add(ReadingBlock(text: current.toString()));
    current.clear();
  }

  var previous = '';
  for (final raw in text.replaceAll('\r\n', '\n').split(RegExp(r'[\r\n]'))) {
    final line = raw.trim();
    if (line.isEmpty) {
      flush();
      continue;
    }
    if (previous.length < 20 ||
        _sentenceEnd.hasMatch(previous) ||
        _listItem.hasMatch(line) ||
        raw.startsWith('  ') ||
        raw.startsWith('　')) {
      flush();
    } else if (current.isNotEmpty &&
        _latinEnd.hasMatch(previous) &&
        _latinStart.hasMatch(line)) {
      current.write(' ');
    }
    current.write(line);
    previous = line;
  }
  flush();
  return result;
}

/// 只渲染首张缩略图，限制长边像素以控制书架内存。
Future<Uint8List?> pdfCover(String path) async {
  await pdfrxFlutterInitialize();
  final document = await PdfDocument.openFile(
    path,
    useProgressiveLoading: true,
  );
  try {
    if (document.pages.isEmpty) return null;
    final first = document.pages.first;
    final scale = 480 / math.max(first.width, first.height);
    if (!scale.isFinite || scale <= 0) return null;
    final image = await first.renderForDisplay(
      fullWidth: math.max(1.0, first.width * scale),
      fullHeight: math.max(1.0, first.height * scale),
      priority: PdfPageRenderPriority.low,
    );
    if (image == null) return null;
    try {
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      return png == null ? null : Uint8List.sublistView(png);
    } finally {
      image.dispose();
    }
  } finally {
    await document.dispose();
  }
}
