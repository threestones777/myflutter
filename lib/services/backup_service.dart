import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../pages/language_provider.dart';
import '../pages/theme_provider.dart';
import 'backup_cipher.dart';
import 'backup_security.dart';
import 'call_blocker_service.dart';
import 'cloud_backup_service.dart';
import 'contacts_service.dart';
import 'notes_store.dart';
import 'novel_service.dart';

/// 加密备份使用 .itbak，旧版和用户明确关闭加密后的备份使用 .json。
class BackupRecord {
  const BackupRecord({required this.name, this.savedAt});

  final String name;
  final DateTime? savedAt;

  bool get isEncrypted => name.toLowerCase().endsWith('.itbak');

  String get label {
    final match = RegExp(
      r'^backup-(\d{4})(\d{2})(\d{2})-(\d{2})(\d{2})(\d{2})\.(?:json|itbak)$',
    ).firstMatch(name);
    if (match == null) return name;
    final date = DateTime(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
      int.parse(match.group(4)!),
      int.parse(match.group(5)!),
      int.parse(match.group(6)!),
    );
    return DateFormat('yyyy-MM-dd HH:mm').format(date);
  }

  @override
  bool operator ==(Object other) =>
      other is BackupRecord && other.name == name && other.savedAt == savedAt;

  @override
  int get hashCode => Object.hash(name, savedAt);
}

class BackupTheme {
  const BackupTheme({this.mode = 'light', this.dayThemeId, this.nightThemeId});

  factory BackupTheme.fromJson(Map<String, dynamic> json) => BackupTheme(
    mode: _str(json['mode']) ?? 'light',
    dayThemeId: _str(json['dayThemeId']),
    nightThemeId: _str(json['nightThemeId']),
  );

  final String mode;
  final String? dayThemeId;
  final String? nightThemeId;

  Map<String, dynamic> toJson() => {
    'mode': mode,
    'dayThemeId': dayThemeId,
    'nightThemeId': nightThemeId,
  };
}

class BackupLanguage {
  const BackupLanguage({this.languageCode});

  factory BackupLanguage.fromJson(Map<String, dynamic> json) =>
      BackupLanguage(languageCode: _str(json['languageCode']));

  final String? languageCode;

  Map<String, dynamic> toJson() => {'languageCode': languageCode};
}

class BackupCallBlocker {
  const BackupCallBlocker({
    this.enabled = false,
    this.prefixes = const [],
    this.exactNumbers = const [],
    this.whitelist = const [],
    this.citiesMobile = const [],
    this.citiesLandline = const [],
    this.keywords = const [],
  });

  factory BackupCallBlocker.fromJson(Map<String, dynamic> json) =>
      BackupCallBlocker(
        enabled: json['enabled'] == true,
        prefixes: _strList(json['prefixes']),
        exactNumbers: _strList(json['exactNumbers']),
        whitelist: _strList(json['whitelist']),
        citiesMobile: _strList(json['citiesMobile']),
        citiesLandline: _strList(json['citiesLandline']),
        keywords: _strList(json['keywords']),
      );

  final bool enabled;
  final List<String> prefixes;
  final List<String> exactNumbers;
  final List<String> whitelist;
  final List<String> citiesMobile;
  final List<String> citiesLandline;
  final List<String> keywords;

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'prefixes': prefixes,
    'exactNumbers': exactNumbers,
    'whitelist': whitelist,
    'citiesMobile': citiesMobile,
    'citiesLandline': citiesLandline,
    'keywords': keywords,
  };
}

class BackupNetworkControl {
  const BackupNetworkControl({this.wifi = const [], this.mobile = const []});

  factory BackupNetworkControl.fromJson(Map<String, dynamic> json) =>
      BackupNetworkControl(
        wifi: _strList(json['wifi']),
        mobile: _strList(json['mobile']),
      );

  final List<String> wifi;
  final List<String> mobile;

  Map<String, dynamic> toJson() => {'wifi': wifi, 'mobile': mobile};
}

/// 小说部分只备份阅读设置（字号、主题、行距、首行缩进、翻页方式、字体），
/// 不包含书架、阅读进度与正文。
class BackupNovel {
  const BackupNovel({this.settings = const {}});

  factory BackupNovel.fromJson(Map<String, dynamic> json) => BackupNovel(
    settings: json['settings'] is Map
        ? Map<String, dynamic>.from(json['settings'] as Map)
        : const <String, dynamic>{},
  );

