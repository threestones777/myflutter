import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:intaroado/services/note_cipher.dart';

void main() {
  const password = ' 中文私密便签 🔐 ';
  const text = '{"title":"计划 2026","body":"- [ ] 测试加密🌻"}';
  final rejected = throwsA(isA<NoteAuthenticationException>());

  test('创建时至少八个 Unicode 字符，拒绝全空白密码', () async {
    for (final value in ['', '        ', '123456🔐']) {
      await expectLater(NoteCipher.create('one', value), throwsArgumentError);
    }
    final session = await NoteCipher.create('one', '1234567🔐');
    session.dispose();
  });

  test('同一会话多次自动保存独立密文，重开后恢复内容，关闭后密钥不可复用', () async {
    final session = await NoteCipher.create('one', password);
    addTearDown(session.dispose);
    final first = session.encrypt(text);
    final second = session.encrypt(text);
    expect(NoteCipher.isValid(first), isTrue);
    expect(first, isNot(second));
    expect(first, isNot(contains(password)));
    expect(first, isNot(contains('计划')));
    expect(session.decrypt(session.encrypt('')), isEmpty);
    final last = session.encrypt('修改后的便签');
    session.dispose();
    expect(() => session.encrypt(''), throwsStateError);
    expect(() => session.decrypt(first), throwsStateError);

    final restored = await NoteCipher.open('one', password, last);
    addTearDown(restored.dispose);
    expect(restored.decrypt(first), text);
    expect(restored.decrypt(second), text);
    expect(restored.decrypt(last), '修改后的便签');
    expect(restored.decrypt(restored.encrypt('新的内容')), '新的内容');
  });

  test('独立盐值，错误密码和不匹配的便签 ID 均不能开启会话', () async {
    final first = await NoteCipher.create('one', password);
    addTearDown(first.dispose);
    final second = await NoteCipher.create('one', password);
    addTearDown(second.dispose);
    final payload = first.encrypt(text);
    expect(() => second.decrypt(payload), rejected);
    await expectLater(NoteCipher.open('one', '', payload), rejected);
    await expectLater(
      NoteCipher.open('one', password.trim(), payload),
      rejected,
    );
    await expectLater(NoteCipher.open('two', password, payload), rejected);
    expect(first.decrypt(payload), text);
  });

  test('格式检查拒绝无效数据，打开时对头部和密文执行认证', () async {
    final session = await NoteCipher.create('one', password);
    addTearDown(session.dispose);
    final bytes = base64Decode(session.encrypt(text));
    for (final malformed in [
      '',
      'invalid...',
      base64Encode(bytes.sublist(0, 44)),
      base64Encode(Uint8List.fromList(bytes)..[3] = 2),
    ]) {
      expect(NoteCipher.isValid(malformed), isFalse);
      await expectLater(
        NoteCipher.open('one', password, malformed),
        throwsFormatException,
      );
    }
    for (final offset in [4, 20, 44, bytes.length - 1]) {
      final changed = Uint8List.fromList(bytes);
      changed[offset] ^= 1;
      expect(() => session.decrypt(base64Encode(changed)), rejected);
    }
    bytes.last ^= 1;
    await expectLater(
      NoteCipher.open('one', password, base64Encode(bytes)),
      rejected,
    );
  });
}
