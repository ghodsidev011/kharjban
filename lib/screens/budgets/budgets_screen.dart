import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/jalali.dart';
import '../../core/utils/persian.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_widgets.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import 'budget_editor_screen.dart';

/// بودجهٔ ماهانهٔ دسته‌ها با نمایش مصرف، باقی‌مانده و هشدار نزدیک شدن به سقف.
class BudgetsScreen extends StatefulWidget {
  const BudgetsScreen({super.key});

  @override
  State<BudgetsScreen> createState() => _BudgetsScreenState();
}

class _BudgetsScreenState extends State<BudgetsScreen> {
  late int _jy;
  late int _jm;

  @override
  void initState() {
    super.initState();
    final now = JalaliDate.today();
    _jy = now.year;
    _jm = now.month;
  }

  void _openEditor({Budget? existing}) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => BudgetEditorScreen(existing: existing, jy: _jy, jm: _jm)),
    );
  }

  Future<void> _copyPrevious(AppState state) async {
    final prev = JalaliDate(_jy, _jm, 1).addMonths(-1);
    try {
      final count = await state.copyBudgets(prev.year, prev.month, _jy, _jm);
      if (!mounted) return;
      showAppSnack(context, count == 0 ? 'بودجه‌ای برای کپی پیدا نشد.' : '${Fa.digits(count)} بودجه از ماه قبل کپی شد.');
    } catch (e) {
      if (mounted) {
        showAppSnack(context, 'ذخیره نشد: ${e is AppException ? e.message : 'دوباره تلاش کنید.'}', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final budgets = state.budgetsForMonth(_jy, _jm)
      ..sort((a, b) => state.budgetRatio(b).compareTo(state.budgetRatio(a)));
    final prev = JalaliDate(_jy, _jm, 1).addMonths(-1);
    final prevBudgets = state.budgetsForMonth(prev.year, prev.month);

    var totalBudget = 0;
    var totalSpent = 0;
    var overCount = 0;
    var warningCount = 0;
    for (final b in budgets) {
      final spent = state.budgetSpent(b);
      totalBudget += b.amount;
      totalSpent += spent;
      final ratio = b.amount <= 0 ? 0.0 : spent / b.amount;
      if (ratio > 1) {
        overCount++;
      } else if (ratio >= 0.8) {
        warningCount++;
      }
    }
    final overall = totalBudget <= 0 ? 0.0 : totalSpent / totalBudget;

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 2),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('بودجه‌بندی', style: context.texts.titleLarge?.copyWith(fontSize: 22)),
                      const SizedBox(height: 2),
                      Text(
                        'سقف ماهانهٔ هزینه‌ها را تعیین و پیگیری کنید.',
                        style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'بودجهٔ جدید',
                  onPressed: () => _openEditor(),
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: MonthNavigator(
              jy: _jy,
              jm: _jm,
              onChanged: (jy, jm) => setState(() {
                _jy = jy;
                _jm = jm;
              }),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              children: [
                if (budgets.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
                      child: Column(
                        children: [
                          EmptyState(
                            icon: Icons.track_changes_rounded,
                            title: 'برای ${faMonthYear(_jy, _jm)} بودجه‌ای تعیین نشده',
                            message: 'برای دسته‌هایی که بیشترین هزینه را دارند سقف ماهانه بگذارید. وقتی به ۸۰٪ سقف برسید، هشدار می‌گیرید.',
                            actionLabel: 'تعیین بودجه',
                            onAction: _openEditor,
                            compact: true,
                          ),
                          if (prevBudgets.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            OutlinedButton.icon(
                              onPressed: () => _copyPrevious(state),
                              icon: const Icon(Icons.copy_all_rounded, size: 18),
                              label: Text('کپی ${Fa.digits(prevBudgets.length)} بودجه از ${faMonthYear(prev.year, prev.month)}'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
                else ...[
                  _summaryCard(context, totalBudget, totalSpent, overall, overCount, warningCount),
                  if (overCount > 0 || warningCount > 0) ...[
                    const SizedBox(height: 10),
                    _alertBanner(context, overCount, warningCount),
                  ],
                  const SectionHeader(title: 'بودجهٔ دسته‌ها', icon: Icons.category_outlined),
                  for (final budget in budgets)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _BudgetCard(budget: budget, onTap: () => _openEditor(existing: budget)),
                    ),
                  const SizedBox(height: 4),
                  if (prevBudgets.isNotEmpty)
                    Center(
                      child: TextButton.icon(
                        onPressed: () => _copyPrevious(state),
                        icon: const Icon(Icons.copy_all_rounded, size: 17),
                        label: Text('کپی بودجه‌های ${faMonthYear(prev.year, prev.month)}'),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryCard(BuildContext context, int totalBudget, int totalSpent, double ratio, int overCount, int warningCount) {
    final color = ratio > 1
        ? AppColors.danger
        : ratio >= 0.8
            ? AppColors.warning
            : context.colors.primary;
    final remaining = totalBudget - totalSpent;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.donut_large_rounded, color: color, size: 22),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('مصرف کل بودجه', style: context.texts.titleSmall?.copyWith(fontSize: 14)),
                      Text(
                        faMonthYear(_jy, _jm),
                        style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                Text(
                  Fa.percent(ratio * 100),
                  style: context.texts.titleLarge?.copyWith(color: color, fontWeight: FontWeight.w800, fontSize: 22),
                ),
              ],
            ),
            const SizedBox(height: 14),
            AnimatedProgressBar(value: ratio, color: color, height: 10),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(child: _stat(context, 'مجموع بودجه', '${Fa.number(totalBudget)} تومان', null)),
                Expanded(child: _stat(context, 'خرج‌شده', '${Fa.number(totalSpent)} تومان', null)),
                Expanded(
                  child: _stat(
                    context,
                    remaining >= 0 ? 'باقی‌مانده' : 'بیش از بودجه',
                    '${Fa.number(remaining.abs())} تومان',
                    remaining < 0 ? AppColors.danger : AppColors.income,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _stat(BuildContext context, String label, String value, Color? valueColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.texts.labelSmall?.copyWith(color: context.secondaryText, fontSize: 11)),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            value,
            style: context.texts.labelLarge?.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }

  Widget _alertBanner(BuildContext context, int overCount, int warningCount) {
    final color = overCount > 0 ? AppColors.danger : AppColors.warning;
    final parts = <String>[
      if (overCount > 0) '${Fa.digits(overCount)} دسته از سقف گذشته',
      if (warningCount > 0) '${Fa.digits(warningCount)} دسته نزدیک سقف است',
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: color, size: 20),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              parts.join(' • '),
              style: context.texts.bodySmall?.copyWith(color: color, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _BudgetCard extends StatelessWidget {
  const _BudgetCard({required this.budget, required this.onTap});

  final Budget budget;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final category = state.categoryById(budget.categoryId);
    final spent = state.budgetSpent(budget);
    final ratio = budget.amount <= 0 ? 0.0 : spent / budget.amount;
    final remaining = budget.amount - spent;
    final statusColor = ratio > 1
        ? AppColors.danger
        : ratio >= 0.8
            ? AppColors.warning
            : (category == null ? context.colors.primary : Color(category.color));

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            children: [
              Row(
                children: [
                  CategoryAvatar(
                    icon: category?.icon ?? 'other',
                    color: category?.color ?? context.colors.primary.toARGB32(),
                    size: 44,
                    iconSize: 22,
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          state.categoryPath(category),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.texts.titleSmall?.copyWith(fontSize: 14.5),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          remaining >= 0
                              ? '${Fa.number(remaining)} تومان باقی مانده'
                              : '${Fa.number(remaining.abs())} تومان بیشتر از سقف',
                          style: context.texts.bodySmall?.copyWith(
                            color: remaining < 0 ? AppColors.danger : context.secondaryText,
                            fontSize: 11.5,
                            fontWeight: remaining < 0 ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        Fa.percent(ratio * 100),
                        style: context.texts.titleMedium?.copyWith(color: statusColor, fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                      if (ratio >= 0.8)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: AppPill(
                            label: ratio > 1 ? 'از سقف گذشت' : 'نزدیک سقف',
                            color: statusColor,
                            icon: ratio > 1 ? Icons.error_outline_rounded : Icons.warning_amber_rounded,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              AnimatedProgressBar(value: ratio, color: statusColor, height: 8),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    'خرج‌شده: ${Fa.number(spent)} تومان',
                    style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                  ),
                  const Spacer(),
                  Text(
                    'سقف: ${Fa.number(budget.amount)} تومان',
                    style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