  final Map<String, dynamic> settings;

  Map<String, dynamic> toJson() => {'settings': settings};
}

class BackupContact {
  const BackupContact({required this.name, required this.phones});

  factory BackupContact.fromJson(Map<String, dynamic> json) => BackupContact(
    name: _str(json['name']) ?? '',
    phones: _strList(json['phones']),
  );

  final String name;
  final List<String> phones;

  Map<String, dynamic> toJson() => {'name': name, 'phones': phones};
}

/// 一份完整的备份数据；JSON 结构带版本号，便于日后演进。
class BackupData {
  const BackupData({
    this.schemaVersion = currentSchemaVersion,
    this.exportedAt,
    this.theme = const BackupTheme(),
    this.language = const BackupLanguage(),
    this.callBlocker = const BackupCallBlocker(),
    this.networkControl = const BackupNetworkControl(),
    this.novel = const BackupNovel(),
    this.contacts = const [],
    this.notes = const [],
  });

  static const int currentSchemaVersion = 1;

  factory BackupData.fromJson(Map<String, dynamic> json) => BackupData(
    schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 1,
    exportedAt: _str(json['exportedAt']),
    theme: json['theme'] is Map
        ? BackupTheme.fromJson(Map<String, dynamic>.from(json['theme'] as Map))
        : const BackupTheme(),
    language: json['language'] is Map
        ? BackupLanguage.fromJson(
            Map<String, dynamic>.from(json['language'] as Map),
          )
        : const BackupLanguage(),
    callBlocker: json['callBlocker'] is Map
        ? BackupCallBlocker.fromJson(
            Map<String, dynamic>.from(json['callBlocker'] as Map),
          )
        : const BackupCallBlocker(),
    networkControl: json['networkControl'] is Map
        ? BackupNetworkControl.fromJson(
            Map<String, dynamic>.from(json['networkControl'] as Map),
          )
        : const BackupNetworkControl(),
    novel: json['novel'] is Map
        ? BackupNovel.fromJson(Map<String, dynamic>.from(json['novel'] as Map))
        : const BackupNovel(),
    contacts:
        (json['contacts'] as List?)
            ?.whereType<Map>()
            .map((e) => BackupContact.fromJson(Map<String, dynamic>.from(e)))
            .toList() ??
        const [],
    notes: _decodeNotes(json),
  );

  static List<QuickNote> _decodeNotes(Map<String, dynamic> json) {
    // 旧备份没有便签字段。新备份必须整组解析成功，避免静默丢失某条便签。
    if (!json.containsKey('notes')) return const [];
    final notes = (json['notes'] as List)
        .map((entry) => QuickNote.fromJson(entry as Map<String, dynamic>))
        .toList(growable: false);
    NotesStore.validateBackup(notes);
    return notes;
  }

  final int schemaVersion;
  final String? exportedAt;
  final BackupTheme theme;
  final BackupLanguage language;
  final BackupCallBlocker callBlocker;
  final BackupNetworkControl networkControl;
  final BackupNovel novel;
  final List<BackupContact> contacts;
  final List<QuickNote> notes;

  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'app': 'inTaroAdo',
    'exportedAt': exportedAt,
    'theme': theme.toJson(),
    'language': language.toJson(),
    'callBlocker': callBlocker.toJson(),
    'networkControl': networkControl.toJson(),
    'novel': novel.toJson(),
    'contacts': contacts.map((contact) => contact.toJson()).toList(),
    'notes': notes.map((note) => note.toJson()).toList(),
  };

  static BackupData? decode(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final version = (decoded['schemaVersion'] as num?)?.toInt() ?? 0;
      if (version < 1 || version > currentSchemaVersion) return null;
      return BackupData.fromJson(decoded);
    } on Object {
      return null;
    }
  }
}

/// 备份文件的读写位置抽象；便于在测试中替换为内存实现。
abstract class BackupStorage {
  Future<List<BackupRecord>> list();
  Future<Uint8List> read(BackupRecord record);
  Future<BackupRecord> write(String name, Uint8List bytes);
  Future<void> delete(BackupRecord record);
}

