import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// 一条每日祝福：问候语、摘句与出处，均来自数据文件。
@immutable
class SplashBlessing {
  const SplashBlessing({
    required this.wishZh,
    required this.wishEn,
    required this.quoteZh,
    required this.quoteEn,
    required this.fromZh,
    required this.fromEn,
  });

  final String wishZh;
  final String wishEn;
  final String quoteZh;
  final String quoteEn;
  final String fromZh;
  final String fromEn;

  String wish(String languageCode) => languageCode == 'en' ? wishEn : wishZh;

  String quote(String languageCode) => languageCode == 'en' ? quoteEn : quoteZh;

  String from(String languageCode) => languageCode == 'en' ? fromEn : fromZh;

  static SplashBlessing? fromJson(Object? raw) {
    if (raw is! Map) return null;
    String? text(String key) {
      final value = raw[key];
      return value is String && value.trim().isNotEmpty ? value : null;
    }

    final wishZh = text('wish_zh');
    final wishEn = text('wish_en');
    final quoteZh = text('quote_zh');
    final quoteEn = text('quote_en');
    final fromZh = text('from_zh');
    final fromEn = text('from_en');
    if (wishZh == null ||
        wishEn == null ||
        quoteZh == null ||
        quoteEn == null ||
        fromZh == null ||
        fromEn == null) {
      return null;
    }
    return SplashBlessing(
      wishZh: wishZh,
      wishEn: wishEn,
      quoteZh: quoteZh,
      quoteEn: quoteEn,
      fromZh: fromZh,
      fromEn: fromEn,
    );
  }
}

class SplashBlessings {
  SplashBlessings._();

  static const String assetPath = 'assets/data/splash_blessings.json';

  static List<SplashBlessing> _entries = const [];
  static bool _loaded = false;

  static List<SplashBlessing> get entries => _entries;

  static bool get isLoaded => _loaded;

  /// 第 [dayNumber] 天（一年中的第几天）对应的祝福，按条目数循环。
  static SplashBlessing? forDay(int dayNumber) {
    if (_entries.isEmpty) return null;
    return _entries[dayNumber % _entries.length];
  }

  static Future<void> load() async {
    if (_loaded) return;
    try {
      final text = await rootBundle.loadString(assetPath);
      _entries = List.unmodifiable(_parse(text));
    } catch (error) {
      debugPrint('Could not load splash blessings: $error');
      _entries = const [];
    }
    _loaded = true;
  }

  static List<SplashBlessing> _parse(String text) {
    final decoded = jsonDecode(text);
    if (decoded is! Map) return const [];
    final rawList = decoded['blessings'];
    if (rawList is! List) return const [];
    final entries = <SplashBlessing>[];
    for (final raw in rawList) {
      final entry = SplashBlessing.fromJson(raw);
      if (entry != null) entries.add(entry);
    }
    return entries;
  }
}
