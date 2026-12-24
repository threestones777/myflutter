import 'dart:async';

import 'package:flutter/services.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../services/novel_service.dart';
import '../services/system_fonts.dart';

/// 阅读时隐藏系统栏，切到后台先保存进度，回到书架再恢复系统栏。
class ReaderLifecycle extends AppLifecycleListener {
  ReaderLifecycle({required VoidCallback saveProgress})
    : super(onInactive: saveProgress, onPause: saveProgress, onResume: _enter) {
    _enter();
  }

  static void _enter() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }
}

@immutable
class ReaderTheme {
  const ReaderTheme({
    required this.background,
    required this.text,
    required this.surface,
    required this.accent,
  });

  final Color background;
  final Color text;
  final Color surface;
  final Color accent;
}

const List<ReaderTheme> readerThemes = [
  ReaderTheme(
    background: Color(0xFFF7F0E1),
    text: Color(0xFF3D332A),
    surface: Color(0xFFEFE5D0),
    accent: Color(0xFF8A6D46),
  ),
  ReaderTheme(
    background: Color(0xFFFFFFFF),
    text: Color(0xFF1F2328),
    surface: Color(0xFFF2F3F5),
    accent: Color(0xFF1C3C31),
  ),
  ReaderTheme(
    background: Color(0xFFE7F3E7),
    text: Color(0xFF25362A),
    surface: Color(0xFFD8EBD8),
    accent: Color(0xFF3B7A4A),
  ),
  ReaderTheme(
    background: Color(0xFF16181C),
    text: Color(0xFFC9CCD1),
    surface: Color(0xFF23262C),
    accent: Color(0xFF8FA3B8),
  ),
];

/// 阅读偏好：行高为字号的倍数，行间另加固定间隔。
@immutable
class ReaderSettings {
  const ReaderSettings({
    this.fontSize = NovelService.defaultFontSize,
    this.lineSpacingIndex = 1,
    this.pageTurnMode = 0,
    this.firstLineIndent = true,
    this.themeIndex = 0,
    this.fontFamilyId = SystemFontsService.defaultFontId,
  });

  static const _lineHeights = [1.45, 1.6, 1.8];
  static const _lineSpacings = <double>[4, 10, 18];

  final double fontSize;
  final int lineSpacingIndex;
  final int pageTurnMode;

  /// 段落首行是否缩进两字。
  final bool firstLineIndent;
  final int themeIndex;

  /// 系统字体标识；`system` 表示内置默认字体。
  final String fontFamilyId;

  ReaderTheme get theme => readerThemes[themeIndex];
  double get lineHeight => _lineHeights[lineSpacingIndex];
  double get lineSpacing => _lineSpacings[lineSpacingIndex];

  ReaderSettings copyWith({
    double? fontSize,
    int? lineSpacingIndex,
    int? pageTurnMode,
    bool? firstLineIndent,
    int? themeIndex,
    String? fontFamilyId,
  }) {
    return ReaderSettings(
      fontSize: (fontSize ?? this.fontSize)
          .clamp(NovelService.minFontSize, NovelService.maxFontSize)
          .toDouble(),
      lineSpacingIndex: (lineSpacingIndex ?? this.lineSpacingIndex).clamp(
        0,
        _lineHeights.length - 1,
      ),
      pageTurnMode: (pageTurnMode ?? this.pageTurnMode).clamp(0, 2),
      firstLineIndent: firstLineIndent ?? this.firstLineIndent,
      themeIndex: (themeIndex ?? this.themeIndex).clamp(
        0,
        readerThemes.length - 1,
      ),
      fontFamilyId: fontFamilyId ?? this.fontFamilyId,
    );
  }

  static Future<ReaderSettings> load() async {
    // 兼容旧版保存的、超出当前滑杆范围的字号。
    return const ReaderSettings().copyWith(
      fontSize: await NovelService.loadFontSize(),
      lineSpacingIndex: await NovelService.loadLineSpacingIndex(),
      pageTurnMode: await NovelService.loadPageTurnMode(),
      firstLineIndent: await NovelService.loadFirstLineIndent(),
      themeIndex: await NovelService.loadThemeIndex(),
      fontFamilyId: await NovelService.loadFontFamily(),
    );
  }

  Future<void> saveChanges(ReaderSettings previous) async {
    await Future.wait([
      if (fontSize != previous.fontSize) NovelService.saveFontSize(fontSize),
      if (lineSpacingIndex != previous.lineSpacingIndex)
        NovelService.saveLineSpacingIndex(lineSpacingIndex),
      if (pageTurnMode != previous.pageTurnMode)
        NovelService.savePageTurnMode(pageTurnMode),
      if (firstLineIndent != previous.firstLineIndent)
        NovelService.saveFirstLineIndent(firstLineIndent),
      if (themeIndex != previous.themeIndex)
        NovelService.saveThemeIndex(themeIndex),
      if (fontFamilyId != previous.fontFamilyId)
        NovelService.saveFontFamily(fontFamilyId),
    ]);
  }
}

