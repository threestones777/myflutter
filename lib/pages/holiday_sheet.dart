import 'package:intaroado/l10n/app_localizations.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../services/app_theme.dart';
import '../services/holiday_calendar.dart';
import '../widgets/sheet_frame.dart';

extension HolidayPresentation on StatutoryHoliday {
  String localizedName(AppLocalizations l) => switch (this) {
    StatutoryHoliday.newYear => l.holidayNewYear,
    StatutoryHoliday.springFestival => l.holidaySpringFestival,
    StatutoryHoliday.qingming => l.holidayQingming,
    StatutoryHoliday.labourDay => l.holidayLabourDay,
    StatutoryHoliday.dragonBoat => l.holidayDragonBoat,
    StatutoryHoliday.midAutumn => l.holidayMidAutumn,
    StatutoryHoliday.nationalDay => l.holidayNationalDay,
  };

  IconData get icon => switch (this) {
    StatutoryHoliday.newYear => Icons.celebration_outlined,
    StatutoryHoliday.springFestival => Icons.festival_outlined,
    StatutoryHoliday.qingming => Icons.eco_outlined,
    StatutoryHoliday.labourDay => Icons.handyman_outlined,
    StatutoryHoliday.dragonBoat => Icons.rowing_rounded,
    StatutoryHoliday.midAutumn => Icons.dark_mode_outlined,
    StatutoryHoliday.nationalDay => Icons.flag_outlined,
  };
}

class HolidaySheet extends StatefulWidget {
  const HolidaySheet({super.key, required this.today});

  final DateTime today;

  @override
  State<HolidaySheet> createState() => _HolidaySheetState();
}

class _HolidaySheetState extends State<HolidaySheet> {
  int get _currentYear =>
      widget.today.year.clamp(firstHolidayYear, lastHolidayYear);
  late int _year = _currentYear;
  late final _pages = PageController(initialPage: _year - firstHolidayYear);

