import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class ContactsService {
  const ContactsService();

  static const MethodChannel channel = MethodChannel('intaroado/contacts');

  static bool get isSupportedPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  // A contacts intent (view / edit / insert) that arrived while the app was
  // running.
  static final ValueNotifier<ContactOpenTarget?> incomingOpen =
      ValueNotifier<ContactOpenTarget?>(null);

  Future<ContactsState> getState() async {
    final map = await channel.invokeMapMethod<Object?, Object?>('getState');
    return ContactsState.fromMap(map ?? const {});
  }

  Future<ContactsState> requestPermissions(String kind) async {
    final map = await channel.invokeMapMethod<Object?, Object?>(
      'requestPermissions',
      kind,
    );
    return ContactsState.fromMap(map ?? const {});
  }

  Future<List<ContactEntry>> listContacts() async {
    final list = await channel.invokeListMethod<Object?>('listContacts');
    return (list ?? const [])
        .whereType<Map>()
        .map((item) => ContactEntry.fromMap(Map<Object?, Object?>.from(item)))
        .where((item) => item.id > 0)
        .toList();
  }

  Future<ContactEntry?> getContact(int id) async {
    final map = await channel.invokeMapMethod<Object?, Object?>(
      'getContact',
      id,
    );
    if (map == null) return null;
    final contact = ContactEntry.fromMap(map);
    return contact.id > 0 ? contact : null;
  }

  Future<ContactEntry?> saveContact({
    int? id,
    required String name,
    required List<String> phones,
  }) async {
    final map = await channel.invokeMapMethod<Object?, Object?>('saveContact', {
      'id': id,
      'name': name,
      'phones': phones,
    });
    return map == null ? null : ContactEntry.fromMap(map);
  }

  Future<void> deleteContact(int id) =>
      channel.invokeMethod<void>('deleteContact', id);

  Future<ContactOpenTarget?> takePendingOpen() async {
    final map = await channel.invokeMapMethod<Object?, Object?>(
      'takePendingOpen',
    );
    return map == null ? null : ContactOpenTarget.fromMap(map);
  }

  static void setEventHandler(Future<void> Function(MethodCall call)? handler) {
    channel.setMethodCallHandler(
      handler == null ? null : (call) async => handler(call),
    );
  }
}

class ContactOpenTarget {
  const ContactOpenTarget({required this.kind, this.id, this.name, this.phone});

  factory ContactOpenTarget.fromMap(Map<Object?, Object?> map) {
    return ContactOpenTarget(
      kind: map['kind'] as String? ?? '',
      id: (map['id'] as num?)?.toInt(),
      name: map['name'] as String?,
      phone: map['phone'] as String?,
    );
  }

  static const kindContacts = 'contacts';
  static const kindContact = 'contact';
  static const kindEdit = 'edit';
  static const kindInsert = 'insert';

  final String kind;
  final int? id;
  final String? name;
  final String? phone;
}

class ContactsState {
  const ContactsState({
    required this.supported,
    required this.readGranted,
    required this.writeGranted,
  });

  const ContactsState.initial()
    : supported = true,
      readGranted = false,
      writeGranted = false;

  factory ContactsState.fromMap(Map<Object?, Object?> map) {
    return ContactsState(
      supported: map['supported'] != false,
      readGranted: map['readGranted'] == true,
      writeGranted: map['writeGranted'] == true,
    );
  }

  final bool supported;
  final bool readGranted;
  final bool writeGranted;
}

class ContactEntry {
  const ContactEntry({
    required this.id,
    required this.name,
    required this.phones,
  });

  factory ContactEntry.fromMap(Map<Object?, Object?> map) {
    final rawPhones = map['phones'];
    final phones = <String>[];
    if (rawPhones is List) {
      for (final value in rawPhones) {
        if (value is! String) continue;
        final phone = value.trim();
        if (phone.isNotEmpty && !phones.contains(phone)) phones.add(phone);
      }
    }
    return ContactEntry(
      id: (map['id'] as num?)?.toInt() ?? -1,
      name: (map['name'] as String? ?? '').trim(),
      phones: phones,
    );
  }

  final int id;
  final String name;
  final List<String> phones;

  String get displayName {
    if (name.isNotEmpty) return name;
    if (phones.isNotEmpty) return phones.first;
    return '';
  }
}
