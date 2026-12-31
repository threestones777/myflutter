import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class SystemFont {
  const SystemFont({
    required this.id,
    required this.name,
    required this.path,
    required this.index,
    this.active = false,
    this.activeOnly = false,
    this.version = '',
  });

  final String id;
  final String name;
  final String path;
  final int index;
  final bool active;
  final bool activeOnly;
  final String version;

  // 主题切换可能原地替换文件。设置保存稳定的 id，渲染使用带版本的名称。
  String get family => version.isEmpty ? id : '$id@$version';

  static SystemFont? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['name'];
    final path = raw['path'];
    if (id is! String || name is! String || path is! String) return null;
    if (id.isEmpty || name.isEmpty || path.isEmpty) return null;
    final index = raw['index'];
    return SystemFont(
      id: id,
      name: name,
      path: path,
      index: index is int ? index : 0,
      active: raw['active'] == true,
      activeOnly: raw['activeOnly'] == true,
      version: raw['version']?.toString() ?? '',
    );
  }
}

class SystemFontsService {
  static const String defaultFontId = 'system';

  static const MethodChannel _channel = MethodChannel('intaroado/system_fonts');

  static List<SystemFont>? _catalog;
  static Future<List<SystemFont>>? _scanning;
  static final Map<String, Future<String?>> _families = {};

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// 全局界面只查询系统正在使用的中文字体，不扫描或应用阅读器的自选字体。
  static Future<String?> currentFamily() async {
    if (!supported) return null;
    try {
      final font = SystemFont.tryParse(
        await _channel.invokeMethod<Object?>('currentFont'),
      );
      if (font == null) return null;
      return await _loadCached(font);
    } on Exception {
      return null;
    }
  }

  static Future<List<SystemFont>> list({bool refresh = false}) async {
    if (!supported) return const [];
    if (_scanning != null) return _scanning!;
    if (!refresh && _catalog != null) return _catalog!;
    final query = _loadCatalog();
    _scanning = query;
    try {
      final fonts = await query;
      _catalog = fonts;
      return fonts;
    } finally {
      _scanning = null;
    }
  }

  static Future<List<SystemFont>> _loadCatalog() async {
    try {
      final items = await _channel.invokeListMethod<Object?>('listFonts');
      return (items ?? const [])
          .map(SystemFont.tryParse)
          .whereType<SystemFont>()
          .toList(growable: false);
    } on Exception {
      return _catalog ?? const [];
    }
  }

  static Future<String?> importFont(Uri uri, String name) async {
    final family = await _channel.invokeMethod<String>('importFont', {
      'uri': uri.toString(),
      'name': name,
    });
    if (family == null) return null;
    // 文件选择器退出时，恢复前台的那次扫描可能还未结束。
    await _scanning;
    final fonts = await list(refresh: true);
    return fonts
        .where((f) => f.name == family && !f.activeOnly)
        .firstOrNull
        ?.id;
  }

  /// 旧版保存的内部代号、已移除的字体等都回退到当前系统字体。
  static Future<String?> readerFamily(String id, {bool refresh = false}) async {
    if (refresh) await list(refresh: true);
    final family = await familyForId(id);
    if (family != null || id == defaultFontId || id.isEmpty) return family;
    return familyForId(defaultFontId);
  }

  /// 首选系统实际渲染中文的字体。系统未公开时交给 Flutter 默认字体。
  static Future<String?> familyForId(String id) async {
    final fonts = await list();
    final font = id.isEmpty || id == defaultFontId
        ? fonts.where((item) => item.active).firstOrNull
        : fonts.where((item) => item.id == id && !item.activeOnly).firstOrNull;
    return font == null ? null : _loadCached(font);
  }

  static Future<String?> _loadCached(SystemFont font) async {
    final family = await (_families[font.family] ??= _loadFamily(font));
    if (family == null) _families.remove(font.family);
    return family;
  }

  @visibleForTesting
  static Future<String?> Function(SystemFont)? debugLoadFamily;

  static Future<String?> _loadFamily(SystemFont font) async {
    if (debugLoadFamily != null) return debugLoadFamily!(font);
    try {
      final face = await compute(_readFace, font);
      if (face == null) return null;
      final loader = FontLoader(font.family)
        ..addFont(Future.value(ByteData.sublistView(face)));
      await loader.load();
      return font.family;
    } catch (_) {
      return null;
    }
  }

