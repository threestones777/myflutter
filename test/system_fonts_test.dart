import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/services/system_fonts.dart';

List<int> _u32(int value) => [
  (value >> 24) & 0xFF,
  (value >> 16) & 0xFF,
  (value >> 8) & 0xFF,
  value & 0xFF,
];

List<int> _u16(int value) => [(value >> 8) & 0xFF, value & 0xFF];

int _faceSize(List<(String, List<int>)> tables) {
  var size = 12 + tables.length * 16;
  for (final (_, bytes) in tables) {
    size += (bytes.length + 3) & ~3;
  }
  return size;
}

Uint8List _face(List<(String, List<int>)> tables, {int base = 0}) {
  final count = tables.length;
  final header = <int>[..._u32(0x00010000), ..._u16(count), 0, 0, 0, 0, 0, 0];
  final directory = <int>[];
  final data = <int>[];
  var cursor = header.length + count * 16;
  for (final (tag, bytes) in tables) {
    directory.addAll(tag.codeUnits);
    directory.addAll([1, 2, 3, 4]);
    directory.addAll(_u32(base + cursor));
    directory.addAll(_u32(bytes.length));
    data.addAll(bytes);
    while (data.length % 4 != 0) {
      data.add(0);
    }
    cursor += (bytes.length + 3) & ~3;
  }
  return Uint8List.fromList([...header, ...directory, ...data]);
}

// TTC 内各表的偏移量从文件开头计算，而不是从 face 开头。
Uint8List _ttc(List<List<(String, List<int>)>> faces) {
  final headerLength = 12 + faces.length * 4;
  final sizes = [for (final face in faces) _faceSize(face)];
  final out = <int>[
    ...'ttcf'.codeUnits,
    ..._u32(0x00010000),
    ..._u32(faces.length),
  ];
  var base = headerLength;
  for (final size in sizes) {
    out.addAll(_u32(base));
    base += size;
  }
  base = headerLength;
  for (var i = 0; i < faces.length; i++) {
    out.addAll(_face(faces[i], base: base));
    base += sizes[i];
  }
  return Uint8List.fromList(out);
}

int _tagAt(ByteData view, int offset) => view.getUint32(offset);

