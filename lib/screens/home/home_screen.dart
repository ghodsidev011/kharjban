import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/jalali.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/txn_tile.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../accounts/account_detail_screen.dart';
import '../accounts/account_editor_screen.dart';
import '../accounts/accounts_screen.dart';
import '../debts/debt_detail_screen.dart';
import '../debts/debts_screen.dart';
import '../recurring/recurring_screen.dart';
import '../settings/settings_screen.dart';
import '../transactions/transaction_detail_screen.dart';
import '../transactions/transaction_editor_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onSelectTab});

  final ValueChanged<int> onSelectTab;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late int _jy;
  late int _jm;
  bool _hideBalance = false;

  @override
  void initState() {
    super.initState();
    final now = JalaliDate.today();
    _jy = now.year;
    _jm = now.month;
  }

  void _openEditor({String initialType = 'expense'}) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => TransactionEditorScreen(initialType: initialType)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final now = dateOnly(DateTime.now());
    final todayJ = JalaliDate.fromDateTime(now);
    final isCurrentMonth = _jy == todayJ.year && _jm == todayJ.month;

    final accounts = state.activeAccounts;
    final totalBalance = state.totalBalance;
    final income = state.incomeInMonth(_jy, _jm);
    final expense = state.expenseInMonth(_jy, _jm);
    final budgets = state.budgetsForMonth(_jy, _jm)
      ..sort((a, b) => state.budgetRatio(b).compareTo(state.budgetRatio(a)));
    final upcoming = _upcoming(state, now);
    final recent = state.transactions.take(5).toList();

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 120),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _buildHeader(context, state, now),
                const SizedBox(height: 16),
                _buildHero(context, income, expense, totalBalance),
                const SizedBox(height: 18),
                _buildQuickActions(context),
                SectionHeader(
                  title: 'حساب‌ها',
                  icon: Icons.account_balance_wallet_outlined,
                  actionLabel: 'مدیریت',
                  onAction: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AccountsScreen()),
                  ),
                ),
                _buildAccounts(context, state, accounts, totalBalance),
                SectionHeader(
                  title: 'بودجهٔ ${faMonthYear(_jy, _jm)}',
                  icon: Icons.track_changes_rounded,
                  actionLabel: 'همه',
                  onAction: () => widget.onSelectTab(3),
                ),
                _buildBudgets(context, state, budgets, isCurrentMonth),
                if (upcoming.isNotEmpty) ...[
                  SectionHeader(
                    title: 'نزدیک سررسید',
                    icon: Icons.notifications_active_outlined,
                    actionLabel: 'همه',
                    onAction: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const DebtsScreen()),
                    ),
                  ),
                  _buildUpcoming(context, upcoming),
                ],
                SectionHeader(
                  title: 'تراکنش‌های اخیر',
                  icon: Icons.receipt_long_outlined,
                  actionLabel: 'همه',
                  onAction: () => widget.onSelectTab(1),
                ),
                if (recent.isEmpty)
                  Card(
                    child: EmptyState(
                      icon: Icons.receipt_long_rounded,
                      title: 'هنوز تراکنشی ثبت نشده است',
                      message: 'اولین درآمد یا هزینه‌ات را ثبت کن تا خلاصهٔ مالی‌ات شکل بگیرد.',
                      actionLabel: 'ثبت اولین تراکنش',
                      onAction: _openEditor,
                      compact: true,
                    ),
                  )
                else
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      child: Column(
                        children: [
                          for (var i = 0; i < recent.length; i++) ...[
                            if (i > 0) Divider(height: 1, indent: 58, color: context.softBorder.withValues(alpha: 0.5)),
                            TxnTile(
                              txn: recent[i],
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => TransactionDetailScreen(txnId: recent[i].id!)),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context, AppState state, DateTime now) {
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'صبح‌بخیر'
        : hour < 17
            ? 'وقت‌بخیر'
            : hour < 20
                ? 'عصر‌بخیر'
                : 'شب‌بخیر';
    final initial = state.userName.trim().isEmpty ? 'ح' : state.userName.trim().characters.first;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$greeting، ${state.userName}',
                style: context.texts.titleLarge?.copyWith(fontSize: 21),
              ),
              const SizedBox(height: 3),
              Text(
                faDate(now, weekday: true),
                style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 12),
              ),
            ],
          ),
        ),
        Material(
          color: context.cardColor,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
            child: Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: context.softBorder),
              ),
              child: Text(
                initial,
                style: context.texts.titleMedium?.copyWith(color: context.colors.primary, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHero(BuildContext context, int income, int expense, int totalBalance) {
    final months = <JalaliDate>[];
    for (var i = 5; i >= 0; i--) {
      months.add(JalaliDate(_jy, _jm, 1).addMonths(-i));
    }
    final state = context.read<AppState>();
    final spark = months.map((m) => state.expenseInMonth(m.year, m.month).toDouble()).toList();
    final balanceText = _hideBalance ? '••••••' : Fa.number(totalBalance);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          colors: [Color(0xFF0A5B54), Color(0xFF10877C), Color(0xFF14998B)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0A5B54).withValues(alpha: 0.28),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            left: -45,
            top: -55,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.06),
              ),
            ),
          ),
          Positioned(
            right: -30,
            bottom: -60,
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFD9A441).withValues(alpha: 0.14),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: MonthNavigator(
                        jy: _jy,
                        jm: _jm,
                        compact: true,
                        light: true,
                        onChanged: (jy, jm) => setState(() {
                          _jy = jy;
                          _jm = jm;
                        }),
                      ),
                    ),
                    IconButton(
                      tooltip: _hideBalance ? 'نمایش موجودی' : 'پنهان‌کردن موجودی',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() => _hideBalance = !_hideBalance),
                      icon: Icon(
                        _hideBalance ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                        color: Colors.white.withValues(alpha: 0.9),
                        size: 21,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'موجودی کل',
                    style: context.texts.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.78), fontSize: 12.5),
                  ),
                ),
                const SizedBox(height: 2),
                Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          balanceText,
                          style: context.texts.headlineMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 31,
                            height: 1.25,
                          ),
                        ),
                        if (!_hideBalance) ...[
                          const SizedBox(width: 7),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              'تومان',
                              style: context.texts.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.8)),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.11),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                  ),
                  child: Row(
                    children: [
                      Expanded(child: _heroStat(context, 'درآمد ماه', income, _hideBalance, Icons.south_west_rounded)),
                      Container(
                        width: 1,
                        height: 34,
                        color: Colors.white.withValues(alpha: 0.18),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: _heroStat(context, 'هزینهٔ ماه', expense, _hideBalance, Icons.north_east_rounded)),
                      const SizedBox(width: 8),
                      _MiniBars(values: spark, hidden: _hideBalance),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroStat(BuildContext context, String label, int value, bool hidden, IconData icon) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 13, color: Colors.white.withValues(alpha: 0.8)),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.texts.labelSmall?.copyWith(color: Colors.white.withValues(alpha: 0.8), fontSize: 11),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            hidden ? '••••' : Fa.compact(value),
            style: context.texts.titleSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14.5),
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActions(BuildContext context) {
    final items = [
      _QuickAction('هزینه', Icons.north_east_rounded, AppColors.expense, () => _openEditor(initialType: 'expense')),
      _QuickAction('درآمد', Icons.south_west_rounded, AppColors.income, () => _openEditor(initialType: 'income')),
      _QuickAction('انتقال', Icons.swap_horiz_rounded, context.colors.primary, () => _openEditor(initialType: 'transfer')),
      _QuickAction('گزارش‌ها', Icons.pie_chart_outline_rounded, AppColors.gold, () => widget.onSelectTab(2)),
    ];
    return Row(
      children: [
        for (final item in items)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Material(
                color: context.cardColor,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: item.onTap,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: context.softBorder.withValues(alpha: 0.7)),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: item.color.withValues(alpha: 0.13),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(item.icon, color: item.color, size: 22),
                        ),
                        const SizedBox(height: 7),
                        Text(item.label, style: context.texts.labelMedium?.copyWith(fontSize: 12)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildAccounts(BuildContext context, AppState state, List<Account> accounts, int totalBalance) {
    return SizedBox(
      height: 116,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: accounts.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          if (index == accounts.length) {
            return _AddAccountCard(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AccountEditorScreen()),
              ),
            );
          }
          final account = accounts[index];
          final balance = state.accountBalance(account.id!);
          final color = Color(account.color);
          return SizedBox(
            width: 168,
            child: Material(
              color: context.cardColor,
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => AccountDetailScreen(accountId: account.id!)),
                ),
                child: Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: color.withValues(alpha: 0.22)),
                    gradient: LinearGradient(
                      colors: [
                        color.withValues(alpha: context.isDark ? 0.20 : 0.10),
                        context.cardColor,
                      ],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CategoryAvatar(icon: account.icon, color: account.color, size: 34, iconSize: 18),
                          const Spacer(),
                          Text(
                            account.typeLabel,
                            style: context.texts.labelSmall?.copyWith(color: context.secondaryText, fontSize: 10.5),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Text(
                        account.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.texts.labelLarge?.copyWith(fontSize: 12.5),
                      ),
                      const SizedBox(height: 1),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          '${Fa.number(balance)} تومان',
                          style: context.texts.titleSmall?.copyWith(fontWeight: FontWeight.w800, fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBudgets(BuildContext context, AppState state, List<Budget> budgets, bool isCurrentMonth) {
    if (budgets.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Icon(Icons.savings_outlined, color: AppColors.gold, size: 23),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('بودجه‌ای برای این ماه ثبت نشده', style: context.texts.titleSmall?.copyWith(fontSize: 13.5)),
                    const SizedBox(height: 3),
                    Text(
                      'با تعیین سقف هزینه، جلوی ولخرجی را بگیر.',
                      style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(
                onPressed: () => widget.onSelectTab(3),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 40), padding: const EdgeInsets.symmetric(horizontal: 14)),
                child: const Text('تعیین'),
              ),
            ],
          ),
        ),
      );
    }

    final shown = budgets.take(3).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
        child: Column(
          children: [
            for (var i = 0; i < shown.length; i++) ...[
              if (i > 0) Divider(height: 18, color: context.softBorder.withValues(alpha: 0.5)),
              _budgetRow(context, state, shown[i]),
            ],
          ],
        ),
      ),
    );
  }

  Widget _budgetRow(BuildContext context, AppState state, Budget budget) {
    final category = state.categoryById(budget.categoryId);
    final spent = state.budgetSpent(budget);
    final ratio = budget.amount <= 0 ? 0.0 : spent / budget.amount;
    final color = ratio > 1.0
        ? AppColors.danger
        : ratio >= 0.8
            ? AppColors.warning
            : (category == null ? context.colors.primary : Color(category.color));
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => widget.onSelectTab(3),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            Row(
              children: [
                CategoryAvatar(
                  icon: category?.icon ?? 'other',
                  color: category?.color ?? 0xFF0E7C72,
                  size: 34,
                  iconSize: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    category?.name ?? 'بدون دسته',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.texts.titleSmall?.copyWith(fontSize: 13.5),
                  ),
                ),
                if (ratio >= 0.8)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: AppPill(
                      label: ratio > 1 ? 'از سقف گذشت' : 'نزدیک سقف',
                      color: color,
                      icon: ratio > 1 ? Icons.error_outline_rounded : Icons.warning_amber_rounded,
                    ),
                  ),
                Text(
                  Fa.percent(ratio * 100),
                  style: context.texts.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w700, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 8),
            AnimatedProgressBar(value: ratio, color: color, height: 7),
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  '${Fa.number(spent)} از ${Fa.number(budget.amount)} تومان',
                  style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<_Upcoming> _upcoming(AppState state, DateTime today) {
    final items = <_Upcoming>[];
    final recLimit = today.add(const Duration(days: 7));
    for (final r in state.activeRecurring) {
      if (!r.nextDueDate.isAfter(recLimit)) {
        items.add(_Upcoming(
          date: r.nextDueDate,
          title: r.title,
          amount: r.amount,
          isIncome: r.isIncome,
          icon: Icons.event_repeat_rounded,
          color: r.isIncome ? AppColors.income : AppColors.expense,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => RecurringScreen(highlightId: r.id)),
          ),
        ));
      }
    }
    final debtLimit = today.add(const Duration(days: 14));
    for (final d in state.debts) {
      final remaining = state.debtRemaining(d);
      if (d.archived || remaining <= 0) continue;
      if (!d.dueDate.isAfter(debtLimit)) {
        final color = d.isReceivable ? AppColors.income : AppColors.expense;
        items.add(_Upcoming(
          date: d.dueDate,
          title: '${d.isReceivable ? 'دریافت طلب' : 'پرداخت بدهی'}: ${d.title}',
          amount: remaining,
          isIncome: d.isReceivable,
          icon: Icons.handshake_outlined,
          color: color,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => DebtDetailScreen(debtId: d.id!)),
          ),
        ));
      }
    }
    items.sort((a, b) => a.date.compareTo(b.date));
    return items;
  }

  Widget _buildUpcoming(BuildContext context, List<_Upcoming> items) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Column(
          children: [
            for (var i = 0; i < items.length && i < 4; i++) ...[
              if (i > 0) Divider(height: 1, indent: 56, color: context.softBorder.withValues(alpha: 0.5)),
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: items[i].onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                  child: Row(
                    children: [
                      CategoryAvatar(
                        icon: 'other',
                        color: items[i].color.toARGB32(),
                        size: 40,
                        iconSize: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              items[i].title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.texts.titleSmall?.copyWith(fontSize: 13),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              items[i].date.isBefore(dateOnly(DateTime.now()))
                                  ? 'سررسید گذشته • ${faDate(items[i].date, year: false)}'
                                  : relativeDateLabel(items[i].date),
                              style: context.texts.bodySmall?.copyWith(
                                color: items[i].date.isBefore(dateOnly(DateTime.now()))
                                    ? AppColors.danger
                                    : context.secondaryText,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '${items[i].isIncome ? '+ ' : '− '}${Fa.number(items[i].amount)}',
                        style: context.texts.titleSmall?.copyWith(
                          color: items[i].color,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _QuickAction {
  const _QuickAction(this.label, this.icon, this.color, this.onTap);
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
}

class _Upcoming {
  const _Upcoming({
    required this.date,
    required this.title,
    required this.amount,
    required this.isIncome,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final DateTime date;
  final String title;
  final int amount;
  final bool isIncome;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
}

class _MiniBars extends StatelessWidget {
  const _MiniBars({required this.values, this.hidden = false});

  final List<double> values;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final maxValue = values.fold<double>(0, math.max);
    return SizedBox(
      width: 86,
      height: 46,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2.2),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: maxValue <= 0 || hidden ? 0.14 : 0.2 + 0.8 * (values[i] / maxValue)),
                  duration: Duration(milliseconds: 500 + i * 70),
                  curve: Curves.easeOutCubic,
                  builder: (context, factor, _) => FractionallySizedBox(
                    heightFactor: factor.clamp(0.1, 1.0),
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      decoration: BoxDecoration(
                        color: i == values.length - 1 ? Colors.white : Colors.white.withValues(alpha: 0.42),
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AddAccountCard extends StatelessWidget {
  const _AddAccountCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 112,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: context.colors.primary.withValues(alpha: 0.35)),
              color: context.colors.primary.withValues(alpha: 0.05),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_circle_outline_rounded, color: context.colors.primary, size: 28),
                const SizedBox(height: 7),
                Text(
                  'حساب جدید',
                  style: context.texts.labelMedium?.copyWith(color: context.colors.primary, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