  // 中文字体集合常有几十 MB，拆分和校验放到后台执行。
  static Uint8List? _readFace(SystemFont font) {
    final file = File(font.path);
    if (file.lengthSync() > 128 * 1024 * 1024) return null;
    return extractTtcFace(file.readAsBytesSync(), font.index);
  }

  @visibleForTesting
  static void debugReset() {
    debugLoadFamily = null;
    _catalog = null;
    _scanning = null;
    _families.clear();
  }
}

/// Returns a standalone sfnt font for the face at [index] of a TrueType
/// collection, since the engine only reads face 0 from a loaded file.
Uint8List? extractTtcFace(Uint8List data, int index) {
  if (index < 0 || data.length < 12) return null;
  final view = ByteData.sublistView(data);
  final collection = _tag(view, 0) == 'ttcf';
  var faceOffset = 0;
  if (collection) {
    final version = view.getUint32(4);
    if (version != 0x00010000 && version != 0x00020000) return null;
    final count = view.getUint32(8);
    final headerSize = 12 + count * 4 + (version == 0x00020000 ? 12 : 0);
    if (index >= count || headerSize > data.length) return null;
    faceOffset = view.getUint32(12 + index * 4);
    if (faceOffset < headerSize || faceOffset + 12 > data.length) return null;
  } else if (index != 0) {
    return null;
  }

  final signature = _tag(view, faceOffset);
  if (view.getUint32(faceOffset) != 0x00010000 &&
      signature != 'OTTO' &&
      signature != 'true' &&
      signature != 'typ1') {
    return null;
  }
  final numTables = view.getUint16(faceOffset + 4);
  if (numTables == 0 || numTables > 4095) return null;
  final directorySize = 12 + numTables * 16;
  if (faceOffset + directorySize > data.length) return null;

  var total = directorySize;
  for (var i = 0; i < numTables; i++) {
    final record = faceOffset + 12 + i * 16;
    final offset = view.getUint32(record + 8);
    final length = view.getUint32(record + 12);
    if (offset + length > data.length) return null;
    total += (length + 3) & ~3;
    // A face may reference earlier shared tables, but cannot expand the file.
    if (total > data.length + 3) return null;
  }
  if (!collection) return data;

  final out = Uint8List(total);
  final outView = ByteData.sublistView(out);
  out.setRange(0, directorySize, data, faceOffset);
  final entrySelector = numTables.bitLength - 1;
  final searchRange = (1 << entrySelector) * 16;
  outView.setUint16(6, searchRange);
  outView.setUint16(8, entrySelector);
  outView.setUint16(10, numTables * 16 - searchRange);

  var cursor = directorySize;
  var tableSum = 0;
  int? adjustment;
  for (var i = 0; i < numTables; i++) {
    final record = 12 + i * 16;
    final offset = outView.getUint32(record + 8);
    final length = outView.getUint32(record + 12);
    out.setRange(cursor, cursor + length, data, offset);
    outView.setUint32(record + 8, cursor);
    final paddedLength = (length + 3) & ~3;
    // In a TTC the 'head' adjustment is unused. For a standalone face,
    // recalculate it with the new directory and reuse unchanged table sums.
    if (_tag(outView, record) == 'head' && length >= 12) {
      adjustment = cursor + 8;
      outView.setUint32(adjustment, 0);
      outView.setUint32(record + 4, _sumWords(outView, cursor, paddedLength));
    }
    tableSum += outView.getUint32(record + 4);
    cursor += paddedLength;
  }
  if (adjustment != null) {
    final sum = _sumWords(outView, 0, directorySize) + tableSum;
    outView.setUint32(adjustment, (0xB1B0AFBA - sum) & 0xFFFFFFFF);
  }
  return out;
}

String _tag(ByteData view, int offset) =>
    String.fromCharCodes(Uint8List.sublistView(view, offset, offset + 4));

int _sumWords(ByteData view, int offset, int length) {
  var sum = 0;
  for (var i = offset; i < offset + length; i += 4) {
    sum += view.getUint32(i);
  }
  return sum & 0xFFFFFFFF;
}