/// Android 平台实现：API 29+ 使用 MediaStore 写 Documents/inTaroAdo/，
/// API 28 及以下回退到公共 Documents 目录（按需申请存储权限）。
class PlatformBackupStorage implements BackupStorage {
  PlatformBackupStorage({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('intaroado/backup');

  final MethodChannel _channel;

  @override
  Future<List<BackupRecord>> list() async {
    final items = await _channel.invokeListMethod<Object?>('listBackups');
    final records = <BackupRecord>[];
    for (final item in items ?? const []) {
      if (item is! Map) continue;
      final name = item['name'];
      if (name is! String || name.isEmpty) continue;
      final addedAt = (item['addedAt'] as num?)?.toInt();
      records.add(
        BackupRecord(
          name: name,
          savedAt: addedAt == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(addedAt),
        ),
      );
    }
    records.sort((a, b) => b.name.compareTo(a.name));
    return records;
  }

  @override
  Future<Uint8List> read(BackupRecord record) async {
    final bytes = await _channel.invokeMethod<Uint8List>('readBackup', {
      'name': record.name,
    });
    if (bytes == null) {
      throw StateError('Backup file not found: ${record.name}');
    }
    return bytes;
  }

  @override
  Future<BackupRecord> write(String name, Uint8List bytes) async {
    final result = await _channel.invokeMapMethod<Object?, Object?>(
      'writeBackup',
      {'name': name, 'bytes': bytes},
    );
    final addedAt = (result?['addedAt'] as num?)?.toInt();
    return BackupRecord(
      name: result?['name'] as String? ?? name,
      savedAt: addedAt == null
          ? DateTime.now()
          : DateTime.fromMillisecondsSinceEpoch(addedAt),
    );
  }

  @override
  Future<void> delete(BackupRecord record) async {
    await _channel.invokeMethod<void>('deleteBackup', {'name': record.name});
  }
}

class BackupResult {
  const BackupResult({
    this.restoredContacts = 0,
    this.restoredNotes = 0,
    this.warnings = const [],
  });

  final int restoredContacts;
  final int restoredNotes;
  final List<String> warnings;

  bool get hasWarnings => warnings.isNotEmpty;
}

/// 统一备份服务：收集应用设置与业务数据、写入公共目录、并从备份记录恢复。
class BackupService {
  BackupService({
    BackupStorage? storage,
    this.cloud,
    this.preferences,
    this.callBlocker = const CallBlockerService(),
    this.contacts = const ContactsService(),
    NotesStore? notesStore,
    BackupSecurity? security,
    MethodChannel? networkChannel,
  }) : storage =
           storage ??
           HybridBackupStorage(local: PlatformBackupStorage(), cloud: cloud),
       notesStore = notesStore ?? NotesStore(),
       security = security ?? BackupSecurity(preferences: preferences),
       _networkChannel =
           networkChannel ?? const MethodChannel('intaroado/network_control'),
       _preferences = preferences;

  final BackupStorage storage;
  final CloudBackupService? cloud;
  final SharedPreferences? preferences;
  final CallBlockerService callBlocker;
  final ContactsService contacts;
  final NotesStore notesStore;
  final BackupSecurity security;
  final MethodChannel _networkChannel;
  final SharedPreferences? _preferences;

  static const _themeModeKey = 'themeMode';
  static const _dayThemeKey = 'dayThemeId';
  static const _nightThemeKey = 'nightThemeId';
  static const _languageKey = 'languageCode';
  static const _novelSettingsKeys = [
    'novel_reader_font_size',
    'novel_reader_theme',
    'novel_reader_line_spacing',
    'novel_reader_first_line_indent',
    'novel_reader_page_turn',
    'novel_reader_font_family',
  ];

  Future<SharedPreferences> _prefs() async =>
      _preferences ?? await SharedPreferences.getInstance();

  /// 最新的保存记录（按文件名中的时间戳倒序，无记录时返回 null）。
  Future<BackupRecord?> latestRecord() async {
    try {
      final records = await storage.list();
      if (records.isEmpty) return null;
      records.sort((a, b) => b.name.compareTo(a.name));
      return records.first;
    } on Object catch (error) {
      debugPrint('Could not list backups: $error');
      return null;
    }
  }

  Future<BackupRecord> exportBackup({String? password}) async {
    if (await security.enabled) {
      password ??= await security.password();
      if (password == null) throw const BackupPasswordRequired();
    }
    final prefs = await _prefs();
    final now = DateTime.now();

    final data = BackupData(
      exportedAt: now.toIso8601String(),
      notes: await notesStore.snapshot(),
      theme: BackupTheme(
        mode: prefs.getString(_themeModeKey) ?? 'light',
        dayThemeId: prefs.getString(_dayThemeKey),
        nightThemeId: prefs.getString(_nightThemeKey),
      ),
      language: BackupLanguage(languageCode: prefs.getString(_languageKey)),
      callBlocker: await _collectCallBlocker(),
      networkControl: await _collectNetworkControl(),
      novel: await _collectNovel(),
      contacts: await _collectContacts(),
    );

    return _save(utf8.encode(jsonEncode(data.toJson())), password);
  }

  /// 只转换所选文件，不恢复其中的设置，也不以当前设备数据替代历史内容。
  Future<BackupRecord> encryptCopy(
    BackupRecord record, {
    required String password,
    Uint8List? source,
  }) async {
    if (record.isEncrypted) throw const FormatException('Already encrypted');
    final bytes = source ?? await storage.read(record);
    _decode(bytes);
    return _save(bytes, password);
  }

  Future<BackupRecord> _save(Uint8List plain, String? password) async {
    final bytes = password == null
        ? plain
        : await BackupCipher.encrypt(plain, password);
    final suffix = password == null ? 'json' : 'itbak';
    final existing = (await storage.list()).map((item) => item.name).toSet();
    var time = DateTime.now();
    final format = DateFormat('yyyyMMdd-HHmmss');
    for (var attempt = 0; attempt < 60; attempt++) {
      final name = 'backup-${format.format(time)}.$suffix';
      if (!existing.contains(name)) {
        try {
          return await storage.write(name, bytes);
        } on PlatformException catch (error) {
          if (error.code != 'backup_exists') rethrow;
        }
      }
      time = time.add(const Duration(seconds: 1));
    }
    throw StateError('Could not allocate backup name');
  }

  static BackupData _decode(Uint8List bytes) {
    if (bytes.length > BackupCipher.maxPlainBytes) throw const BackupTooLarge();
    final data = BackupData.decode(utf8.decode(bytes));
    if (data == null) throw const FormatException('Invalid backup');
    return data;
  }

  Future<BackupCallBlocker> _collectCallBlocker() async {
    if (!CallBlockerService.isSupportedPlatform) {
      return const BackupCallBlocker();
    }
    try {
      final state = await callBlocker.getState();
      return BackupCallBlocker(
        enabled: state.enabled,
        prefixes: state.prefixes,
        exactNumbers: state.exactNumbers.toList(),
        whitelist: state.whitelist.toList(),
        citiesMobile: state.citiesMobile.toList(),
        citiesLandline: state.citiesLandline.toList(),
        keywords: state.keywords,
      );
    } on Object catch (error) {
      debugPrint('Could not export call blocker rules: $error');
      return const BackupCallBlocker();
    }
  }

  Future<BackupNetworkControl> _collectNetworkControl() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const BackupNetworkControl();
    }
    try {
      final status = await _networkChannel.invokeMapMethod<Object?, Object?>(
        'getStatus',
      );
      return BackupNetworkControl(
        wifi: _strList(status?['wifi']),
        mobile: _strList(status?['mobile']),
      );
    } on Object catch (error) {
      debugPrint('Could not export network control rules: $error');
      return const BackupNetworkControl();
    }
  }

