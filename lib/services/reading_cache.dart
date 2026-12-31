import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'book_format.dart';
import 'novel_file_store.dart';
import 'office_book_parser.dart';
import 'pdf_book.dart';
import 'reading_document.dart';

/// 原始文件是唯一数据源。二进制缓存保留图片字节，避免将大图转成 Base64。
const _codec = StandardMessageCodec();

Uint8List _encodeDocument(ReadingDocument doc) => Uint8List.sublistView(
  _codec.encodeMessage([
    doc.title,
    doc.author,
    doc.cover,
    for (final section in doc.sections)
      [
        section.title,
        for (final block in section.blocks)
          [block.text, block.image, block.table, block.bold, block.italic],
      ],
  ])!,
);

ReadingDocument _decodeDocument(Uint8List data) {
  final fields = _codec.decodeMessage(ByteData.sublistView(data)) as List;
  return ReadingDocument(
    title: fields[0] as String?,
    author: fields[1] as String?,
    cover: fields[2] as Uint8List?,
    sections: [
      for (final section in fields.skip(3).cast<List>())
        ReadingSection(
          title: section.first as String,
          blocks: [
            for (final block in section.skip(1).cast<List>())
              ReadingBlock(
                text: block[0] as String,
                image: block[1] as Uint8List?,
                table: (block[2] as List?)
                    ?.cast<List>()
                    .map((row) => row.cast<String>().toList())
                    .toList(),
                bold: block[3] as bool,
                italic: block[4] as bool,
              ),
          ],
        ),
    ],
  );
}

Future<ReadingDocument> loadReadingDocument(
  String path,
  BookFormat format,
) async {
  final cached = await NovelFileStore.readCache(path, 'body');
  if (cached != null) {
    try {
      return await compute(_decodeDocument, cached);
    } on Object {
      // 旧版本或未写完的缓存，重新解析。
    }
  }
  final ReadingDocument document;
  if (format == BookFormat.pdf) {
    document = await parsePdf(path);
  } else {
    final bytes = await NovelFileStore.readBytes(path);
    document = await compute(
      format == BookFormat.epub ? parseEpub : parseDocx,
      bytes,
    );
  }
  final data = await compute(_encodeDocument, document);
  await NovelFileStore.writeCache(path, 'body', data);
  return document;
}

/// 书架只读封面和书目信息，不为每本书反序列化整篇正文。
Future<ReadingDocument> readBookInfo(String path, BookFormat format) async {
  final cached = await NovelFileStore.readCache(path, 'info');
  if (cached != null) {
    try {
      return _decodeDocument(cached);
    } on Object {
      // 元数据也可直接由原件重建。
    }
  }
  final ReadingDocument info;
  if (format == BookFormat.pdf) {
    info = ReadingDocument(sections: const [], cover: await pdfCover(path));
  } else {
    final doc = await loadReadingDocument(path, format);
    info = ReadingDocument(
      sections: const [],
      title: doc.title,
      author: doc.author,
      cover: format == BookFormat.epub ? doc.cover : null,
    );
  }
  await NovelFileStore.writeCache(path, 'info', _encodeDocument(info));
  return info;
}
