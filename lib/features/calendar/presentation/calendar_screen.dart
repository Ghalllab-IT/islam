import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/services/remote_config_service.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/calendar/data/calendar_service.dart';
import 'package:islam/features/calendar/presentation/calendar_provider.dart';
import 'package:islam/features/prayer_times/data/hijri_date_service.dart';
import 'package:islam/features/prayer_times/presentation/prayer_times_provider.dart';
import 'package:islam/l10n/app_localizations.dart';

/// شاشة التقويم الهجري والميلادي والمناسبات ومحوّل التاريخ 100% بدون إنترنت
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late int _viewHijriYear;
  late int _viewHijriMonth;
  late DateTime _selectedGregorian;

  // حالة محوّل التاريخ
  bool _hijriToGregMode = true;
  late int _convHijriYear;
  late int _convHijriMonth;
  late int _convHijriDay;
  late DateTime _convGregDate;

  int _effectiveHijriOffset() {
    final settings = ref.read(settingsProvider);
    final remote = ref.read(remoteConfigProvider).config;
    return remote.effectiveHijriOffset(
      userManualOffset: settings.hijriOffset,
      countryCode: settings.location.countryCode,
    );
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    final now = DateTime.now();
    _selectedGregorian = DateTime(now.year, now.month, now.day);
    _convGregDate = _selectedGregorian;
    final offset = _effectiveHijriOffset();
    final todayH = ref
        .read(calendarServiceProvider)
        .gregorianToHijri(_selectedGregorian, hijriOffsetDays: offset);
    _viewHijriYear = todayH.year;
    _viewHijriMonth = todayH.month;
    _convHijriYear = todayH.year;
    _convHijriMonth = todayH.month;
    _convHijriDay = todayH.day;
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _shiftMonth(int delta) {
    setState(() {
      var m = _viewHijriMonth + delta;
      var y = _viewHijriYear;
      if (m > 12) {
        m = 1;
        y += 1;
      } else if (m < 1) {
        m = 12;
        y -= 1;
      }
      _viewHijriYear = y.clamp(1356, 1500);
      _viewHijriMonth = m;
    });
  }

  void _jumpToToday() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final offset = _effectiveHijriOffset();
    final h = ref
        .read(calendarServiceProvider)
        .gregorianToHijri(today, hijriOffsetDays: offset);
    setState(() {
      _viewHijriYear = h.year;
      _viewHijriMonth = h.month;
      _selectedGregorian = today;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final remoteConfig = ref.watch(remoteConfigProvider).config;
    final effectiveHijriOffset = remoteConfig.effectiveHijriOffset(
      userManualOffset: settings.hijriOffset,
      countryCode: settings.location.countryCode,
    );
    final calService = ref.watch(calendarServiceProvider);
    final calculator = ref.watch(prayerCalculatorProvider);
    final enabledOccasions = ref.watch(occasionRemindersProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final secondaryText = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final now = DateTime.now();
    final todayBase = DateTime(now.year, now.month, now.day);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.calendarTitle),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: l10n.calendarTabMonthly),
            Tab(text: l10n.calendarTabOccasions),
            Tab(text: l10n.calendarTabConverter),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // 1. التقويم الهجري الشهري مع مواقيت أي يوم مختار
          _buildMonthlyTab(
            calService: calService,
            calculator: calculator,
            todayBase: todayBase,
            isDark: isDark,
            primary: primary,
            secondaryText: secondaryText,
            useArabicDigits: settings.useArabicDigits,
            use24Hour: settings.use24Hour,
            hijriOffset: effectiveHijriOffset,
          ),

          // 2. جدول المناسبات الإسلامية والأيام البيض + تذكيرات اختيارية
          _buildOccasionsTab(
            calService: calService,
            todayBase: todayBase,
            enabledOccasions: enabledOccasions,
            isDark: isDark,
            primary: primary,
            secondaryText: secondaryText,
            useArabicDigits: settings.useArabicDigits,
            hijriOffset: effectiveHijriOffset,
          ),

          // 3. محوّل التاريخ (هجري ⇄ ميلادي)
          _buildConverterTab(
            calService: calService,
            calculator: calculator,
            isDark: isDark,
            primary: primary,
            secondaryText: secondaryText,
            useArabicDigits: settings.useArabicDigits,
            use24Hour: settings.use24Hour,
            hijriOffset: effectiveHijriOffset,
          ),
        ],
      ),
    );
  }

  Widget _buildMonthlyTab({
    required CalendarService calService,
    required dynamic calculator,
    required DateTime todayBase,
    required bool isDark,
    required Color primary,
    required Color secondaryText,
    required bool useArabicDigits,
    required bool use24Hour,
    required int hijriOffset,
  }) {
    final settings = ref.watch(settingsProvider);
    final remoteConfig = ref.watch(remoteConfigProvider).config;
    final cells = calService.buildHijriMonthCells(
      hijriYear: _viewHijriYear,
      hijriMonth: _viewHijriMonth,
      today: todayBase,
      hijriOffsetDays: hijriOffset,
    );

    final leadingEmpty = cells.isEmpty
        ? 0
        : CalendarService.saturdayFirstColumnIndex(cells.first.gregorian);
    final totalSlots = leadingEmpty + cells.length;

    final monthNameAr =
        HijriDateService.hijriMonthsAr[(_viewHijriMonth - 1).clamp(0, 11)];
    final yearStr = ArabicFormatters.formatInt(
      _viewHijriYear,
      useArabicDigits: useArabicDigits,
    );

    final firstGreg = cells.first.gregorian;
    final lastGreg = cells.last.gregorian;
    final firstMonthAr = ArabicFormatters.gregorianMonthsAr[firstGreg.month - 1];
    final lastMonthAr = ArabicFormatters.gregorianMonthsAr[lastGreg.month - 1];
    final gregSpan = firstGreg.month == lastGreg.month
        ? '$firstMonthAr ${ArabicFormatters.formatInt(firstGreg.year, useArabicDigits: useArabicDigits)}'
        : '$firstMonthAr — $lastMonthAr ${ArabicFormatters.formatInt(lastGreg.year, useArabicDigits: useArabicDigits)}';

    final selectedHijri = calService.gregorianToHijri(
      _selectedGregorian,
      hijriOffsetDays: hijriOffset,
    );
    final selectedOccasion = calService.occasionTitleFor(
      selectedHijri.month,
      selectedHijri.day,
    );
    final selectedSchedule = ref.watch(prayerCalculatorProvider).calculate(
          date: _selectedGregorian,
          location: settings.location,
          method: settings.calculationMethod,
          madhab: settings.madhab,
          minuteAdjustments: settings.minuteAdjustments,
          remoteOverride: remoteConfig.resolvePrayerRule(
            method: settings.calculationMethod,
            location: settings.location,
          ),
        );

    const weekdaysShort = ['س', 'ح', 'ن', 'ث', 'ر', 'خ', 'ج'];

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
      children: [
        // شريط الشهر الهجري والتنقل
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'الشهر السابق',
                      onPressed: () => _shiftMonth(-1),
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            '$monthNameAr $yearStr هـ',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: primary,
                            ),
                          ),
                          Text(
                            gregSpan,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: secondaryText),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'الشهر التالي',
                      onPressed: () => _shiftMonth(1),
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                // صف أسماء الأيام (السبت ← الجمعة)
                Row(
                  children: [
                    for (final w in weekdaysShort)
                      Expanded(
                        child: Center(
                          child: Text(
                            w,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: w == 'ج' ? AppColors.gold : secondaryText,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),

                // شبكة أيام الشهر الهجري
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: totalSlots,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 4,
                    childAspectRatio: 0.92,
                  ),
                  itemBuilder: (context, index) {
                    if (index < leadingEmpty) {
                      return const SizedBox.shrink();
                    }
                    final cell = cells[index - leadingEmpty];
                    final isSelected =
                        cell.gregorian.year == _selectedGregorian.year &&
                            cell.gregorian.month == _selectedGregorian.month &&
                            cell.gregorian.day == _selectedGregorian.day;
                    final hDayStr = ArabicFormatters.formatInt(
                      cell.hijri.day,
                      useArabicDigits: useArabicDigits,
                    );
                    final gDayStr = ArabicFormatters.formatInt(
                      cell.gregorian.day,
                      useArabicDigits: useArabicDigits,
                    );

                    return InkWell(
                      onTap: () =>
                          setState(() => _selectedGregorian = cell.gregorian),
                      borderRadius: BorderRadius.circular(12),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? primary
                              : (cell.isToday
                                  ? AppColors.gold.withValues(alpha: 0.16)
                                  : (cell.isWhiteDay
                                      ? primary.withValues(
                                          alpha: isDark ? 0.14 : 0.07,
                                        )
                                      : null)),
                          borderRadius: BorderRadius.circular(12),
                          border: cell.isToday && !isSelected
                              ? Border.all(color: AppColors.gold, width: 1.4)
                              : null,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              hDayStr,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: isSelected
                                    ? (isDark
                                        ? AppColors.navyDeep
                                        : Colors.white)
                                    : null,
                              ),
                            ),
                            Text(
                              gDayStr,
                              style: TextStyle(
                                fontSize: 9.5,
                                color: isSelected
                                    ? (isDark
                                            ? AppColors.navyDeep
                                            : Colors.white)
                                        .withValues(alpha: 0.8)
                                    : secondaryText,
                              ),
                            ),
                            if (cell.hasOccasion || cell.isWhiteDay)
                              Container(
                                margin: const EdgeInsets.only(top: 1),
                                width: 5,
                                height: 5,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: cell.hasOccasion
                                      ? AppColors.gold
                                      : (isSelected
                                          ? Colors.white
                                          : primary),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 10),

                // مفتاح الألوان + زر العودة لليوم
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const _LegendDot(color: AppColors.gold, label: 'مناسبة'),
                          _LegendDot(color: primary, label: 'الأيام البيض'),
                        ],
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _jumpToToday,
                      icon: const Icon(Icons.today_rounded, size: 16),
                      label: const Text('اليوم'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // بطاقة تفاصيل اليوم المختار + مواقيت الصلاة الستة لذلك اليوم
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.event_note_rounded, color: primary, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            selectedHijri.formatAr(
                              useArabicDigits: useArabicDigits,
                            ),
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            ArabicFormatters.formatGregorianDate(
                              _selectedGregorian,
                              useArabicDigits: useArabicDigits,
                            ),
                            style: TextStyle(fontSize: 12, color: secondaryText),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (selectedOccasion != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.gold.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          color: AppColors.gold,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            selectedOccasion,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  'مواقيت الصلاة لهذا اليوم (${settings.location.nameAr})',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: primary,
                  ),
                ),
                const SizedBox(height: 8),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: selectedSchedule.entries.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 2.05,
                  ),
                  itemBuilder: (context, idx) {
                    final entry = selectedSchedule.entries[idx];
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.navySurfaceElevated
                            : AppColors.lightBackground,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            entry.prayer.arabicName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: secondaryText,
                            ),
                          ),
                          Text(
                            ArabicFormatters.formatTime(
                              entry.time,
                              use24Hour: use24Hour,
                              useArabicDigits: useArabicDigits,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: primary,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOccasionsTab({
    required CalendarService calService,
    required DateTime todayBase,
    required Set<String> enabledOccasions,
    required bool isDark,
    required Color primary,
    required Color secondaryText,
    required bool useArabicDigits,
    required int hijriOffset,
  }) {
    final occasions = calService.upcomingOccasions(
      todayBase,
      hijriOffsetDays: hijriOffset,
    );

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      itemCount: occasions.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final occ = occasions[index];
        final isEnabled = enabledOccasions.contains(occ.id);
        final monthAr =
            HijriDateService.hijriMonthsAr[(occ.hijriMonth - 1).clamp(0, 11)];
        final remStr = ArabicFormatters.formatInt(
          occ.daysRemaining,
          useArabicDigits: useArabicDigits,
        );
        final hDateLabel = ArabicFormatters.formatDigits(
          '${occ.hijriDay} $monthAr ${occ.hijriYear} هـ',
          useArabicDigits: useArabicDigits,
        );
        final gDateLabel = ArabicFormatters.formatGregorianDate(
          occ.gregorianDate,
          useArabicDigits: useArabicDigits,
        );

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: (occ.isWhiteDay ? primary : AppColors.gold)
                            .withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(
                        occ.isWhiteDay
                            ? Icons.brightness_3_rounded
                            : Icons.auto_awesome_rounded,
                        color: occ.isWhiteDay ? primary : AppColors.gold,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            occ.title,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '$hDateLabel • $gDateLabel',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: secondaryText),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        occ.daysRemaining == 0 ? 'اليوم' : 'بعد $remStr يوم',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  occ.description,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.5,
                    color: secondaryText,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      isEnabled
                          ? Icons.notifications_active_rounded
                          : Icons.notifications_none_rounded,
                      size: 18,
                      color: isEnabled ? primary : secondaryText,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'تذكير قبل المناسبة',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: isEnabled ? primary : secondaryText,
                        ),
                      ),
                    ),
                    Switch(
                      value: isEnabled,
                      onChanged: (_) => ref
                          .read(occasionRemindersProvider.notifier)
                          .toggleOccasion(occ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildConverterTab({
    required CalendarService calService,
    required dynamic calculator,
    required bool isDark,
    required Color primary,
    required Color secondaryText,
    required bool useArabicDigits,
    required bool use24Hour,
    required int hijriOffset,
  }) {
    final maxHDay =
        calService.getDaysInHijriMonth(_convHijriYear, _convHijriMonth);
    final safeHDay = _convHijriDay.clamp(1, maxHDay);

    final convertedGreg = calService.hijriToGregorian(
      _convHijriYear,
      _convHijriMonth,
      safeHDay,
      hijriOffsetDays: hijriOffset,
    );
    final convertedHijri = calService.gregorianToHijri(
      _convGregDate,
      hijriOffsetDays: hijriOffset,
    );

    final resultDate = _hijriToGregMode ? convertedGreg : _convGregDate;
    final resultHeadline = _hijriToGregMode
        ? '${ArabicFormatters.weekdayAr(convertedGreg)} — ${ArabicFormatters.formatGregorianDate(convertedGreg, useArabicDigits: useArabicDigits)}'
        : convertedHijri.formatAr(useArabicDigits: useArabicDigits);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('هجري ← ميلادي')),
              ButtonSegment(value: false, label: Text('ميلادي ← هجري')),
            ],
            selected: {_hijriToGregMode},
            onSelectionChanged: (v) =>
                setState(() => _hijriToGregMode = v.first),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: _hijriToGregMode
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'اختر التاريخ الهجري',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<int>(
                              isExpanded: true,
                              initialValue: safeHDay,
                              decoration: const InputDecoration(
                                labelText: 'اليوم',
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 10,
                                ),
                                border: OutlineInputBorder(),
                              ),
                              items: [
                                for (int d = 1; d <= maxHDay; d++)
                                  DropdownMenuItem(value: d, child: Text('$d')),
                              ],
                              onChanged: (v) {
                                if (v != null) setState(() => _convHijriDay = v);
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: DropdownButtonFormField<int>(
                              isExpanded: true,
                              initialValue: _convHijriMonth,
                              decoration: const InputDecoration(
                                labelText: 'الشهر',
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 10,
                                ),
                                border: OutlineInputBorder(),
                              ),
                              items: [
                                for (int m = 1; m <= 12; m++)
                                  DropdownMenuItem(
                                    value: m,
                                    child: Text(
                                      HijriDateService.hijriMonthsAr[m - 1],
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() => _convHijriMonth = v);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<int>(
                              isExpanded: true,
                              initialValue: _convHijriYear.clamp(1380, 1480),
                              decoration: const InputDecoration(
                                labelText: 'السنة',
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 10,
                                ),
                                border: OutlineInputBorder(),
                              ),
                              items: [
                                for (int y = 1380; y <= 1480; y++)
                                  DropdownMenuItem(value: y, child: Text('$y')),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() => _convHijriYear = v);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'اختر التاريخ الميلادي',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _convGregDate,
                            firstDate: DateTime(1940, 1, 1),
                            lastDate: DateTime(2075, 12, 31),
                          );
                          if (picked != null && mounted) {
                            setState(() => _convGregDate = picked);
                          }
                        },
                        icon: const Icon(Icons.calendar_month_rounded),
                        label: Text(
                          ArabicFormatters.formatGregorianDate(
                            _convGregDate,
                            useArabicDigits: useArabicDigits,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 14),

        // بطاقة نتيجة التحويل
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [Color(0xFF0A4D40), Color(0xFF0D6E5B), Color(0xFF13314A)],
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              Text(
                _hijriToGregMode ? 'التاريخ الميلادي المقابل' : 'التاريخ الهجري المقابل',
                style: const TextStyle(
                  color: AppColors.goldDark,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                resultHeadline,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: () {
                  setState(() {
                    _selectedGregorian = resultDate;
                    final targetH = calService.gregorianToHijri(
                      resultDate,
                      hijriOffsetDays: hijriOffset,
                    );
                    _viewHijriYear = targetH.year;
                    _viewHijriMonth = targetH.month;
                  });
                  _tabController.animateTo(0);
                },
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.goldDark,
                  backgroundColor: Colors.white.withValues(alpha: 0.12),
                ),
                icon: const Icon(Icons.open_in_new_rounded, size: 17),
                label: const Text('عرضه في التقويم مع مواقيت الصلاة'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(fontSize: 11.5)),
      ],
    );
  }
}
