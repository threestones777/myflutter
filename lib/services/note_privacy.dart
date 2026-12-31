import 'dart:async';

import 'package:flutter/services.dart';

/// 编辑器和密码对话框可能同时可见，最后一层关闭后再恢复最近任务预览。
abstract final class NotePrivacy {
  static const _channel = MethodChannel('intaroado/note_privacy');
  static final _owners = Set<Object>.identity();

  static void setPrivate(Object owner, bool enabled) {
    final wasPrivate = _owners.isNotEmpty;
    if (enabled) {
      _owners.add(owner);
    } else {
      _owners.remove(owner);
    }
    if (wasPrivate != _owners.isNotEmpty) {
      unawaited(_update(_owners.isNotEmpty));
    }
  }

  static Future<void> _update(bool enabled) async {
    try {
      await _channel.invokeMethod<void>('setPrivate', enabled);
    } on Exception {
      // 平台不支持最近任务预览控制时，编辑页仍会在失去焦点时锁定。
    }
  }
}
