import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'note_cipher.dart';

enum NoteMode { text, markdown, checklist }

enum NoteFolder { active, archived, trash }

@immutable
class QuickNote {
  const QuickNote({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.title = '',
    this.body = '',
    this.mode = NoteMode.text,
    this.color = 0,
    this.pinned = false,
    this.archived = false,
    this.trashed = false,
  }) : _payload = null;

  // 列表只公开用户填写的标题，正文和清单模式仅在密文里保留。
  QuickNote._sealed(QuickNote note, String payload, {String? displayTitle})
    : id = note.id,
      createdAt = note.createdAt,
      updatedAt = note.updatedAt,
      pinned = note.pinned,
      color = note.color,
      archived = note.archived,
      trashed = note.trashed,
      title = displayTitle ?? note.title,
      body = '',
      mode = NoteMode.text,
      _payload = payload;

  static final _random = Random.secure();

  factory QuickNote.draft() {
    final now = DateTime.now();
    final suffix = _random.nextInt(1 << 32).toRadixString(36);
    return QuickNote(
      id: '${now.microsecondsSinceEpoch}-$suffix',
      createdAt: now,
      updatedAt: now,
    );
  }

  final String id;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String title;
  final String body;
  final NoteMode mode;
  final int color;
  final bool pinned;
  final bool archived;
  final bool trashed;

  final String? _payload;
  bool get isLocked => _payload != null;
  bool get isEmpty => !isLocked && title.trim().isEmpty && body.trim().isEmpty;

  NoteFolder get folder => trashed
      ? NoteFolder.trash
      : archived
      ? NoteFolder.archived
      : NoteFolder.active;

  QuickNote copyWith({
    String? id,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? title,
    String? body,
    NoteMode? mode,
    int? color,
    bool? pinned,
    bool? archived,
    bool? trashed,
  }) {
    if (isLocked) throw StateError('Unlock the note before editing');
    return QuickNote(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      title: title ?? this.title,
      body: body ?? this.body,
      mode: mode ?? this.mode,
      color: color ?? this.color,
      pinned: pinned ?? this.pinned,
      archived: archived ?? this.archived,
      trashed: trashed ?? this.trashed,
    );
  }

  Map<String, Object> toJson() => {
    'id': id,
    'createdAt': createdAt.microsecondsSinceEpoch,
    'updatedAt': updatedAt.microsecondsSinceEpoch,
    if (isLocked) ...{
      'displayTitle': title,
      'encryptedContent': _payload!,
    } else
      ..._content,
    'color': color,
    'pinned': pinned,
    'archived': archived,
    'trashed': trashed,
  };

  Map<String, String> get _content => {
    'title': title,
    'body': body,
    'mode': mode.name,
  };

  factory QuickNote.fromJson(Map<String, dynamic> json) {
    final note = QuickNote(
      id: json['id'] as String,
      createdAt: DateTime.fromMicrosecondsSinceEpoch(json['createdAt'] as int),
      updatedAt: DateTime.fromMicrosecondsSinceEpoch(json['updatedAt'] as int),
      color: json['color'] as int,
      pinned: json['pinned'] as bool,
      archived: json['archived'] as bool,
      trashed: json['trashed'] as bool,
    );
    if (!json.containsKey('encryptedContent')) return note._withContent(json);
    final payload = json['encryptedContent'];
    final displayTitle = json['displayTitle'];
    if (payload is! String ||
        !NoteCipher.isValid(payload) ||
        (json.containsKey('displayTitle') && displayTitle is! String) ||
        const ['title', 'body', 'mode'].any(json.containsKey)) {
      throw const FormatException('Invalid encrypted note');
    }
    return QuickNote._sealed(
      note,
      payload,
      displayTitle: displayTitle as String?,
    );
  }

  QuickNote _withContent(Map<String, dynamic> content) => QuickNote(
    id: id,
    createdAt: createdAt,
    updatedAt: updatedAt,
    color: color,
    pinned: pinned,
    archived: archived,
    trashed: trashed,
    title: content['title'] as String,
    body: content['body'] as String,
    mode: NoteMode.values.byName(content['mode'] as String),
  );

  QuickNote _seal(NoteCipher cipher) =>
      QuickNote._sealed(this, cipher.encrypt(jsonEncode(_content)));
}

/// 仅由正在编辑的页面持有。每次写入后绑定新版本，旧会话不能覆盖改密后的内容。
final class NoteSession {
  NoteSession._(this._record, this._cipher);
  QuickNote _record;
  final NoteCipher _cipher;
  bool _closed = false;

  QuickNote read() => _record._withContent(
    jsonDecode(_cipher.decrypt(_record._payload!)) as Map<String, dynamic>,
  );

  void dispose() {
    if (_closed) return;
    _closed = true;
    _cipher.dispose();
  }
}

