import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/jalali.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/app_widgets.dart';
import '../../state/app_state.dart';

/// گزارش‌ها: ترکیب هزینه‌ها، روند شش‌ماهه، مقایسه با ماه قبل و ترازنامه.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  late int _jy;
  late int _jm;

  @override
  void initState() {
    super.initState();
    final now = JalaliDate.today();
    _jy = now.year;
    _jm = now.month;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final income = state.incomeInMonth(_jy, _jm);
    final expense = state.expenseInMonth(_jy, _jm);
    final net = income - expense;
    final prev = JalaliDate(_jy, _jm, 1).addMonths(-1);
    final prevIncome = state.incomeInMonth(prev.year, prev.month);
    final prevExpense = state.expenseInMonth(prev.year, prev.month);

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        children: [
          Text('گزارش‌ها', style: context.texts.titleLarge?.copyWith(fontSize: 22)),
          const SizedBox(height: 2),
          Text(
            'تصویر روشنی از پول‌های این ماه‌ات ببین.',
            style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 12),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: context.cardColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.softBorder.withValues(alpha: 0.7)),
            ),
            child: MonthNavigator(
              jy: _jy,
              jm: _jm,
              onChanged: (jy, jm) => setState(() {
                _jy = jy;
                _jm = jm;
              }),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _TotalTile(
                  label: 'درآمد ماه',
                  amount: income,
                  icon: Icons.south_west_rounded,
                  color: AppColors.income,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _TotalTile(
                  label: 'هزینهٔ ماه',
                  amount: expense,
                  icon: Icons.north_east_rounded,
                  color: AppColors.expense,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: (net >= 0 ? AppColors.income : AppColors.danger).withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      net >= 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                      color: net >= 0 ? AppColors.income : AppColors.danger,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('تراز ${faMonthYear(_jy, _jm)}', style: context.texts.titleSmall?.copyWith(fontSize: 13.5)),
                        const SizedBox(height: 2),
                        Text(
                          net >= 0 ? 'درآمد بیشتر از هزینه بوده است.' : 'هزینه بیشتر از درآمد بوده است.',
                          style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${net >= 0 ? '+' : '−'} ${Fa.number(net.abs())} تومان',
                      style: context.texts.titleSmall?.copyWith(
                        color: net >= 0 ? AppColors.income : AppColors.danger,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SectionHeader(title: 'ترکیب هزینه‌ها', icon: Icons.donut_large_rounded),
          _expenseBreakdown(context, state, expense),
          const SectionHeader(title: 'روند شش‌ماهه', icon: Icons.bar_chart_rounded),
          _trendSection(context, state),
          const SectionHeader(title: 'مقایسه با ماه قبل', icon: Icons.compare_arrows_rounded),
          _comparisonCard(context, income, prevIncome, expense, prevExpense, prev),
          const SectionHeader(title: 'ترازنامه', icon: Icons.account_balance_rounded),
          _balanceSheet(context, state),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // ترکیب هزینه‌ها
  // -------------------------------------------------------------------------

  List<_Slice> _slices(AppState state) {
    final totals = <int?, int>{};
    for (final t in state.transactions) {
      if (!t.isExpense) continue;
      final j = JalaliDate.fromDateTime(t.date);
      if (j.year != _jy || j.month != _jm) continue;
      final cat = state.categoryById(t.categoryId);
      final root = cat == null ? null : (cat.parentId == null ? cat : (state.categoryById(cat.parentId) ?? cat));
      final key = root?.id;
      totals[key] = (totals[key] ?? 0) + t.amount;
    }
    final list = totals.entries.map((e) {
      final cat = state.categoryById(e.key);
      return _Slice(
        label: cat?.name ?? 'بدون دسته',
        value: e.value,
        color: cat == null ? const Color(0xFF90A4AE) : Color(cat.color),
      );
    }).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (list.length > 7) {
      final rest = list.sublist(6).fold<int>(0, (sum, s) => sum + s.value);
      final top = list.sublist(0, 6);
      top.add(_Slice(label: 'سایر', value: rest, color: const Color(0xFF90A4AE)));
      return top;
    }
    return list;
  }

  Widget _expenseBreakdown(BuildContext context, AppState state, int totalExpense) {
    final slices = _slices(state);
    if (slices.isEmpty) {
      return Card(
        child: EmptyState(
          icon: Icons.pie_chart_outline_rounded,
          title: 'هزینه‌ای در ${faMonthYear(_jy, _jm)} ثبت نشده',
          message: 'وقتی هزینه‌ای ثبت کنید، سهم هر دسته از کل هزینه‌ها اینجا به شکل نمودار دیده می‌شود.',
          compact: true,
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
        child: Column(
          children: [
            SizedBox(
              height: 196,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  PieChart(
                    PieChartData(
                      sectionsSpace: 3,
                      centerSpaceRadius: 58,
                      startDegreeOffset: -90,
                      sections: [
                        for (final s in slices)
                          PieChartSectionData(
                            value: s.value.toDouble(),
                            color: s.color,
                            radius: 34,
                            showTitle: false,
                            cornerRadius: 4,
                          ),
                      ],
                    ),
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.easeOutCubic,
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('مجموع هزینه', style: context.texts.labelSmall?.copyWith(color: context.secondaryText, fontSize: 11)),
                      const SizedBox(height: 3),
                      Text(
                        '${Fa.compact(totalExpense)} تومان',
                        style: context.texts.titleSmall?.copyWith(fontWeight: FontWeight.w800, fontSize: 14),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < slices.length; i++) ...[
              if (i > 0) Divider(height: 14, color: context.softBorder.withValues(alpha: 0.4)),
              Row(
                children: [
                  Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(color: slices[i].color, borderRadius: BorderRadius.circular(4)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      slices[i].label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.texts.bodyMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                  ),
                  Text(
                    Fa.percent(totalExpense == 0 ? 0 : slices[i].value * 100 / totalExpense),
                    style: context.texts.labelMedium?.copyWith(color: slices[i].color, fontWeight: FontWeight.w800, fontSize: 12),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 92,
                    child: Text(
                      '${Fa.compact(slices[i].value)} تومان',
                      textAlign: TextAlign.left,
                      style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // روند شش‌ماهه
  // -------------------------------------------------------------------------

  Widget _trendSection(BuildContext context, AppState state) {
    final months = <JalaliDate>[];
    for (var i = 5; i >= 0; i--) {
      months.add(JalaliDate(_jy, _jm, 1).addMonths(-i));
    }
    final incomes = months.map((m) => state.incomeInMonth(m.year, m.month).toDouble()).toList();
    final expenses = months.map((m) => state.expenseInMonth(m.year, m.month).toDouble()).toList();
    final maxValue = [...incomes, ...expenses].fold<double>(0, math.max);
    if (maxValue <= 0) {
      return Card(
        child: EmptyState(
          icon: Icons.bar_chart_rounded,
          title: 'داده‌ای برای نمودار روند نیست',
          message: 'با ثبت درآمد و هزینه در ماه‌های مختلف، روند مالی خود را اینجا مقایسه کنید.',
          compact: true,
        ),
      );
    }
    final maxY = _niceCeil(maxValue * 1.18);
    final interval = _niceInterval(maxY / 4);
    final gridColor = context.softBorder.withValues(alpha: 0.55);
    final labelStyle = context.texts.labelSmall?.copyWith(color: context.secondaryText, fontSize: 10.5);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 18, 14, 12),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _legendDot(context, 'درآمد', AppColors.income),
                const SizedBox(width: 18),
                _legendDot(context, 'هزینه', AppColors.expense),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 210,
              child: BarChart(
                BarChartData(
                  maxY: maxY,
                  minY: 0,
                  alignment: BarChartAlignment.spaceAround,
                  barTouchData: BarTouchData(enabled: false),
                  borderData: FlBorderData(show: false),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: interval,
                    getDrawingHorizontalLine: (value) => FlLine(color: gridColor, strokeWidth: 1),
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 64,
                        interval: interval,
                        getTitlesWidget: (value, meta) {
                          if (value == 0) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: Text(
                              Fa.compact(value),
                              textAlign: TextAlign.left,
                              style: labelStyle,
                            ),
                          );
                        },
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (value, meta) {
                          final i = value.toInt();
                          if (i < 0 || i >= months.length) return const SizedBox.shrink();
                          final isSelected = i == months.length - 1;
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              months[i].monthShortName,
                              style: labelStyle?.copyWith(
                                color: isSelected ? context.colors.primary : context.secondaryText,
                                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < months.length; i++)
                      BarChartGroupData(
                        x: i,
                        barsSpace: 5,
                        barRods: [
                          BarChartRodData(
                            toY: incomes[i],
                            width: 10,
                            color: AppColors.income,
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                          ),
                          BarChartRodData(
                            toY: expenses[i],
                            width: 10,
                            color: AppColors.expense,
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                          ),
                        ],
                      ),
                  ],
                ),
                duration: const Duration(milliseconds: 550),
                curve: Curves.easeOutCubic,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _legendDot(BuildContext context, String label, Color color) {
    return Row(
      children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        Text(label, style: context.texts.labelMedium?.copyWith(fontSize: 12)),
      ],
    );
  }

  static double _niceCeil(double value) {
    if (value <= 0) return 1;
    final magnitude = math.pow(10, (math.log(value) / math.ln10).floor()).toDouble();
    final normalized = value / magnitude;
    double nice;
    if (normalized <= 1) {
      nice = 1;
    } else if (normalized <= 2) {
      nice = 2;
    } else if (normalized <= 2.5) {
      nice = 2.5;
    } else if (normalized <= 5) {
      nice = 5;
    } else {
      nice = 10;
    }
    return nice * magnitude;
  }

  static double _niceInterval(double raw) {
    if (raw <= 0) return 1;
    final magnitude = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    final normalized = raw / magnitude;
    double nice;
    if (normalized <= 1) {
      nice = 1;
    } else if (normalized <= 2) {
      nice = 2;
    } else if (normalized <= 5) {
      nice = 5;
    } else {
      nice = 10;
    }
    return nice * magnitude;
  }

  // -------------------------------------------------------------------------
  // مقایسه با ماه قبل
  // -------------------------------------------------------------------------

  Widget _comparisonCard(BuildContext context, int income, int prevIncome, int expense, int prevExpense, JalaliDate prev) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          children: [
            _compareRow(
              context,
              label: 'درآمد',
              current: income,
              previous: prevIncome,
              color: AppColors.income,
              increaseIsGood: true,
            ),
            Divider(height: 22, color: context.softBorder.withValues(alpha: 0.5)),
            _compareRow(
              context,
              label: 'هزینه',
              current: expense,
              previous: prevExpense,
              color: AppColors.expense,
              increaseIsGood: false,
            ),
            const SizedBox(height: 8),
            Text(
              'مقایسه با ${faMonthYear(prev.year, prev.month)}',
              style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  Widget _compareRow(
    BuildContext context, {
    required String label,
    required int current,
    required int previous,
    required Color color,
    required bool increaseIsGood,
  }) {
    final double? change = previous == 0 ? null : (current - previous) * 100 / previous;
    final up = current >= previous;
    final bool? good = change == null ? null : (up ? increaseIsGood : !increaseIsGood);
    final pillColor = good == null ? context.colors.primary : (good ? AppColors.income : AppColors.danger);
    final String pillText;
    if (previous == 0 && current == 0) {
      pillText = 'بدون تغییر';
    } else if (change == null) {
      pillText = 'ماه اول';
    } else {
      pillText = '${Fa.percent(change.abs())} ${up ? 'بیشتر' : 'کمتر'}';
    }

    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(13)),
          child: Icon(
            label == 'درآمد' ? Icons.south_west_rounded : Icons.north_east_rounded,
            color: color,
            size: 20,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: context.texts.titleSmall?.copyWith(fontSize: 13.5)),
              const SizedBox(height: 2),
              Text(
                'ماه قبل: ${Fa.toman(previous)}',
                style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${Fa.number(current)} تومان',
              style: context.texts.titleSmall?.copyWith(fontWeight: FontWeight.w800, fontSize: 13),
            ),
            const SizedBox(height: 4),
            AppPill(
              label: pillText,
              color: pillColor,
              icon: change == null
                  ? Icons.fiber_new_rounded
                  : (up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded),
            ),
          ],
        ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // ترازنامه
  // -------------------------------------------------------------------------

  Widget _balanceSheet(BuildContext context, AppState state) {
    final accounts = state.totalBalance;
    final receivable = state.totalReceivableOutstanding;
    final payable = state.totalPayableOutstanding;
    final assets = accounts + receivable;
    final net = state.netWorth;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: (net >= 0 ? context.colors.primary : AppColors.danger).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  Icon(Icons.account_balance_rounded, color: net >= 0 ? context.colors.primary : AppColors.danger, size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('خالص دارایی شما', style: context.texts.titleSmall?.copyWith(fontSize: 13.5)),
                        const SizedBox(height: 2),
                        Text(
                          'دارایی‌ها منهای بدهی‌ها',
                          style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${Fa.number(net)} تومان',
                      style: context.texts.titleMedium?.copyWith(
                        color: net >= 0 ? context.colors.primary : AppColors.danger,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _sheetRow(context, 'موجودی حساب‌ها', accounts, Icons.account_balance_wallet_outlined, null),
            _sheetRow(context, 'طلب‌های وصول‌نشده', receivable, Icons.south_west_rounded, AppColors.income),
            Divider(height: 14, color: context.softBorder.withValues(alpha: 0.6)),
            _sheetRow(context, 'جمع دارایی‌ها', assets, Icons.add_chart_rounded, AppColors.income, bold: true),
            _sheetRow(context, 'بدهی‌های پرداخت‌نشده', payable, Icons.north_east_rounded, AppColors.expense),
            Divider(height: 14, color: context.softBorder.withValues(alpha: 0.6)),
            _sheetRow(context, 'خالص دارایی', net, Icons.verified_outlined, net >= 0 ? context.colors.primary : AppColors.danger, bold: true),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }

  Widget _sheetRow(BuildContext context, String label, int amount, IconData icon, Color? color, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color ?? context.secondaryText),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              label,
              style: context.texts.bodyMedium?.copyWith(
                fontSize: 13,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                color: bold ? context.colors.onSurface : context.secondaryText,
              ),
            ),
          ),
          Text(
            '${Fa.number(amount)} تومان',
            style: context.texts.bodyMedium?.copyWith(
              fontSize: 13,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: color ?? context.colors.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _TotalTile extends StatelessWidget {
  const _TotalTile({required this.label, required this.amount, required this.icon, required this.color});

  final String label;
  final int amount;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: context.isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(11)),
                child: Icon(icon, color: color, size: 19),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(label, style: context.texts.labelLarge?.copyWith(fontSize: 12.5)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              '${Fa.number(amount)} تومان',
              style: context.texts.titleSmall?.copyWith(color: color, fontWeight: FontWeight.w800, fontSize: 15),
            ),
          ),
        ],
      ),
    );
  }
}

class _Slice {
  const _Slice({required this.label, required this.value, required this.color});

  final String label;
  final int value;
  final Color color;
}
