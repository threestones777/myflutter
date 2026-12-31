# myflutter

项目使用全局 Flutter 3.50.1、Dart 3.14.0 和 JDK 21。将 Flutter SDK 的 `bin` 目录加入 `PATH`，并在 Android Studio 和 VS Code 中选择同一套 Flutter SDK。

在项目根目录运行：

```sh
flutter pub get
flutter run
```

打包 Android ARM64 安装包：

```sh
flutter build apk --release --target-platform android-arm64 --split-per-abi
```

## 快速便签

在便签编辑页打开「更多操作 → 设置密码」，也可以在「快速便签 → 全部」中打开单条便签的菜单。每条便签都可以单独设密，普通便签仍可直接打开。新建私密便签时，可以先设密码再输入内容。

密码至少 8 个字符。加密便签在列表中显示锁图标和标题，可按标题搜索。标题在本地文件和未加密备份中可见，正文和编辑模式仍以密文保存。未填写标题时显示「已加密便签」，不会截取正文。旧版加密便签首次成功解锁后自动补上标题。

退出编辑页或应用切入后台后会重新上锁。修改或移除密码需要原密码，忘记密码无法找回正文。

便签密码与备份密码独立。恢复后仍需输入备份时该条便签的密码。设密前已经导出的备份不会自动更新。

## Android 备份与恢复

在「个人 → 设置 → 备份与恢复」导出、导入备份或配置坚果云。选择「备份安全」可管理加密设置。首次导出时设置至少 8 个字符的独立密码，建议使用较长且不重复的口令。勾选记住后，应用使用 Android Keystore 保护本机保存的密码。换机、重装或清除记忆后，需要输入导出时的原密码。修改密码只影响之后的备份。

- 「导出」默认生成 `Documents/inTaroAdo/backup-YYYYMMDD-HHmmss.itbak`。只有明确关闭加密才会在本地生成明文 JSON。坚果云仅上传加密文件。
- 「导入」可以选择已有记录，也可以从设备选择文件。旧版 JSON 可直接恢复或另存为加密副本，原有本地和云端明文文件都会保留。转换后请确认能恢复，再按需处理明文原件。
- 便签包括归档和回收站。恢复时，同一 ID 的便签通常会被备份版本覆盖。如果本机便签已加密且备份中的同一条未加密，应用会保留本机版本并提示。其他本地便签会保留。只导入可信来源的文件。

### ITBAK v1 文件格式

文件头依次为 5 字节 ASCII 标识 `ITBAK`、版本字节 `0x01`、16 字节随机盐和 24 字节随机 nonce。使用 libsodium 的 Argon2id 1.3 从 UTF-8 密码原文派生 32 字节密钥，固定 opsLimit 为 2、memLimit 为 64 MiB。正文为 UTF-8 备份 JSON 经 gzip 压缩后使用 XChaCha20-Poly1305 IETF 生成的密文及 16 字节认证标签。整个文件头都参与附加数据认证。解密认证通过后才解压及解析，未压缩的备份上限为 64 MiB。变更算法或参数时应引入新版本，保留旧版本读取能力。

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
