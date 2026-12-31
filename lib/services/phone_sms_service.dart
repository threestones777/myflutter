import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'app_theme.dart';
import 'mobile_data_plan.dart';
import 'phone_attribution.dart';

class PhoneSmsService {
  const PhoneSmsService();

  static const MethodChannel channel = MethodChannel('intaroado/phone_sms');

  static bool get isSupportedPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  // A dial intent (ACTION_DIAL) that arrived before the page was listening.
  static final ValueNotifier<String?> incomingDial = ValueNotifier<String?>(
    null,
  );

  // A notification tap (new SMS / missed call) that arrived while the app was
  // running.
  static final ValueNotifier<PhoneSmsOpenTarget?> incomingOpen =
      ValueNotifier<PhoneSmsOpenTarget?>(null);

  Future<PhoneSmsState> getState() async {
    final map = await channel.invokeMapMethod<Object?, Object?>('getState');
    return PhoneSmsState.fromMap(map ?? const {});
  }

  Future<PhoneSmsState> requestPermissions(String kind) async {
    final map = await channel.invokeMapMethod<Object?, Object?>(
      'requestPermissions',
      kind,
    );
    return PhoneSmsState.fromMap(map ?? const {});
  }

  Future<bool> requestPhoneRole() async {
    final granted = await channel.invokeMethod<bool>('requestPhoneRole');
    return granted ?? false;
  }

  Future<bool> requestSmsRole() async {
    final granted = await channel.invokeMethod<bool>('requestSmsRole');
    return granted ?? false;
  }

  Future<CallLogPage> getCallLog({
    int offset = 0,
    int limit = 50,
    bool missedOnly = false,
  }) async {
    final page = await _readCallPage(offset, limit, missedOnly);
    if (!missedOnly ||
        (page.missedOnly && page.entries.every((e) => e.isMissed))) {
      return page;
    }

    // 热重载时旧版 Android 仍可能返回全部通话。此时分页偏移也是按全部
    // 通话计算的，必须从头按原始页读取，筛选后再计算未接总数和当前页。
    final entries = <CallLogEntry>[];
    var total = 0;
    var rawOffset = 0;
    while (true) {
      final raw = await _readCallPage(rawOffset, 500, false);
      for (final entry in raw.entries) {
        if (!entry.isMissed) continue;
        if (total >= offset && entries.length < limit) entries.add(entry);
        total++;
      }
      rawOffset += raw.entries.length;
      if (!raw.hasMore || raw.entries.isEmpty || rawOffset >= raw.total) break;
    }
    return CallLogPage(
      entries: entries,
      total: total,
      hasMore: offset + entries.length < total,
      missedOnly: true,
    );
  }

  Future<CallLogPage> _readCallPage(
    int offset,
    int limit,
    bool missedOnly,
  ) async {
    final map = await channel.invokeMapMethod<Object?, Object?>('getCallLog', {
      'offset': offset,
      'limit': limit,
      'missedOnly': missedOnly,
    });
    final entries = ((map?['entries'] as List?) ?? const [])
        .whereType<Map>()
        .map((item) => CallLogEntry.fromMap(Map<Object?, Object?>.from(item)))
        .where((item) => item.number.isNotEmpty)
        .toList();
    final total = (map?['total'] as num?)?.toInt() ?? entries.length;
    return CallLogPage(
      entries: entries,
      hasMore: map?['hasMore'] == true,
      total: total,
      missedOnly: map?['missedOnly'] == true,
    );
  }

  Future<Map<String, PhoneAttribution>> getAttributions(
    List<String> numbers,
  ) async {
    if (numbers.isEmpty) return const {};
    final map = await channel.invokeMapMethod<String, Object?>(
      'getPhoneAttributions',
      numbers,
    );
    final result = <String, PhoneAttribution>{};
    map?.forEach((number, value) {
      if (value is Map) {
        result[number] = PhoneAttribution.fromMap(
          Map<Object?, Object?>.from(value),
        );
      }
    });
    return result;
  }

  Future<Map<String, String>> getContactNames(List<String> numbers) async {
    if (numbers.isEmpty) return const {};
    final map = await channel.invokeMapMethod<String, Object?>(
      'getContactNames',
      numbers,
    );
    final result = <String, String>{};
    map?.forEach((number, value) {
      if (value is String && value.trim().isNotEmpty) {
        result[number] = value;
      }
    });
    return result;
  }

  Future<List<SmsConversation>> getConversations() async {
    final list = await channel.invokeListMethod<Object?>('getConversations');
    return (list ?? const [])
        .whereType<Map>()
        .map(
          (item) => SmsConversation.fromMap(Map<Object?, Object?>.from(item)),
        )
        .toList();
  }