/// 逐条保存在应用私有目录。只有磁盘提交成功，界面才收到数据变更。
class NotesStore extends ChangeNotifier {
  NotesStore({this._directory});

  Directory? _directory;
  final _notes = <String, QuickNote>{};
  final _purged = <String>{};
  // 给临时文件的 .json.tmp 后缀留出空间。
  static final _validId = RegExp(r'^[a-zA-Z0-9_-]{1,246}$');
  Future<void> _pending = Future.value();
  bool _disposed = false;
  bool _loaded = false;
  int _unreadableCount = 0;

  bool get loaded => _loaded;
  int get unreadableCount => _unreadableCount;
  QuickNote? find(String id) => _notes[id];

  static int _newest(QuickNote a, QuickNote b) {
    final order = b.updatedAt.compareTo(a.updatedAt);
    return order == 0 ? b.id.compareTo(a.id) : order;
  }

  int get activeCount =>
      _notes.values.where((note) => note.folder == NoteFolder.active).length;

  /// 个人页与完整列表共用置顶排序，排好后再取前三条。
  List<QuickNote> get recent => list().take(3).toList(growable: false);

  List<QuickNote> list({
    NoteFolder folder = NoteFolder.active,
    String query = '',
  }) {
    final key = query.trim().toLowerCase();
    final result = _notes.values
        .where(
          (note) =>
              note.folder == folder &&
              (key.isEmpty ||
                  note.title.toLowerCase().contains(key) ||
                  (!note.isLocked && note.body.toLowerCase().contains(key))),
        )
        .toList();
    result.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return _newest(a, b);
    });
    return result;
  }

  /// 读写与备份共用队列。将失败抛给调用方，并允许下次重试。
  Future<T> _enqueue<T>(Future<T> Function() operation) {
    final result = _pending.then<T>((_) => operation());
    _pending = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<void> load() => _enqueue(_loadIfNeeded);

  Future<void> _loadIfNeeded({bool notify = true}) async {
    if (_loaded) return;
    final directory = _directory ??= Directory(
      p.join((await getApplicationSupportDirectory()).path, 'notes'),
    );
    await directory.create(recursive: true);
    final notes = <String, QuickNote>{};
    var unreadable = 0;
    await for (final entry in directory.list(followLinks: false)) {
      if (entry is! File || p.extension(entry.path) != '.json') continue;
      try {
        final json = jsonDecode(await entry.readAsString());
        final note = QuickNote.fromJson(json as Map<String, dynamic>);
        if (!_isValid(note) || '${note.id}.json' != p.basename(entry.path)) {
          throw const FormatException('Invalid note');
        }
        notes[note.id] = note;
      } on Object {
        // 单份文件损坏时保留原件，不影响其他便签。
        unreadable++;
      }
    }
    _notes.addAll(notes);
    _unreadableCount = unreadable;
    _loaded = true;
    if (notify && !_disposed) notifyListeners();
  }

  static bool _isValid(QuickNote note) =>
      _validId.hasMatch(note.id) && note.color >= 0 && note.color <= 5;

  static void validateBackup(List<QuickNote> notes) {
    final ids = <String>{};
    for (final note in notes) {
      if (!_isValid(note) || !ids.add(note.id.toLowerCase())) {
        throw const FormatException('Invalid or duplicate note');
      }
    }
  }

  /// 等待已排队的编辑落盘，包含归档和回收站，避免静默导出残缺数据。
  Future<List<QuickNote>> snapshot() => _enqueue(() async {
    await _loadIfNeeded();
    if (unreadableCount > 0) {
      throw const FormatException('Some notes could not be read');
    }
    final notes = List<QuickNote>.unmodifiable(_notes.values);
    validateBackup(notes);
    return notes;
  });

  /// 同 ID 使用备份的完整记录，包括时间戳。未出现在备份中的本地记录保留。
  Future<int> restore(List<QuickNote> notes) {
    final batch = List<QuickNote>.of(notes);
    return _enqueue(() async {
      validateBackup(batch);
      if (batch.isEmpty) return 0;
      await _loadIfNeeded(notify: false);
      // 旧备份中的明文不能把本机已加锁的便签变回普通便签。
      batch.removeWhere(
        (note) => !note.isLocked && _notes[note.id]?.isLocked == true,
      );
      if (batch.isNotEmpty) await _commit(batch);
      return batch.length;
    });
  }

  File _file(String id) => File(p.join(_directory!.path, '$id.json'));

  /// 旧版只有密文。首次成功解锁后补齐列表标题，保留原密文和修改时间。
  Future<NoteSession> unlock(String id, String password) => _enqueue(() async {
    await _loadIfNeeded();
    final session = await _open(id, password);
    if (session._record.title.isNotEmpty) return session;
    try {
      final note = session.read();
      if (note.title.isNotEmpty) {
        final sealed = QuickNote._sealed(note, session._record._payload!);
        await _commit([sealed]);
        session._record = sealed;
      }
    } on FileSystemException {
      // 标题补写失败时仍允许阅读，下次保存或解锁再补写。
    } catch (_) {
      session.dispose();
      rethrow;
    }
    return session;
  });

  Future<NoteSession> _open(String id, String password) async {
    final record = _notes[id];
    if (record == null || !record.isLocked) throw StateError('No locked note');
    final cipher = await NoteCipher.open(id, password, record._payload!);
    return NoteSession._(record, cipher);
  }

  Future<NoteSession> setPassword(QuickNote note, String password) =>
      _enqueue(() async {
        await _loadIfNeeded();
        _requireAccess(note.id, null);
        return _protect(note, password);
      });

  Future<NoteSession> changePassword(String id, String current, String next) =>
      _enqueue(() async {
        await _loadIfNeeded();
        final session = await _open(id, current);
        try {
          return await _protect(session.read(), next);
        } finally {
          session.dispose();
        }
      });

  Future<void> removePassword(String id, String current) => _enqueue(() async {
    await _loadIfNeeded();
    final session = await _open(id, current);
    try {
      await _commit([_updated(session.read())]);
    } finally {
      session.dispose();
    }
  });

  Future<NoteSession> _protect(QuickNote note, String password) async {
    final updated = _updated(note);
    final cipher = await NoteCipher.create(note.id, password);
    try {
      final sealed = updated._seal(cipher);
      await _commit([sealed]);
      return NoteSession._(sealed, cipher);
    } catch (_) {
      cipher.dispose();
      rethrow;
    }
  }

  void _requireAccess(String id, NoteSession? session) {
    final record = _notes[id];
    if (session == null
        ? record?.isLocked == true
        : session._closed || !identical(session._record, record)) {
      throw StateError('The note is locked or has changed');
    }
  }

  QuickNote _updated(QuickNote note) {
    if (!_isValid(note)) throw ArgumentError('Invalid note ID or color');
    if (_purged.contains(note.id)) throw StateError('Note was purged');
    final previous = _notes[note.id];
    final now = DateTime.now();
    final last = previous?.updatedAt;
    return note.copyWith(
      createdAt: previous?.createdAt,
      updatedAt: last != null && !now.isAfter(last)
          ? last.add(const Duration(microseconds: 1))
          : now,
    );
  }

  Future<void> save(QuickNote note, {NoteSession? session}) => _enqueue(
    () async {
      await _loadIfNeeded();
      _requireAccess(note.id, session);
      final updated = _updated(note);
      if (!_notes.containsKey(note.id) && note.isEmpty) return;
      final record = session == null ? updated : updated._seal(session._cipher);
      await _commit([record]);
      if (session != null) session._record = record;
    },
  );

  /// 整批先写临时文件，全部写好再逐条原子替换，空间不足时保留原件。
  Future<void> _commit(List<QuickNote> notes) async {
    final staged = <File>[];
    var committed = 0;
    try {
      for (final note in notes) {
        final target = _file(note.id);
        final type = await FileSystemEntity.type(
          target.path,
          followLinks: false,
        );
        if (_notes.containsKey(note.id)) {
          if (type != FileSystemEntityType.file) {
            throw FileSystemException('Saved note is missing', target.path);
          }
        } else if (type != FileSystemEntityType.notFound) {
          throw StateError('Note file already exists and could not be loaded');
        }
        final temporary = File('${target.path}.tmp');
        final tempType = await FileSystemEntity.type(
          temporary.path,
          followLinks: false,
        );
        if (tempType != FileSystemEntityType.notFound &&
            tempType != FileSystemEntityType.file) {
          throw FileSystemException('Invalid temporary file', temporary.path);
        }
        staged.add(temporary);
        await temporary.writeAsString(jsonEncode(note), flush: true);
      }
      for (final note in notes) {
        await staged[committed].rename(_file(note.id).path);
        committed++;
      }
    } finally {
      // 即使系统中途拒绝重命名，内存也只反映已经落盘的记录。
      for (final note in notes.take(committed)) {
        _notes[note.id] = note;
        _purged.remove(note.id);
      }
      if (committed > 0 && !_disposed) notifyListeners();
      for (final temporary in staged.skip(committed)) {
        try {
          await temporary.delete();
        } on FileSystemException {
          // 清理失败不能掩盖写入错误，残留临时文件将在重试时覆盖。
        }
      }
    }
  }

  Future<void> purge(String id, {NoteSession? session}) => _enqueue(() async {
    await _loadIfNeeded();
    _requireAccess(id, session);
    if (_notes[id]?.trashed != true) {
      throw StateError('Only trashed notes can be purged');
    }
    await _file(id).delete();
    // 同一会话内延迟到达的编辑器回调不能重新写回已彻底删除的便签。
    _purged.add(id);
    _notes.remove(id);
    if (!_disposed) notifyListeners();
  });

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
