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

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