  Future<List<BackupContact>> _collectContacts() async {
    if (!ContactsService.isSupportedPlatform) return const [];
    try {
      final items = await contacts.listContacts();
      return items
          .where((item) => item.name.isNotEmpty || item.phones.isNotEmpty)
          .map((item) => BackupContact(name: item.name, phones: item.phones))
          .toList();
    } on Object catch (error) {
      debugPrint('Could not export contacts: $error');
      return const [];
    }
  }

  Future<BackupNovel> _collectNovel() async {
    return BackupNovel(
      settings: {
        _novelSettingsKeys[0]: await NovelService.loadFontSize(),
        _novelSettingsKeys[1]: await NovelService.loadThemeIndex(),
        _novelSettingsKeys[2]: await NovelService.loadLineSpacingIndex(),
        _novelSettingsKeys[3]: await NovelService.loadFirstLineIndent(),
        _novelSettingsKeys[4]: await NovelService.loadPageTurnMode(),
        _novelSettingsKeys[5]: await NovelService.loadFontFamily(),
      },
    );
  }

  /// 从备份记录恢复设置与业务数据；系统角色/VPN 授权仍需用户确认。
  Future<BackupResult> restore(
    BackupRecord record, {
    String? password,
    Uint8List? source,
    ThemeProvider? themeProvider,
    LanguageProvider? languageProvider,
  }) async {
    var bytes = source ?? await storage.read(record);
    if (record.isEncrypted) {
      if (!BackupCipher.isEncrypted(bytes)) {
        throw const FormatException('Invalid header');
      }
      password ??= await security.password();
      if (password == null) throw const BackupPasswordRequired();
      bytes = await BackupCipher.decrypt(bytes, password);
    }
    final data = _decode(bytes);

    final warnings = <String>[];
    final prefs = await _prefs();
    final restoredNotes = data.notes.isEmpty
        ? 0
        : await notesStore.restore(data.notes);
    if (restoredNotes < data.notes.length) warnings.add('lockedNotes');

    await prefs.setString(_themeModeKey, data.theme.mode);
    if (data.theme.dayThemeId != null) {
      await prefs.setString(_dayThemeKey, data.theme.dayThemeId!);
    }
    if (data.theme.nightThemeId != null) {
      await prefs.setString(_nightThemeKey, data.theme.nightThemeId!);
    }
    if (data.language.languageCode != null) {
      await prefs.setString(_languageKey, data.language.languageCode!);
    }
    for (final entry in data.novel.settings.entries) {
      // 备份不能经由阅读设置修改加密开关、云端配置等本机选项。
      if (!_novelSettingsKeys.contains(entry.key)) continue;
      final value = entry.value;
      if (value is String) {
        await prefs.setString(entry.key, value);
      } else if (value is bool) {
        await prefs.setBool(entry.key, value);
      } else if (value is int) {
        await prefs.setInt(entry.key, value);
      } else if (value is double) {
        await prefs.setDouble(entry.key, value);
      }
    }

    themeProvider?.restore(
      mode: data.theme.mode,
      dayThemeId: data.theme.dayThemeId,
      nightThemeId: data.theme.nightThemeId,
    );
    final languageCode = data.language.languageCode;
    if (languageCode != null &&
        (languageCode == 'zh' || languageCode == 'en')) {
      languageProvider?.restore(languageCode);
    }

    await _restoreCallBlocker(data.callBlocker, warnings);
    await _restoreNetworkControl(data.networkControl, warnings);
    final restoredContacts = await _restoreContacts(data.contacts, warnings);

    return BackupResult(
      restoredContacts: restoredContacts,
      restoredNotes: restoredNotes,
      warnings: warnings,
    );
  }

