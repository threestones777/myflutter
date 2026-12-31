import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class CallBlockerService {
  const CallBlockerService();

  static const MethodChannel channel = MethodChannel('intaroado/call_blocker');

  static bool get isSupportedPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<CallBlockerState> getState() async {
    final map = await channel.invokeMapMethod<Object?, Object?>('getState');
    return CallBlockerState.fromMap(map ?? const {});
  }

  Future<CallBlockerCatalog> getCities() async {
    final map = await channel.invokeMapMethod<Object?, Object?>('getCities');
    return CallBlockerCatalog.fromMap(map ?? const {});
  }

  Future<bool> requestRole() async {
    final granted = await channel.invokeMethod<bool>('requestRole');
    return granted ?? false;
  }

  Future<bool> requestSmsRole() async {
    final granted = await channel.invokeMethod<bool>('requestSmsRole');
    return granted ?? false;
  }

  Future<CallBlockerState> setEnabled(bool enabled) async {
    final map = await channel.invokeMapMethod<Object?, Object?>(
      'setEnabled',
      enabled,
    );
    return CallBlockerState.fromMap(map ?? const {});
  }

  /// 通讯列表与短信详情共用完整号码规则，不改变拦截总开关。
  Future<CallBlockerState> setNumberBlocked(
    String number, {
    required bool blocked,
  }) async {
    final state = await getState();
    if (!state.supported) throw PlatformException(code: 'unsupported');
    final numbers = {...state.exactNumbers};
    if (blocked) {
      numbers.add(number);
      // 与 Android 的 MAX_NUMBERS 一致，防止排序后挤掉已有规则。
      if (numbers.length > 200) throw PlatformException(code: 'list_full');
    } else {
      numbers.remove(number);
    }
    final saved = await saveRules(
      prefixes: state.prefixes,
      exactNumbers: numbers.toList()..sort(),
      whitelist: state.whitelist.where((n) => !blocked || n != number).toList(),
      citiesMobile: state.citiesMobile,
      citiesLandline: state.citiesLandline,
      keywords: state.keywords,
    );
    if (saved.exactNumbers.contains(number) != blocked) {
      throw PlatformException(code: 'save_failed');
    }
    return saved;
  }

  Future<CallBlockerState> saveRules({
    required List<String> prefixes,
    required List<String> exactNumbers,
    required List<String> whitelist,
    required Set<String> citiesMobile,
    required Set<String> citiesLandline,
    required List<String> keywords,
  }) async {
    final map = await channel.invokeMapMethod<Object?, Object?>('saveRules', {
      'prefixes': prefixes,
      'exactNumbers': exactNumbers,
      'whitelist': whitelist,
      'citiesMobile': citiesMobile.toList(),
      'citiesLandline': citiesLandline.toList(),
      'keywords': keywords,
    });
    return CallBlockerState.fromMap(map ?? const {});
  }

  Future<CallBlockerState> clearBlockLog({String? type}) async {
    final map = await channel.invokeMapMethod<Object?, Object?>(
      'clearBlockLog',
      type,
    );
    return CallBlockerState.fromMap(map ?? const {});
  }

  Future<void> openDefaultAppsSettings() =>
      channel.invokeMethod<void>('openDefaultAppsSettings');

  void setEventHandler(Future<void> Function(MethodCall call)? handler) {
    channel.setMethodCallHandler(
      handler == null ? null : (call) async => handler(call),
    );
  }
}

// 不把字母发件人、邮箱或带拨号指令的地址截成另一个电话号码。
String? normalizeSmsSender(String raw) {
  final address = raw.trim();
  if (!RegExp(r'^\+?[0-9() -]+$').hasMatch(address)) return null;
  return normalizePhoneNumber(address);
}

String? normalizePhoneNumber(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  var digits = raw.replaceAll(RegExp('[^0-9]'), '');
  if (digits.isEmpty) return null;
  final explicitPlus86 = raw.trimLeft().startsWith('+86');
  var strippedCountry = false;
  if (digits.startsWith('0086')) {
    digits = digits.substring(4);
    strippedCountry = true;
  } else if (digits.startsWith('86') &&
      (explicitPlus86 || digits.length >= 12)) {
    digits = digits.substring(2);
    strippedCountry = true;
  }
  if (digits.isEmpty || digits.length > 20) return null;
  if (digits.length == 11 && digits.startsWith('1')) return digits;
  if (strippedCountry &&
      !digits.startsWith('0') &&
      (digits.length == 10 || digits.length == 11) &&
      !(digits.length == 10 &&
          (digits.startsWith('400') || digits.startsWith('800')))) {
    return '0$digits';
  }
  if (digits.length < 3) return null;
  return digits;
}

String? normalizePrefix(String? raw) {
  final trimmed = raw?.trim() ?? '';
  if (!RegExp(r'^[0-9][0-9\s\-]*$').hasMatch(trimmed)) return null;
  final digits = trimmed.replaceAll(RegExp('[^0-9]'), '');
  if (digits.length < 2 || digits.length > 10) return null;
  return digits;
}

