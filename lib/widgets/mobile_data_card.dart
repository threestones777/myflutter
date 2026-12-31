import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../pages/holiday_sheet.dart';
import '../pages/mobile_data_settings.dart';
import '../pages/mobile_data_usage.dart';
import '../services/app_theme.dart';
import '../services/holiday_calendar.dart';
import '../services/mobile_data_plan.dart';
import '../services/phone_sms_service.dart';
import 'glass.dart';

class MobileDataCard extends StatefulWidget {
  const MobileDataCard({super.key, required this.now});

  final DateTime now;

  @override
  State<MobileDataCard> createState() => _MobileDataCardState();
}

class _MobileDataCardState extends State<MobileDataCard>
    with WidgetsBindingObserver {
  MobileDataPlan? _plan;
  late final _calendarDate = ValueNotifier(widget.now);
  bool _loaded = false;
  int _request = 0;
  bool _visible = false;
  Timer? _refresh;
  double? _estimate;
  Object? _usageError;
  Future<List<MobileUsageDay>>? _usage;
  DateTime? _queriedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(MobileDataCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 个人页在午夜或恢复前台时更新日期，同步给仍在显示的弹窗。
    if (!DateUtils.isSameDay(oldWidget.now, widget.now)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _calendarDate.value = widget.now;
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible == _visible) return;
    _visible = visible;
    if (visible) {
      _load();
    } else {
      _refresh?.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refresh?.cancel();
    _calendarDate.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _refresh?.cancel();
    if (state == AppLifecycleState.resumed &&
        PhoneSmsService.isSupportedPlatform) {
      _usage = null;
      _load();
    }
  }

  Future<void> _load() async {
    if (!_visible) return;
    _refresh?.cancel();
    final request = ++_request;
    final plan = await MobileDataPlan.load();
    if (!mounted || request != _request) return;
    final previous = _plan;
    final changed =
        previous?.updatedAt != plan?.updatedAt ||
        previous?.calibratedAt != plan?.calibratedAt ||
        previous?.remainingGb != plan?.remainingGb ||
        previous?.totalGb != plan?.totalGb;
    setState(() {
      if (changed) {
        _usage = null;
        _estimate = null;
        _usageError = null;
      }
      _plan = plan;
      _loaded = true;
    });
    if (plan == null || !PhoneSmsService.isSupportedPlatform) return;
    try {
      await _readUsage();
    } on Exception {
      // 未授权时仍可使用手动余额，授权入口留在详情中。
    }
    if (!mounted ||
        !_visible ||
        request != _request ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day + 1);
    final untilTomorrow = midnight.difference(now);
    const interval = Duration(minutes: 5);
    _refresh = Timer(untilTomorrow < interval ? untilTomorrow : interval, () {
      _usage = null;
      _load();
    });
  }

  // 卡片与详情短时间内复用同一份统计，包括尚未完成的查询。
  Future<List<MobileUsageDay>> _readUsage() {
    final now = DateTime.now();
    final last = _queriedAt;
    if (_usage != null &&
        last != null &&
        DateUtils.isSameDay(now, last) &&
        now.difference(last) < const Duration(seconds: 30)) {
      return _usage!;
    }
    _queriedAt = now;
    final plan = _plan;
    final query = const PhoneSmsService().getDailyMobileUsage(
      calibratedAt: plan?.calibratedAt,
    );
    _usage = query;
    query.then(
      (days) {
        if (!mounted || _usage != query || plan == null) return;
        setState(() {
          _estimate = plan.estimateRemainingGb(days);
          _usageError = null;
        });
      },
      onError: (Object error) {
        if (!mounted || _usage != query) return;
        setState(() {
          _usage = null;
          _estimate = null;
          _usageError = error;
        });
      },
    );
    return query;
  }

  Future<void> _details() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.42),
    builder: (_) => MobileDataUsageSheet(loadUsage: _readUsage),
  );

  Future<void> _holidays() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.42),
    builder: (_) => ValueListenableBuilder(
      valueListenable: _calendarDate,
      builder: (_, date, _) => HolidaySheet(today: date),
    ),
  );

  Future<void> _edit() async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.42),
      builder: (_) => MobileDataSettings(plan: _plan, estimatedGb: _estimate),
    );
    if (changed == true && mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final l10n = AppLocalizations.of(context);
    final countdown = holidayCountdownFor(widget.now);
    final english = l10n.localeName == 'en';
    final plan = _plan;
    final remaining =
        _estimate ?? (plan?.fromMonthStart == true ? null : plan?.remainingGb);
    final denied =
        _usageError is PlatformException &&
        (_usageError as PlatformException).code == 'permission_denied';
    final label = switch (remaining) {
      final double gb => l10n.dataRemaining(MobileDataPlan.formatGb(gb)),
      null when plan == null => l10n.dataSet,
      null when denied => l10n.dataGrantBalance,
      null when _usageError != null => l10n.usageRetry,
      _ => l10n.dataCalculated,
    };

    Widget half(Widget icon, String label, {double inset = 0}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: EdgeInsets.only(left: inset),
            child: SizedBox.square(dimension: 74, child: icon),
          ),
          const SizedBox(height: 8),
          // 英文节日名称较长，两侧预留相同的两行高度，保持图标对齐。
          SizedBox(
            height: english ? 34 : null,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: english ? 150 : double.infinity,
                ),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: p.text,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    Widget action(
      String key,
      IconData icon,
      String title,
      VoidCallback? onTap,
    ) => IconButton(
      key: ValueKey(key),
      tooltip: title,
      color: p.link,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 40, height: 40),
      icon: Icon(icon, size: 20),
      onPressed: onTap,
    );

    return GlassSurface(
      borderRadius: 17,
      child: Row(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => Stack(
                children: [
                  // 窄屏上让水位图避开左侧按钮，保留原来的文字居中位置。
                  SizedBox(
                    width: double.infinity,
                    child: InkWell(
                      excludeFromSemantics: true,
                      onTap: plan != null ? _details : (_loaded ? _edit : null),
                      child: half(
                        plan == null || remaining == null
                            ? DecoratedBox(
                                decoration: BoxDecoration(
                                  color: p.tint,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.water_drop_outlined,
                                  color: p.isDark ? p.link : p.main,
                                  size: 35,
                                ),
                              )
                            : _TideGauge(fraction: remaining / plan.totalGb),
                        label,
                        inset: math.max(0.0, 154 - constraints.maxWidth),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    top: 6,
                    child: Column(
                      children: [
                        action(
                          'mobile-data-details',
                          Icons.bar_chart_rounded,
                          l10n.usageTitle,
                          _details,
                        ),
                        action(
                          'mobile-data-edit',
                          Icons.settings_outlined,
                          l10n.dataTitle,
                          _loaded ? _edit : null,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(height: 80, width: 1, color: p.hairline),
          Expanded(
            child: Semantics(
              button: true,
              hint: l10n.holidayListTitle,
              child: InkWell(
                key: const ValueKey('holiday-countdown'),
                onTap: _holidays,
                child: half(
                  _Calendar(date: countdown.date),
                  _holidayLabel(l10n, countdown),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _holidayLabel(AppLocalizations l, HolidayCountdown countdown) {
  final holiday = countdown.holidays.first;
  final name = countdown.holidays.length > 1
      ? l.holidayCombined
      : holiday.localizedName(l);
  if (countdown.days > 0) return l.holidayCountdown(countdown.days, name);
  return countdown.period.length > 1
      ? l.holidayUnderway(name)
      : l.holidayToday(name);
}

class _Calendar extends StatelessWidget {
  const _Calendar({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Container(
          width: 68,
          margin: const EdgeInsets.only(top: 7, bottom: 3),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: p.hairline),
            boxShadow: [
              BoxShadow(
                color: p.main.withValues(alpha: 0.15),
                offset: const Offset(0, 3),
                blurRadius: 7,
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Container(
                height: 25,
                color: p.main,
                alignment: Alignment.center,
                child: Text(
                  '${date.year}',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    color: p.onMain,
                    fontSize: 13,
                    letterSpacing: 1,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: Text(
                    '${date.month.toString().padLeft(2, '0')}.${date.day.toString().padLeft(2, '0')}',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      color: p.text,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        for (final x in [16.0, 52.0])
          Positioned(
            left: x,
            top: 3,
            child: Container(
              width: 6,
              height: 10,
              decoration: BoxDecoration(
                color: p.text,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: p.surface),
              ),
            ),
          ),
      ],
    );
  }
}

class _TideGauge extends StatefulWidget {
  const _TideGauge({required this.fraction});

  final double fraction;

  @override
  State<_TideGauge> createState() => _TideGaugeState();
}

class _TideGaugeState extends State<_TideGauge>
    with SingleTickerProviderStateMixin {
  // 39.6 秒内前后两层分别完成 18 和 11 个周期，循环时保持波形连续。
  late final _phase = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 39600),
  );

  void _syncMotion() {
    final animate =
        widget.fraction > 0 &&
        widget.fraction < 1 &&
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled;
    if (animate && !_phase.isAnimating) _phase.repeat();
    if (!animate && _phase.isAnimating) _phase.stop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotion();
  }

  @override
  void didUpdateWidget(_TideGauge oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncMotion();
  }

  @override
  void dispose() {
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = '${(widget.fraction * 100).round()}%';
    final color = AppPalette.of(context).main;
    final dark = Color.lerp(color, Colors.black, 0.55)!;
    final light = Color.lerp(Colors.white, color, 0.25)!;

    Widget percentage(Color ink) => Center(
      child: Text(
        label,
        textScaler: TextScaler.noScaling,
        style: TextStyle(color: ink, fontSize: 21, fontWeight: FontWeight.w700),
      ),
    );

    // 两层文字共用同一水面分界，动画只更新裁剪路径，不重复排版。
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: RepaintBoundary(
        child: ClipOval(
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: dark),
              ClipPath(
                clipper: _WaveClipper(_phase, widget.fraction, 11),
                child: ColoredBox(color: light.withValues(alpha: 0.45)),
              ),
              percentage(Colors.white),
              ClipPath(
                clipper: _WaveClipper(_phase, widget.fraction, -18),
                child: ColoredBox(color: light, child: percentage(dark)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WaveClipper extends CustomClipper<Path> {
  _WaveClipper(this.phase, this.fraction, this.cycles) : super(reclip: phase);

  final Animation<double> phase;
  final double fraction;
  final int cycles;

  @override
  Path getClip(Size size) {
    final level = size.height * (1 - fraction);
    final amplitude = math.min(
      size.height * 0.044,
      math.min(level, size.height - level),
    );
    final path = Path()..moveTo(0, size.height);
    for (var i = 0; i <= 64; i++) {
      final x = i / 64;
      final angle = 2 * math.pi * (x + phase.value * cycles);
      path.lineTo(x * size.width, level + amplitude * math.sin(angle));
    }
    return path
      ..lineTo(size.width, size.height)
      ..close();
  }

  @override
  bool shouldReclip(_WaveClipper old) =>
      old.fraction != fraction || old.cycles != cycles || old.phase != phase;
}