  Future<void> _restoreCallBlocker(
    BackupCallBlocker rules,
    List<String> warnings,
  ) async {
    if (!CallBlockerService.isSupportedPlatform) return;
    try {
      await callBlocker.setEnabled(rules.enabled);
      await callBlocker.saveRules(
        prefixes: rules.prefixes,
        exactNumbers: rules.exactNumbers,
        whitelist: rules.whitelist,
        citiesMobile: rules.citiesMobile.toSet(),
        citiesLandline: rules.citiesLandline.toSet(),
        keywords: rules.keywords,
      );
    } on Object catch (error) {
      debugPrint('Could not restore call blocker rules: $error');
      warnings.add('callBlocker');
    }
  }

  Future<void> _restoreNetworkControl(
    BackupNetworkControl rules,
    List<String> warnings,
  ) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final status = await _networkChannel.invokeMapMethod<Object?, Object?>(
        'getStatus',
      );
      final installed = _strList(status?['installed']).toSet();
      final wifi = rules.wifi.where(installed.contains).toList();
      final mobile = rules.mobile.where(installed.contains).toList();
      await _networkChannel.invokeMethod<void>('setRules', {
        'blockedWifi': wifi,
        'blockedMobile': mobile,
      });
    } on Object catch (error) {
      debugPrint('Could not restore network control rules: $error');
      warnings.add('networkControl');
    }
  }

  Future<int> _restoreContacts(
    List<BackupContact> entries,
    List<String> warnings,
  ) async {
    if (!ContactsService.isSupportedPlatform || entries.isEmpty) return 0;
    var restored = 0;
    for (final entry in entries) {
      if (entry.name.isEmpty && entry.phones.isEmpty) continue;
      try {
        final saved = await contacts.saveContact(
          name: entry.name,
          phones: entry.phones,
        );
        if (saved != null) restored++;
      } on Object catch (error) {
        debugPrint('Could not restore contact ${entry.name}: $error');
        warnings.add('contacts');
      }
    }
    return restored;
  }
}

String? _str(Object? value) =>
    value is String && value.isNotEmpty ? value : null;

List<String> _strList(Object? value) =>
    value is List ? value.whereType<String>().toList() : const <String>[];