enum ReaderSettingsSection { font, appearance, all }

Future<void> showReaderSettings(
  BuildContext context, {
  required ReaderSettingsSection section,
  required ReaderSettings settings,
  required ValueChanged<ReaderSettings> onChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    clipBehavior: Clip.antiAlias,
    builder: (_) => _ReaderSettingsSheet(
      section: section,
      settings: settings,
      onChanged: onChanged,
    ),
  );
}

class _ReaderSettingsSheet extends StatefulWidget {
  const _ReaderSettingsSheet({
    required this.section,
    required this.settings,
    required this.onChanged,
  });

  final ReaderSettingsSection section;
  final ReaderSettings settings;
  final ValueChanged<ReaderSettings> onChanged;

  @override
  State<_ReaderSettingsSheet> createState() => _ReaderSettingsSheetState();
}

class _ReaderSettingsSheetState extends State<_ReaderSettingsSheet> {
  late ReaderSettings _settings = widget.settings;
  List<SystemFont> _fonts = const [];
  final Set<String> _previewReady = {};
  ReaderTheme get _theme => _settings.theme;

  @override
  void initState() {
    super.initState();
    if (widget.section != ReaderSettingsSection.appearance) {
      unawaited(_loadFonts());
    }
  }

  Future<void> _loadFonts() async {
    final fonts = await SystemFontsService.list();
    if (!mounted) return;
    if (fonts.isNotEmpty) setState(() => _fonts = fonts);
    for (final font in fonts) {
      final family = await SystemFontsService.familyForId(font.id);
      if (!mounted) return;
      if (family != null) setState(() => _previewReady.add(font.id));
    }
  }