  Future<List<MobileUsageDay>> getDailyMobileUsage({
    DateTime? calibratedAt,
  }) async {
    if (!isSupportedPlatform) throw UnsupportedError('Android only');
    final rows = await channel.invokeListMethod<Object?>(
      'getDailyMobileUsage',
      calibratedAt?.millisecondsSinceEpoch,
    );
    if (rows == null || rows.isEmpty) {
      throw const FormatException('Missing daily usage');
    }
    return rows.map(MobileUsageDay.fromPlatform).toList(growable: false);
  }

  Future<void> openUsageAccessSettings() =>
      channel.invokeMethod<void>('openUsageAccessSettings');

  Future<List<SmsMessage>> getThread(int threadId) async {
    final list = await channel.invokeListMethod<Object?>('getThread', {
      'threadId': threadId,
    });
    return (list ?? const [])
        .whereType<Map>()
        .map((item) => SmsMessage.fromMap(Map<Object?, Object?>.from(item)))
        .toList();
  }

  Future<void> markThreadRead(int threadId) =>
      channel.invokeMethod<void>('markThreadRead', threadId);

  Future<void> deleteCallLogEntry(int id) =>
      channel.invokeMethod<void>('deleteCallLogEntry', id);

  Future<void> deleteConversation(int threadId) =>
      channel.invokeMethod<void>('deleteConversation', threadId);

  Future<int?> getMessageThreadId(int messageId) =>
      channel.invokeMethod<int>('getMessageThreadId', messageId);

  Future<void> deleteMessage(int id) =>
      channel.invokeMethod<void>('deleteMessage', id);

  Future<int?> sendSms({required String address, required String body}) =>
      channel.invokeMethod<int>('sendSms', {'address': address, 'body': body});

  Future<void> dial(String number) =>
      channel.invokeMethod<void>('dial', number);

  Future<String?> takePendingDialNumber() =>
      channel.invokeMethod<String>('takePendingDialNumber');

  Future<PhoneSmsOpenTarget?> takePendingOpen() async {
    final map = await channel.invokeMapMethod<Object?, Object?>(
      'takePendingOpen',
    );
    return map == null ? null : PhoneSmsOpenTarget.fromMap(map);
  }

  static void setEventHandler(Future<void> Function(MethodCall call)? handler) {
    channel.setMethodCallHandler(
      handler == null ? null : (call) async => handler(call),
    );
  }

  /// Pushes the active palette to the native in-call screen so it can follow
  /// the app theme. Fire-and-forget; failures (e.g. engine detached, tests)
  /// are ignored.
  static Future<void> syncInCallTheme(AppPalette palette) async {
    if (!isSupportedPlatform) return;
    String hex(Color color) =>
        '#${color.toARGB32().toRadixString(16).padLeft(8, '0')}';
    try {
      await channel.invokeMethod<void>('setThemeColors', {
        'main': hex(palette.main),
        'heroEnd': hex(palette.heroEnd),
        'onMain': hex(palette.onMain),
        'accent': hex(palette.accent),
        'onAccent': hex(palette.onAccent),
        'danger': hex(palette.danger),
        'success': hex(palette.success),
        'bg': hex(palette.bg),
        'surface': hex(palette.surface),
        'text': hex(palette.text),
        'textSecondary': hex(palette.textSecondary),
      });
    } on Exception catch (error) {
      debugPrint('Could not sync the in-call theme: $error');
    }
  }
}

class PhoneSmsOpenTarget {
  const PhoneSmsOpenTarget({required this.kind, this.address, this.threadId});

  factory PhoneSmsOpenTarget.fromMap(Map<Object?, Object?> map) {
    return PhoneSmsOpenTarget(
      kind: map['kind'] as String? ?? '',
      address: map['address'] as String?,
      threadId: (map['threadId'] as num?)?.toInt(),
    );
  }

  static const kindCalls = 'calls';
  static const kindSms = 'sms';

  final String kind;
  final String? address;
  final int? threadId;
}

class PhoneSmsState {
  const PhoneSmsState({
    required this.supported,
    required this.phoneDefault,
    required this.smsDefault,
    required this.callLogGranted,
    required this.callLogWriteGranted,
    required this.smsGranted,
    required this.callGranted,
    required this.contactsGranted,
  });

  const PhoneSmsState.initial()
    : supported = true,
      phoneDefault = false,
      smsDefault = false,
      callLogGranted = false,
      callLogWriteGranted = false,
      smsGranted = false,
      callGranted = false,
      contactsGranted = false;

