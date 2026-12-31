import 'dart:typed_data';

/// 可重排的文档。每个段落、图片和表格各占一个进度位置。
class ReadingDocument {
  const ReadingDocument({
    required this.sections,
    this.title,
    this.author,
    this.cover,
  });

  final List<ReadingSection> sections;
  final String? title;
  final String? author;
  final Uint8List? cover;
}

class ReadingSection {
  const ReadingSection({required this.title, required this.blocks});

  final String title;
  final List<ReadingBlock> blocks;
}

class ReadingBlock {
  const ReadingBlock({
    this.text = '',
    this.image,
    this.table,
    this.bold = false,
    this.italic = false,
  });

  final String text;
  final Uint8List? image;
  final List<List<String>>? table;
  final bool bold;
  final bool italic;
}
