import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class SystemFont {
  const SystemFont({
    required this.id,
    required this.name,
    required this.path,
    required this.index,
  });

  final String id;
  final String name;
  final String path;
  final int index;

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
    );
  }
}

class SystemFontsService {
  static const String defaultFontId = 'system';

  static const MethodChannel _channel = MethodChannel('intaroado/system_fonts');

  static Future<List<SystemFont>>? _catalog;
  static final Map<String, Future<String?>> _families = {};

  static Future<List<SystemFont>> list() {
    return _catalog ??= _loadCatalog();
  }

  static Future<List<SystemFont>> _loadCatalog() async {
    if (!kIsWeb && defaultTargetPlatform != TargetPlatform.android) {
      return const [];
    }
    try {
      final items = await _channel.invokeListMethod<Object?>('listFonts');
      return (items ?? const [])
          .map(SystemFont.tryParse)
          .whereType<SystemFont>()
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  /// Registers the font file with the engine and returns its family name,
  /// or null when the built-in default font should be used.
  static Future<String?> familyForId(String id) async {
    if (id.isEmpty || id == defaultFontId) return null;
    final cached = _families[id];
    if (cached != null) return cached;
    final future = _loadFamily(id);
    _families[id] = future;
    final family = await future;
    if (family == null) _families.remove(id);
    return family;
  }

  static Future<String?> _loadFamily(String id) async {
    final fonts = await list();
    SystemFont? font;
    for (final item in fonts) {
      if (item.id == id) {
        font = item;
        break;
      }
    }
    if (font == null) return null;
    try {
      final bytes = await File(font.path).readAsBytes();
      final face = extractTtcFace(bytes, font.index);
      if (face == null || face.isEmpty) return null;
      final loader = FontLoader(font.id)
        ..addFont(Future.value(ByteData.sublistView(face)));
      await loader.load();
      return font.id;
    } catch (_) {
      return null;
    }
  }

  @visibleForTesting
  static void debugReset() {
    _catalog = null;
    _families.clear();
  }
}

/// Returns a standalone sfnt font for the face at [index] of a TrueType
/// collection, since the engine only reads face 0 from a loaded file.
Uint8List? extractTtcFace(Uint8List data, int index) {
  if (index < 0) return null;
  final view = ByteData.sublistView(data);
  if (data.length < 12) return null;
  if (_tag(view, 0) != 'ttcf') return index == 0 ? data : null;
  final count = view.getUint32(8);
  if (index >= count) return null;
  final faceOffset = view.getUint32(12 + index * 4);
  if (faceOffset + 12 > data.length) return null;
  final numTables = view.getUint16(faceOffset + 4);
  if (numTables <= 0) return null;
  final directoryStart = faceOffset + 12;
  final directoryEnd = directoryStart + numTables * 16;
  if (directoryEnd > data.length) return null;

  final sizes = List<int>.filled(numTables, 0);
  final offsets = List<int>.filled(numTables, 0);
  var total = 12 + numTables * 16;
  for (var i = 0; i < numTables; i++) {
    final record = directoryStart + i * 16;
    final offset = view.getUint32(record + 8);
    final length = view.getUint32(record + 12);
    if (offset + length > data.length) return null;
    offsets[i] = offset;
    sizes[i] = length;
    total += (length + 3) & ~3;
  }

  final out = Uint8List(total);
  final outView = ByteData.sublistView(out);
  out.setRange(0, 12, data, faceOffset);
  out.setRange(12, directoryEnd - directoryStart, data, directoryStart);
  var entrySelector = 0;
  while ((1 << (entrySelector + 1)) <= numTables) {
    entrySelector++;
  }
  final searchRange = (1 << entrySelector) * 16;
  outView.setUint16(6, searchRange);
  outView.setUint16(8, entrySelector);
  outView.setUint16(10, numTables * 16 - searchRange);

  var cursor = 12 + numTables * 16;
  for (var i = 0; i < numTables; i++) {
    final record = 12 + i * 16;
    final length = sizes[i];
    if (length > 0) out.setRange(cursor, cursor + length, data, offsets[i]);
    outView.setUint32(record + 8, cursor);
    cursor += (length + 3) & ~3;
  }
  return out;
}

String _tag(ByteData view, int offset) => String.fromCharCodes(
  view.buffer.asUint8List(
    view.offsetInBytes + offset,
    view.offsetInBytes + offset + 4,
  ),
);