  factory PhoneSmsState.fromMap(Map<Object?, Object?> map) {
    return PhoneSmsState(
      supported: map['supported'] != false,
      phoneDefault: map['phoneDefault'] == true,
      smsDefault: map['smsDefault'] == true,
      callLogGranted: map['callLogGranted'] == true,
      callLogWriteGranted: map['callLogWriteGranted'] == true,
      smsGranted: map['smsGranted'] == true,
      callGranted: map['callGranted'] == true,
      contactsGranted: map['contactsGranted'] == true,
    );
  }

  final bool supported;
  final bool phoneDefault;
  final bool smsDefault;
  final bool callLogGranted;
  final bool callLogWriteGranted;
  final bool smsGranted;
  final bool callGranted;
  final bool contactsGranted;
}

class CallLogPage {
  const CallLogPage({
    required this.entries,
    required this.hasMore,
    required this.total,
    this.missedOnly = false,
  });

  final List<CallLogEntry> entries;
  final bool hasMore;
  final int total;
  final bool missedOnly;
}

class CallLogEntry {
  const CallLogEntry({
    required this.id,
    required this.number,
    required this.date,
    required this.duration,
    required this.type,
  });

  factory CallLogEntry.fromMap(Map<Object?, Object?> map) {
    return CallLogEntry(
      id: (map['id'] as num?)?.toInt() ?? -1,
      number: map['number'] as String? ?? '',
      date: (map['date'] as num?)?.toInt() ?? 0,
      duration: (map['duration'] as num?)?.toInt() ?? 0,
      type: (map['type'] as num?)?.toInt() ?? 0,
    );
  }

  static const typeIncoming = 1;
  static const typeOutgoing = 2;
  static const typeMissed = 3;
  static const typeVoicemail = 4;
  static const typeRejected = 5;
  static const typeBlocked = 6;

  bool get isMissed =>
      type == typeMissed || type == typeRejected || type == typeBlocked;

  final int id;
  final String number;
  final int date;
  final int duration;
  final int type;
}

class SmsConversation {
  const SmsConversation({
    required this.threadId,
    required this.address,
    required this.snippet,
    required this.date,
    required this.unread,
  });

  factory SmsConversation.fromMap(Map<Object?, Object?> map) {
    return SmsConversation(
      threadId: (map['threadId'] as num?)?.toInt() ?? -1,
      address: map['address'] as String? ?? '',
      snippet: map['snippet'] as String? ?? '',
      date: (map['date'] as num?)?.toInt() ?? 0,
      unread: (map['unread'] as num?)?.toInt() ?? 0,
    );
  }

  final int threadId;
  final String address;
  final String snippet;
  final int date;
  final int unread;
}

class SmsMessage {
  const SmsMessage({
    this.id = -1,
    required this.address,
    required this.body,
    required this.date,
    required this.type,
  });

  factory SmsMessage.fromMap(Map<Object?, Object?> map) {
    return SmsMessage(
      id: (map['id'] as num?)?.toInt() ?? -1,
      address: map['address'] as String? ?? '',
      body: map['body'] as String? ?? '',
      date: (map['date'] as num?)?.toInt() ?? 0,
      type: (map['type'] as num?)?.toInt() ?? 0,
    );
  }

  static const typeInbox = 1;
  static const typeSent = 2;

  final int id;
  final String address;
  final String body;
  final int date;
  final int type;
}

String formatPhoneSmsTime(int milliseconds) {
  if (milliseconds <= 0) return '';
  final time = DateTime.fromMillisecondsSinceEpoch(milliseconds);
  final now = DateTime.now();
  final sameDay =
      time.year == now.year && time.month == now.month && time.day == now.day;
  if (sameDay) return DateFormat('HH:mm').format(time);
  if (time.year == now.year) return DateFormat('M/d').format(time);
  return DateFormat('yyyy/M/d').format(time);
}

/// 短信详情里的完整时间，精确到年月日时分秒并带上星期几；当年省略年份。
String formatPhoneSmsFullTime(int milliseconds) {
  if (milliseconds <= 0) return '';
  final time = DateTime.fromMillisecondsSinceEpoch(milliseconds);
  final now = DateTime.now();
  final date = time.year == now.year
      ? DateFormat('MM-dd').format(time)
      : DateFormat('yyyy-MM-dd').format(time);
  final weekday = _smsWeekdayNames[time.weekday - 1];
  return '$date ${DateFormat('HH:mm:ss').format(time)} $weekday';
}

const List<String> _smsWeekdayNames = [
  '星期一',
  '星期二',
  '星期三',
  '星期四',
  '星期五',
  '星期六',
  '星期日',
];