  void _update(ReaderSettings next) {
    if (next.fontSize == _settings.fontSize &&
        next.lineSpacingIndex == _settings.lineSpacingIndex &&
        next.pageTurnMode == _settings.pageTurnMode &&
        next.firstLineIndent == _settings.firstLineIndent &&
        next.themeIndex == _settings.themeIndex &&
        next.fontFamilyId == _settings.fontFamilyId) {
      return;
    }
    setState(() => _settings = next);
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final section = widget.section;
    final title = switch (section) {
      ReaderSettingsSection.font => l10n.novelFont,
      ReaderSettingsSection.appearance => l10n.novelAppearance,
      ReaderSettingsSection.all => l10n.novelReaderSettings,
    };
    return Material(
      color: _theme.background,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _theme.text.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: _theme.text,
                ),
              ),
              const SizedBox(height: 18),
              if (section != ReaderSettingsSection.appearance) ...[
                if (section == ReaderSettingsSection.all) ...[
                  _label(l10n.novelFont),
                  const SizedBox(height: 10),
                ],
                _fontChoices(l10n),
                const SizedBox(height: 20),
                _label(l10n.novelFontSize),
                const SizedBox(height: 10),
                _fontSizeRow(),
                const SizedBox(height: 20),
                _label(l10n.novelLineSpacing),
                const SizedBox(height: 10),
                _choices(
                  [
                    l10n.novelLineSpacingCompact,
                    l10n.novelLineSpacingNormal,
                    l10n.novelLineSpacingLoose,
                  ],
                  _settings.lineSpacingIndex,
                  (i) => _update(_settings.copyWith(lineSpacingIndex: i)),
                ),
                const SizedBox(height: 20),
                _label(l10n.novelFirstLineIndent),
                const SizedBox(height: 10),
                _indentChoices(l10n),
              ],
              if (section == ReaderSettingsSection.all)
                const SizedBox(height: 24),
              if (section != ReaderSettingsSection.font) ...[
                _label(l10n.novelPageTurn),
                const SizedBox(height: 10),
                _choices(
                  [
                    l10n.novelPageTurnHorizontal,
                    l10n.novelPageTurnVertical,
                    l10n.novelPageTurnSimulation,
                  ],
                  _settings.pageTurnMode,
                  (i) => _update(_settings.copyWith(pageTurnMode: i)),
                ),
                const SizedBox(height: 20),
                _label(l10n.novelTheme),
                const SizedBox(height: 12),
                _themeChoices(l10n.novelTheme),
              ],
              if (section == ReaderSettingsSection.all) ...[
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _update(const ReaderSettings()),
                    icon: Icon(Icons.restart_alt, color: _theme.text),
                    label: Text(
                      l10n.novelResetDefaults,
                      style: TextStyle(color: _theme.text),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: _theme.text.withValues(alpha: 0.3),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(String label) {
    return Text(
      label,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: _theme.text,
      ),
    );
  }

  Widget _fontChoices(AppLocalizations l10n) {
    final entries = <(String, String)>[
      (SystemFontsService.defaultFontId, l10n.novelFontDefault),
      for (final font in _fonts) (font.id, font.name),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 10.0;
        final width = (constraints.maxWidth - spacing * 2) / 3;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final (id, label) in entries)
              SizedBox(
                width: width,
                child: _fontOption(
                  id: id,
                  label: label,
                  selected: _settings.fontFamilyId == id,
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _fontOption({
    required String id,
    required String label,
    required bool selected,
  }) {
    final color = selected ? _theme.accent : _theme.text;
    final preview =
        id != SystemFontsService.defaultFontId && _previewReady.contains(id);
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        key: ValueKey('reader-font-$id'),
        onTap: () => _update(_settings.copyWith(fontFamilyId: id)),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          decoration: BoxDecoration(
            color: selected
                ? _theme.accent.withValues(alpha: 0.12)
                : _theme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? _theme.accent
                  : _theme.text.withValues(alpha: 0.14),
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontFamily: preview ? id : null,
                  fontSize: 16,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: color,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _fontSizeRow() {
    void resize(double size) => _update(_settings.copyWith(fontSize: size));

    Widget step(IconData icon, double delta) {
      return IconButton.filledTonal(
        onPressed: () => resize(_settings.fontSize + delta),
        icon: Icon(icon, size: 18),
        style: IconButton.styleFrom(
          foregroundColor: _theme.text,
          backgroundColor: _theme.surface,
        ),
      );
    }

    return Row(
      spacing: 12,
      children: [
        step(Icons.remove, -2),
        Expanded(
          child: Slider(
            value: _settings.fontSize,
            min: NovelService.minFontSize,
            max: NovelService.maxFontSize,
            divisions: (NovelService.maxFontSize - NovelService.minFontSize)
                .round(),
            onChanged: resize,
            activeColor: _theme.accent,
          ),
        ),
        step(Icons.add, 2),
      ],
    );
  }

  Widget _indentChoices(AppLocalizations l10n) {
    Widget option({
      required Key key,
      required bool indented,
      required bool selected,
      required String label,
      required VoidCallback onTap,
    }) {
      final color = selected ? _theme.accent : _theme.text;
      Widget bar(double width, {double indent = 0}) {
        return Container(
          margin: EdgeInsets.only(left: indent, bottom: 3),
          width: width,
          height: 2,
          decoration: BoxDecoration(
            color: color.withValues(alpha: selected ? 0.9 : 0.65),
            borderRadius: BorderRadius.circular(1),
          ),
        );
      }

      return Expanded(
        child: Semantics(
          selected: selected,
          button: true,
          child: InkWell(
            key: key,
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
              decoration: BoxDecoration(
                color: selected
                    ? _theme.accent.withValues(alpha: 0.12)
                    : _theme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected
                      ? _theme.accent
                      : _theme.text.withValues(alpha: 0.14),
                  width: selected ? 1.5 : 1,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 28,
                    height: 18,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        bar(indented ? 13 : 22, indent: indented ? 8 : 0),
                        bar(22),
                        bar(22),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: color,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      spacing: 10,
      children: [
        option(
          key: const ValueKey<String>('reader-indent-flush'),
          indented: false,
          selected: !_settings.firstLineIndent,
          label: l10n.novelFirstLineFlush,
          onTap: () => _update(_settings.copyWith(firstLineIndent: false)),
        ),
        option(
          key: const ValueKey<String>('reader-indent-on'),
          indented: true,
          selected: _settings.firstLineIndent,
          label: l10n.novelFirstLineIndentOn,
          onTap: () => _update(_settings.copyWith(firstLineIndent: true)),
        ),
      ],
    );
  }

  Widget _choices(List<String> labels, int current, ValueChanged<int> select) {
    return Row(
      spacing: 8,
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: Semantics(
              selected: current == i,
              button: true,
              child: InkWell(
                onTap: () => select(i),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: current == i
                        ? _theme.accent.withValues(alpha: 0.16)
                        : _theme.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: current == i ? _theme.accent : Colors.transparent,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      labels[i],
                      style: TextStyle(
                        fontSize: 12,
                        color: current == i ? _theme.accent : _theme.text,
                        fontWeight: current == i
                            ? FontWeight.w600
                            : FontWeight.normal,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _themeChoices(String label) {
    return Wrap(
      spacing: 14,
      runSpacing: 12,
      children: [
        for (var i = 0; i < readerThemes.length; i++)
          Semantics(
            label: '$label ${i + 1}',
            selected: i == _settings.themeIndex,
            button: true,
            child: GestureDetector(
              key: ValueKey('reader-theme-$i'),
              onTap: () => _update(_settings.copyWith(themeIndex: i)),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: readerThemes[i].background,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: i == _settings.themeIndex
                        ? _theme.accent
                        : _theme.text.withValues(alpha: 0.2),
                    width: i == _settings.themeIndex ? 3 : 1,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
