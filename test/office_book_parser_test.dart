import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/services/office_book_parser.dart';

Uint8List _zip(Map<String, String> files) {
  final archive = Archive();
  files.forEach((path, contents) {
    archive.add(ArchiveFile.bytes(path, utf8.encode(contents)));
  });
  return ZipEncoder().encodeBytes(archive);
}

const _container =
    '<container><rootfiles><rootfile full-path="OPS/book.opf"/></rootfiles></container>';

void main() {
  test('EPUB 无目录时保留插图页和短首段，只省略独立封面页', () {
    final document = parseEpub(
      _zip({
        'META-INF/container.xml': _container,
        'OPS/book.opf': '''
        <package><metadata><meta name="cover" content="bookCover"/></metadata>
        <manifest>
          <item id="bookCover" href="cover.jpg"/>
          <item id="front" href="cover.xhtml"/>
          <item id="picture" href="illustration.xhtml"/>
          <item id="text" href="text.xhtml"/>
        </manifest>
        <spine><itemref idref="front"/><itemref idref="picture"/><itemref idref="text"/></spine></package>''',
        'OPS/cover.xhtml': '<img src="cover.jpg"/>',
        'OPS/illustration.xhtml': '<img src="photo.jpg"/>',
        'OPS/text.xhtml': '<p>首段</p><p>下段</p>',
        'OPS/cover.jpg': 'cover',
        'OPS/photo.jpg': 'photo',
      }),
    );
    expect(document.cover, utf8.encode('cover'));
    expect(document.sections, hasLength(2));
    expect(document.sections.first.blocks.single.image, utf8.encode('photo'));
    expect(document.sections.last.blocks.map((b) => b.text), ['首段', '下段']);
  });

  test('EPUB3 依照 spine 和目录锚点拆章，保留本地图片和表格', () {
    final document = parseEpub(
      _zip({
        'META-INF/container.xml': _container,
        'OPS/book.opf': '''
        <package><metadata><dc:title>样书</dc:title><dc:creator>甲</dc:creator></metadata>
        <manifest>
          <item id="nav" href="nav.xhtml" properties="nav"/>
          <item id="b" href="b.xhtml"/>
          <item id="a" href="text/a.xhtml"/>
          <item id="cover" href="img/c.jpg" properties="cover-image"/>
        </manifest><spine><itemref idref="a"/><itemref idref="b"/></spine></package>''',
        'OPS/nav.xhtml': '''
        <nav epub:type="toc"><ol>
          <li><a href="text/a.xhtml#start">序</a></li>
          <li><a href="text/a.xhtml#part">第一回</a></li>
          <li><a href="b.xhtml">第二回</a></li>
        </ol></nav>''',
        'OPS/text/a.xhtml': '''
        <h1 id="start">序</h1><p>离线<strong>阅读</strong>。</p>
        <div id="part"><h2>第一回</h2><p>上<br/>下</p>
        <img src="../img/a%20b.png"/><img src="https://invalid.example/a.png"/>
        <script>never()</script></div>''',
        'OPS/b.xhtml': '<table><tr><th>甲</th><td>乙</td></tr></table>',
        'OPS/img/c.jpg': 'cover',
        'OPS/img/a b.png': 'image',
      }),
    );
    expect(document.title, '样书');
    expect(document.author, '甲');
    expect(document.cover, utf8.encode('cover'));
    expect(document.sections.map((s) => s.title), ['序', '第一回', '第二回']);
    expect(document.sections.first.blocks.single.text, '离线阅读。');
    expect(document.sections[1].blocks.map((b) => b.text), ['上', '下', '']);
    expect(document.sections[1].blocks.last.image, utf8.encode('image'));
    expect(document.sections.last.blocks.single.table, [
      ['甲', '乙'],
    ]);
  });

  test('EPUB2 从 NCX 读取章节名，跨文件顺序以 spine 为准', () {
    final document = parseEpub(
      _zip({
        'META-INF/container.xml': _container,
        'OPS/book.opf': '''
        <package><manifest><item id="toc" href="meta/a.ncx"/>
          <item id="b" href="b.xhtml"/><item id="a" href="a.xhtml"/>
        </manifest><spine toc="toc"><itemref idref="b"/><itemref idref="a"/></spine></package>''',
        'OPS/meta/a.ncx': '''
        <ncx><navMap><navPoint><navLabel><text>后</text></navLabel><content src="../a.xhtml"/></navPoint>
        <navPoint><navLabel><text>前</text></navLabel><content src="../b.xhtml"/></navPoint></navMap></ncx>''',
        'OPS/a.xhtml': '<p>乙</p>',
        'OPS/b.xhtml': '<p>甲</p>',
      }),
    );
    expect(document.sections.map((s) => s.title), ['前', '后']);
    expect(document.sections.map((s) => s.blocks.single.text), ['甲', '乙']);
  });

  test('DOCX 保留标题、分段、样式、表内图片，忽略远程关系', () {
    final document = parseDocx(
      _zip({
        'word/document.xml': '''
        <w:document><w:body>
          <w:p><w:pPr><w:pStyle w:val="Heading1"/></w:pPr><w:r><w:t>开篇</w:t></w:r></w:p>
          <w:p><w:r><w:rPr><w:b/><w:i/></w:rPr><w:t>开</w:t><w:t>始</w:t><w:br/><w:t>继续</w:t></w:r></w:p>
          <w:p><w:pPr><w:outlineLvl w:val="1"/></w:pPr><w:r><w:t>次章</w:t></w:r></w:p>
          <w:tbl><w:tr>
            <w:tc><w:p><w:r><w:t>A</w:t></w:r></w:p></w:tc>
            <w:tc><w:p><w:r><w:t>B</w:t><w:drawing><a:blip r:embed="img"/></w:drawing></w:r></w:p></w:tc>
          </w:tr></w:tbl>
          <w:p><w:r><a:blip r:embed="outside"/></w:r></w:p>
        </w:body></w:document>''',
        'word/_rels/document.xml.rels': '''
        <Relationships>
          <Relationship Id="img" Target="media/image.png"/>
          <Relationship Id="outside" TargetMode="External" Target="media/secret.png"/>
        </Relationships>''',
        'word/media/image.png': 'inside',
        'word/media/secret.png': 'forbidden',
      }),
    );
    expect(document.sections.map((s) => s.title), ['开篇', '次章']);
    final first = document.sections.first.blocks;
    expect(first.map((b) => b.text), ['开始', '继续']);
    expect(first.first.bold, isTrue);
    expect(first.first.italic, isTrue);
    final second = document.sections.last.blocks;
    expect(second, hasLength(2));
    expect(second.first.table, [
      ['A', 'B'],
    ]);
    expect(second.last.image, utf8.encode('inside'));
  });

  test('非法 ZIP、缺失正文和异常 XML 会给出格式错误', () {
    for (final parser in [parseDocx, parseEpub]) {
      expect(() => parser(Uint8List(4)), throwsFormatException);
      expect(() => parser(_zip({'file': 'not a book'})), throwsFormatException);
    }
    expect(
      () => parseDocx(_zip({'word/document.xml': '<w:document>'})),
      throwsFormatException,
    );
    expect(
      () => parseDocx(
        _zip({'word/document.xml': '<w:document><w:body/></w:document>'}),
      ),
      throwsFormatException,
    );
  });

  // 本地使用原始文档回归，未检入的样本不会影响 CI。
  const sampleCounts = {'卡台阿里云服务器采购 .docx': (1, 6), '中新信托官网设计文档.docx': (9, 0)};
  for (final sample in sampleCounts.entries) {
    final file = File('assets/${sample.key}');
    if (!file.existsSync()) continue;
    test('DOCX 样本保留表格与图片 ${sample.key}', () {
      final doc = parseDocx(file.readAsBytesSync());
      final blocks = doc.sections.expand((s) => s.blocks);
      expect(blocks.where((b) => b.table != null), hasLength(sample.value.$1));
      expect(blocks.where((b) => b.image != null), hasLength(sample.value.$2));
      expect(doc.sections.length, greaterThan(1));
      expect(blocks.any((b) => b.text.isNotEmpty), isTrue);
    });
  }
  final epub = File('assets/太白金星有点烦(马伯庸).epub');
  if (epub.existsSync()) {
    test('EPUB 样本保留 39 个原目录节点及封面', () {
      final doc = parseEpub(epub.readAsBytesSync());
      expect(doc.cover, isNotEmpty);
      expect(doc.sections, hasLength(39));
      expect(doc.sections.every((s) => s.blocks.isNotEmpty), isTrue);
    });
  }
}