String? normalizeKeyword(String? raw) {
  final trimmed = raw?.trim() ?? '';
  if (trimmed.isEmpty || trimmed.length > 30) return null;
  return trimmed;
}

class BlockLogRecord {
  const BlockLogRecord({
    required this.time,
    required this.number,
    required this.rule,
    required this.detail,
    this.type = 'call',
    this.preview = '',
    this.location = '',
    this.name = '',
  });

  factory BlockLogRecord.fromMap(Map<Object?, Object?> map) {
    return BlockLogRecord(
      time: (map['time'] as num?)?.toInt() ?? 0,
      number: map['number'] as String? ?? '',
      rule: map['rule'] as String? ?? '',
      detail: map['detail'] as String? ?? '',
      type: map['type'] as String? ?? 'call',
      preview: map['preview'] as String? ?? '',
      location: map['location'] as String? ?? '',
      name: map['name'] as String? ?? '',
    );
  }

  final int time;
  final String number;
  final String rule;
  final String detail;
  final String type;
  final String preview;
  final String location;
  final String name;
}

class CallBlockerState {
  const CallBlockerState({
    required this.supported,
    required this.roleHeld,
    required this.smsDefault,
    required this.enabled,
    required this.prefixes,
    required this.exactNumbers,
    required this.whitelist,
    required this.citiesMobile,
    required this.citiesLandline,
    required this.keywords,
    required this.blockLog,
    required this.dataVersion,
    required this.dataUpdated,
    required this.dataSource,
    required this.dataLicense,
  });

  factory CallBlockerState.fromMap(Map<Object?, Object?> map) {
    return CallBlockerState(
      supported: map['supported'] == true,
      roleHeld: map['roleHeld'] == true,
      smsDefault: map['smsDefault'] == true,
      enabled: map['enabled'] == true,
      prefixes: _list(map['prefixes']).whereType<String>().toList(),
      exactNumbers: _set(map['exactNumbers']),
      whitelist: _set(map['whitelist']),
      citiesMobile: _set(map['citiesMobile']),
      citiesLandline: _set(map['citiesLandline']),
      keywords: _list(map['keywords']).whereType<String>().toList(),
      blockLog: _list(map['blockLog'])
          .whereType<Map>()
          .map(
            (item) => BlockLogRecord.fromMap(Map<Object?, Object?>.from(item)),
          )
          .where((item) => item.number.isNotEmpty && item.rule.isNotEmpty)
          .toList(),
      dataVersion: map['dataVersion'] as String? ?? '',
      dataUpdated: map['dataUpdated'] as String? ?? '',
      dataSource: map['dataSource'] as String? ?? '',
      dataLicense: map['dataLicense'] as String? ?? '',
    );
  }

  final bool supported;
  final bool roleHeld;
  final bool smsDefault;
  final bool enabled;
  final List<String> prefixes;
  final Set<String> exactNumbers;
  final Set<String> whitelist;
  final Set<String> citiesMobile;
  final Set<String> citiesLandline;
  final List<String> keywords;
  final List<BlockLogRecord> blockLog;
  final String dataVersion;
  final String dataUpdated;
  final String dataSource;
  final String dataLicense;

  static List<Object?> _list(Object? value) =>
      value is List ? value.cast<Object?>() : const [];

  static Set<String> _set(Object? value) =>
      _list(value).whereType<String>().toSet();
}

class CallBlockerCity {
  const CallBlockerCity({
    required this.id,
    required this.province,
    required this.city,
    required this.areaCodes,
  });

  factory CallBlockerCity.fromMap(Map<Object?, Object?> map) {
    return CallBlockerCity(
      id: map['id'] as String? ?? '',
      province: map['province'] as String? ?? '',
      city: map['city'] as String? ?? '',
      areaCodes: map['areaCodes'] is List
          ? (map['areaCodes'] as List).whereType<String>().toList()
          : const [],
    );
  }

  final String id;
  final String province;
  final String city;
  final List<String> areaCodes;
}

class CallBlockerCatalog {
  const CallBlockerCatalog({
    required this.version,
    required this.updated,
    required this.source,
    required this.license,
    required this.cities,
  });

  factory CallBlockerCatalog.fromMap(Map<Object?, Object?> map) {
    final rawCities = map['cities'];
    return CallBlockerCatalog(
      version: map['version'] as String? ?? '',
      updated: map['updated'] as String? ?? '',
      source: map['source'] as String? ?? '',
      license: map['license'] as String? ?? '',
      cities: rawCities is List
          ? rawCities
                .whereType<Map>()
                .map((item) => CallBlockerCity.fromMap(item))
                .where((item) => item.id.isNotEmpty)
                .toList()
          : const [],
    );
  }

  final String version;
  final String updated;
  final String source;
  final String license;
  final List<CallBlockerCity> cities;
}
