import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';
import '../services/mobile_data_plan.dart';
import '../services/phone_sms_service.dart';
import '../widgets/sheet_frame.dart';

class MobileDataUsageSheet extends StatefulWidget {
  const MobileDataUsageSheet({super.key, required this.loadUsage});

  final Future<List<MobileUsageDay>> Function() loadUsage;

  @override
  State<MobileDataUsageSheet> createState() => _MobileDataUsageSheetState();
}

class _MobileDataUsageSheetState extends State<MobileDataUsageSheet>
    with WidgetsBindingObserver {
  static const _service = PhoneSmsService();
  late Future<List<MobileUsageDay>> _usage;
  bool _settingsFailed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _usage = widget.loadUsage();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _reload();
  }

  void _reload() => setState(() {
    _settingsFailed = false;
    _usage = widget.loadUsage();
  });

  Future<void> _openSettings() async {
    try {
      await _service.openUsageAccessSettings();
    } on Exception {
      if (mounted) setState(() => _settingsFailed = true);
    }
  }

  Widget _problem(Object error) {
    final l = AppLocalizations.of(context);
    final code = error is PlatformException ? error.code : null;
    final denied = code == 'permission_denied';
    final unsupported =
        code == 'unsupported' ||
        error is UnsupportedError ||
        error is MissingPluginException;
    final message = switch (code) {
      'permission_denied' =>
        _settingsFailed ? l.usageSettingsFailed : l.usageGrantInfo,
      _ when unsupported => l.usageUnavailable,
      _ => l.usageFailed,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(message, style: AppPalette.of(context).hintStyle),
        if (!unsupported) ...[
          const SizedBox(height: 16),
          FilledButton(
            key: ValueKey(denied ? 'usage-grant' : 'usage-retry'),
            onPressed: denied ? _openSettings : _reload,
            child: Text(denied ? l.usageGrant : l.usageRetry),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return SingleChildScrollView(
      child: SheetFrame(
        title: l.usageTitle,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: FutureBuilder<List<MobileUsageDay>>(
            future: _usage,
            builder: (_, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const SizedBox(
                  height: 156,
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError) return _problem(snapshot.error!);
              return _UsageChart(days: snapshot.requireData);
            },
          ),
        ),
      ),
    );
  }
}

String _formatBytes(int bytes, {int precision = 2}) {
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var amount = bytes.toDouble();
  var unit = 0;
  while (amount >= 1024 && unit < units.length - 1) {
    amount /= 1024;
    unit++;
  }
  final number = amount
      .toStringAsFixed(precision)
      .replaceFirst(RegExp(r'\.?0+$'), '');
  return '$number ${units[unit]}';
}

class _UsageChart extends StatefulWidget {
  const _UsageChart({required this.days});

  final List<MobileUsageDay> days;

  @override
  State<_UsageChart> createState() => _UsageChartState();
}

class _UsageChartState extends State<_UsageChart> {
  final _scroll = ScrollController(keepScrollOffset: false);
  late int _selected = widget.days.length - 1;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final l = AppLocalizations.of(context);
    final days = widget.days;
    final day = days[_selected];
    final peak = days.map((d) => d.totalBytes).reduce(math.max);
    final monthBytes = days.fold<int>(0, (sum, d) => sum + d.totalBytes);

    Widget transfer(IconData icon, String label, int bytes) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: p.link),
        const SizedBox(width: 3),
        Text(label, style: TextStyle(color: p.mutedText, fontSize: 12)),
        const SizedBox(width: 8),
        Text(
          _formatBytes(bytes),
          style: TextStyle(
            color: p.text,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    day.date,
                    style: TextStyle(color: p.mutedText, fontSize: 12),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _formatBytes(day.totalBytes),
                      key: const ValueKey('usage-selected-value'),
                      style: TextStyle(
                        color: p.text,
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    transfer(Icons.south_rounded, l.usageDownload, day.rxBytes),
                    const SizedBox(height: 5),
                    transfer(Icons.north_rounded, l.usageUpload, day.txBytes),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            // 一屏最多八天。窄屏减少列数，避免日期和用量互相遮挡。
            final slots = (constraints.maxWidth / 40).floor().clamp(1, 8);
            final width = math.min(
              72.0,
              constraints.maxWidth / math.min(slots, days.length),
            );
            final bars = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < days.length; i++)
                  SizedBox(
                    width: width,
                    child: _DayBar(
                      key: ValueKey('usage-day-${days[i].date}'),
                      date: days[i].date,
                      label: i == days.length - 1
                          ? l.usageToday
                          : days[i].date.substring(5),
                      amount: _formatBytes(days[i].totalBytes),
                      ratio: peak == 0 ? 0 : days[i].totalBytes / peak,
                      selected: i == _selected,
                      onSelect: () => setState(() => _selected = i),
                    ),
                  ),
              ],
            );
            if (days.length <= slots) return Center(child: bars);
            return RawScrollbar(
              controller: _scroll,
              thumbVisibility: true,
              thickness: 3,
              radius: const Radius.circular(3),
              thumbColor: p.link.withValues(alpha: 0.4),
              child: SingleChildScrollView(
                key: const ValueKey('usage-timeline'),
                controller: _scroll,
                scrollDirection: Axis.horizontal,
                // 日期按自然顺序排列，首次打开让今天停在右端。
                reverse: true,
                padding: const EdgeInsets.only(bottom: 6),
                child: bars,
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        Text(
          l.usageMonthTotal(_formatBytes(monthBytes, precision: 3)),
          key: const ValueKey('usage-month-total'),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: p.text,
          ),
        ),
        const SizedBox(height: 5),
        Text(l.usageSource, style: TextStyle(fontSize: 11, color: p.mutedText)),
      ],
    );
  }
}

class _DayBar extends StatelessWidget {
  const _DayBar({
    super.key,
    required this.date,
    required this.label,
    required this.amount,
    required this.ratio,
    required this.selected,
    required this.onSelect,
  });

  final String date;
  final String label;
  final String amount;
  final double ratio;
  final bool selected;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = TextStyle(
      color: selected ? p.link : p.textSecondary,
      fontSize: 11,
      height: 1.15,
      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
    );
    final bar = selected ? p.link : Color.lerp(p.surface, p.link, 0.42)!;
    return Semantics(
      button: true,
      selected: selected,
      label: '$date, $amount',
      onTap: onSelect,
      excludeSemantics: true,
      child: InkWell(
        onTap: onSelect,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          child: Column(
            children: [
              SizedBox(
                height: 136,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          amount.replaceFirst(' ', '\n'),
                          style: text,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: 14,
                      height: ratio == 0 ? 2 : math.max(6, 94 * ratio),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            bar,
                            bar.withValues(alpha: selected ? 0.68 : 0.4),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, style: text),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