void main() {
  test('非 TTC 字体只有 index 0 可直接使用', () {
    final font = _face([
      ('cmap', [1, 2, 3, 4]),
    ]);
    expect(extractTtcFace(font, 0), same(font));
    expect(extractTtcFace(font, 1), isNull);
    expect(extractTtcFace(Uint8List.fromList([1, 2, 3]), 0), isNull);
    expect(extractTtcFace(Uint8List(0), 0), isNull);
  });

  test('独立 OTF 保留原始切片，非字体和目录越界均拒绝加载', () {
    final font = _face([
      ('CFF ', [1, 2, 3, 4]),
    ])..setRange(0, 4, 'OTTO'.codeUnits);
    final buffer = Uint8List.fromList([1, 2, 3, ...font]);
    final slice = Uint8List.sublistView(buffer, 3);
    expect(extractTtcFace(slice, 0), same(slice));
    expect(extractTtcFace(slice, 1), isNull);
    expect(extractTtcFace(Uint8List.sublistView(slice, 0, 23), 0), isNull);
    expect(extractTtcFace(Uint8List.sublistView(slice, 0, 31), 0), isNull);
    slice.setRange(0, 4, 'oops'.codeUnits);
    expect(extractTtcFace(slice, 0), isNull);
  });

  test('从 TTC 中拆出指定 face 的独立字体', () {
    final collection = _ttc([
      [
        ('cmap', [10, 11, 12, 13, 14]),
        ('name', [20, 21, 22]),
      ],
      [
        ('cmap', [30, 31, 32, 33, 34, 35, 36]),
        ('head', [40, 41, 42, 43, 44]),
      ],
    ]);

    final out = extractTtcFace(collection, 1);
    expect(out, isNotNull);
    final view = ByteData.sublistView(out!);
    expect(_tagAt(view, 0), 0x00010000);
    expect(view.getUint16(4), 2);
    expect(view.getUint16(6), 32);
    expect(view.getUint16(8), 1);
    expect(view.getUint16(10), 0);
    expect(String.fromCharCodes(out.sublist(12, 16)), 'cmap');
    expect(String.fromCharCodes(out.sublist(28, 32)), 'head');
    expect(out.sublist(44, 51), [30, 31, 32, 33, 34, 35, 36]);
    expect(out.sublist(52, 57), [40, 41, 42, 43, 44]);
    expect(view.getUint32(12 + 8), 44);
    expect(view.getUint32(28 + 8), 52);
    expect(view.getUint32(28 + 4), 0x01020304);
    expect(view.getUint32(28 + 12), 5);
    expect(out.length, 60);

    final first = extractTtcFace(collection, 0);
    expect(first, isNotNull);
    expect(first!.sublist(44, 49), [10, 11, 12, 13, 14]);
    expect(first.sublist(52, 55), [20, 21, 22]);

    expect(extractTtcFace(collection, 2), isNull);
    expect(extractTtcFace(collection, -1), isNull);
  });

  test('TTC 2.0 非零起点切片提取后，独立字体的校验和及末表长度正确', () {
    final header = [
      ...'ttcf'.codeUnits,
      ..._u32(0x00020000),
      ..._u32(1),
      ..._u32(28),
      ...List.filled(12, 0),
    ];
    final face = _face([
      ('cmap', [1, 2, 3, 4]),
      ('head', [..._u32(1), ..._u32(2), ..._u32(1234), ...List.filled(42, 0)]),
    ], base: header.length);
    final file = Uint8List.fromList([7, 8, ...header, ...face, 9]);
    final slice = Uint8List.sublistView(file, 2, file.length - 1);
    final original = Uint8List.fromList(slice);
    final result = extractTtcFace(slice, 0)!;
    final view = ByteData.sublistView(result);
    expect(view.getUint32(28 + 4), 3);
    expect(view.getUint32(28 + 12), 54);
    var sum = 0;
    for (var i = 0; i < result.length; i += 4) {
      sum += view.getUint32(i);
    }
    expect(sum & 0xFFFFFFFF, 0xB1B0AFBA);
    expect(slice, original);
  });

  test('共享前一个字体的表时按集合绝对位置读取', () {
    final data = _ttc([
      [
        ('cmap', [1, 2, 3, 4]),
      ],
      [
        ('cmap', [5, 6, 7, 8]),
      ],
    ]);
    final view = ByteData.sublistView(data);
    final first = view.getUint32(12);
    final second = view.getUint32(16);
    view.setUint32(second + 20, view.getUint32(first + 20));
    final out = extractTtcFace(data, 1)!;
    expect(out.sublist(28), [1, 2, 3, 4]);
    expect(ByteData.sublistView(out).getUint32(24), 4);
  });

  test('TTC 目录缺失、计数错误或表引用膨胀时返回空', () {
    final data = _ttc([
      [
        ('cmap', [1, 2, 3, 4]),
        ('name', [5, 6, 7, 8]),
      ],
    ]);
    expect(extractTtcFace(Uint8List.sublistView(data, 0, 12), 0), isNull);
    final view = ByteData.sublistView(data);
    view.setUint32(8, 0xFFFFFFFF);
    expect(extractTtcFace(data, 0), isNull);
    view.setUint32(8, 1);
    final face = view.getUint32(12);
    for (final record in [face + 12, face + 28]) {
      view.setUint32(record + 8, 0);
      view.setUint32(record + 12, data.length);
    }
    expect(extractTtcFace(data, 0), isNull);
    view.setUint32(12, 0xFFFFFFFF);
    expect(extractTtcFace(data, 0), isNull);
  });

  test('TTC 中表数据越界时拒绝提取', () {
    final collection = _ttc([
      [
        ('cmap', [1, 2, 3, 4]),
      ],
    ]);
    expect(extractTtcFace(collection, 0), isNotNull);
    final truncated = Uint8List.sublistView(
      collection,
      0,
      collection.length - 2,
    );
    expect(extractTtcFace(truncated, 0), isNull);
    final emptyCollection = Uint8List.fromList([
      ...'ttcf'.codeUnits,
      ..._u32(0x00010000),
      ..._u32(0),
    ]);
    expect(extractTtcFace(emptyCollection, 0), isNull);
  });

  test('系统字体元数据解析', () {
    final font = SystemFont.tryParse({
      'id': '/system/fonts/NotoSansCJK-Regular.ttc#2',
      'name': '思源黑体',
      'path': '/system/fonts/NotoSansCJK-Regular.ttc',
      'index': 2,
    });
    expect(font, isNotNull);
    expect(font!.id, '/system/fonts/NotoSansCJK-Regular.ttc#2');
    expect(font.name, '思源黑体');
    expect(font.index, 2);
    expect(SystemFont.tryParse({'id': '', 'name': 'x', 'path': '/x'}), isNull);
    expect(SystemFont.tryParse('bad'), isNull);
  });

  testWidgets('字体列表在平台通道报错时降级为空列表', (tester) async {
    const channel = MethodChannel('intaroado/system_fonts');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'unavailable');
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      SystemFontsService.debugReset();
    });
    expect(await SystemFontsService.list(), isEmpty);
    expect(await SystemFontsService.familyForId('missing#0'), isNull);
    expect(
      await SystemFontsService.familyForId(SystemFontsService.defaultFontId),
      isNull,
    );
  });
}