  @override
  void didUpdateWidget(HolidaySheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_year == oldWidget.today.year && _year != _currentYear) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _goTo(_currentYear);
      });
    }
  }

  void _goTo(int year) {
    final page = year - firstHolidayYear;
    if ((_year - year).abs() > 1 || MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(page);
    } else {
      _pages.animateToPage(
        page,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    return SheetFrame(
      title: l.holidayListTitle,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_year != _currentYear)
            TextButton(
              key: const ValueKey('holiday-current'),
              onPressed: () => _goTo(_currentYear),
              style: TextButton.styleFrom(foregroundColor: p.link),
              child: Text(l.holidayCurrentYear),
            ),
          IconButton(
            tooltip: l.close,
            icon: const Icon(Icons.close_rounded, size: 20),
            color: p.mutedText,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
      child: Flexible(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  key: const ValueKey('holiday-previous'),
                  tooltip: l.holidayPreviousYear,
                  color: p.link,
                  onPressed: _year == firstHolidayYear
                      ? null
                      : () => _goTo(_year - 1),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        l.holidayYear(_year),
                        key: const ValueKey('holiday-year'),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 21,
                          color: p.text,
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('holiday-next'),
                  tooltip: l.holidayNextYear,
                  color: p.link,
                  onPressed: _year == lastHolidayYear
                      ? null
                      : () => _goTo(_year + 1),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Flexible(child: LayoutBuilder(builder: _yearPages)),
          ],
        ),
      ),
    );
  }

  Widget _yearPages(BuildContext context, BoxConstraints constraints) {
    final count = StatutoryHoliday.values.length;
    final height = (constraints.maxHeight / count).clamp(58.0, 76.0);
    final nearest = holidayCountdownFor(widget.today);
    final l = AppLocalizations.of(context);
    final dates = DateFormat.MMMd(l.localeName);
    final weekday = DateFormat.E(l.localeName);
    return SizedBox(
      height: count * height,
      child: PageView.builder(
        key: const ValueKey('holiday-years'),
        controller: _pages,
        itemCount: lastHolidayYear - firstHolidayYear + 1,
        onPageChanged: (index) =>
            setState(() => _year = firstHolidayYear + index),
        itemBuilder: (context, index) {
          final year = firstHolidayYear + index;
          final periods = holidaysForYear(year);
          final scheduled = periods.first.makeupDays != null;
          // 小屏尽量一次显示七行，横屏或使用大字体时仍可上下滚动。
          return SingleChildScrollView(
            primary: false,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              children: [
                if (!scheduled)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      l.holidayDatesOnly,
                      textAlign: TextAlign.center,
                      style: AppPalette.of(context).hintStyle,
                    ),
                  ),
                for (final period in periods)
                  _HolidayRow(
                    key: ValueKey('holiday-$year-${period.holiday.name}'),
                    period: period,
                    dates: dates,
                    weekday: weekday,
                    minHeight: scheduled ? height : height - 6,
                    days: period.daysFrom(widget.today),
                    highlighted:
                        year == nearest.period.end.year &&
                        nearest.holidays.contains(period.holiday),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _HolidayRow extends StatelessWidget {
  const _HolidayRow({
    super.key,
    required this.period,
    required this.dates,
    required this.weekday,
    required this.minHeight,
    required this.days,
    required this.highlighted,
  });

  final HolidayPeriod period;
  final DateFormat dates;
  final DateFormat weekday;
  final double minHeight;
  final int days;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final l = AppLocalizations.of(context);
    final single = period.length == 1;
    final makeupDays = period.makeupDays;
    final chinese = l.localeName == 'zh';
    late final crossYear = DateFormat.yMMMd(l.localeName);
    String format(DateTime day) =>
        (day.year == period.end.year ? dates : crossYear).format(day);
    String workday(DateTime day) => chinese
        ? '${format(day)}（${weekday.format(day)}）'
        : '${format(day)} (${weekday.format(day)})';
    final date = single
        ? format(period.start)
        : '${format(period.start)} – ${format(period.end)}';
    final status = switch (days) {
      > 0 => l.holidayDaysUntil(days),
      < 0 => l.holidayDaysPast(-days),
      _ => single ? l.holidayIsToday : l.holidayOngoing,
    };
    final name = Text(
      period.combined ? l.holidayCombined : period.holiday.localizedName(l),
      style: TextStyle(
        fontWeight: FontWeight.w600,
        fontSize: 15,
        height: 1.2,
        color: p.text,
      ),
    );
    final detailStyle = TextStyle(
      fontSize: 12,
      height: 1.2,
      color: p.textSecondary,
    );
    final range = Text(date, style: detailStyle);

    // 英文节名较长，放假天数跟在日期后面，给节名和倒计时留足空间。
    Widget withLength(Widget label) {
      if (makeupDays == null) return label;
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          label,
          const SizedBox(width: 8),
          Container(
            decoration: BoxDecoration(
              color: highlighted ? p.main : p.field,
              borderRadius: BorderRadius.circular(6),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: Text(
              l.holidayBreakLength(period.length),
              style: TextStyle(
                fontSize: 11,
                height: 1.2,
                fontWeight: FontWeight.w600,
                color: highlighted ? p.onMain : p.link,
              ),
            ),
          ),
        ],
      );
    }

    Widget fit(Widget child) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: child,
    );

    final heading = Row(
      children: [
        Expanded(child: fit(chinese ? withLength(name) : name)),
        const SizedBox(width: 6),
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * .32,
          ),
          child: fit(
            Text(
              status,
              style: TextStyle(
                fontSize: 13,
                fontWeight: highlighted ? FontWeight.bold : FontWeight.w500,
                color: days < 0 ? p.mutedText : p.link,
              ),
            ),
          ),
        ),
      ],
    );

    return MergeSemantics(
      child: Container(
        constraints: BoxConstraints(minHeight: minHeight),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: highlighted ? p.tint : null,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: highlighted ? p.main : p.field,
              foregroundColor: highlighted
                  ? p.onMain
                  : days < 0
                  ? p.mutedText
                  : p.link,
              child: Icon(period.holiday.icon, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  heading,
                  fit(chinese ? range : withLength(range)),
                  if (makeupDays != null)
                    fit(
                      Text(
                        makeupDays.isEmpty
                            ? l.holidayNoMakeup
                            : l.holidayMakeup(
                                makeupDays
                                    .map(workday)
                                    .join(chinese ? '、' : ', '),
                              ),
                        style: detailStyle.copyWith(
                          color: makeupDays.isEmpty ? p.mutedText : p.warning,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
