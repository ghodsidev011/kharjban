import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/jalali.dart';
import '../../core/utils/category_icons.dart';
import '../../core/utils/persian.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/pickers.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import 'goal_editor_screen.dart';
import 'goal_item_sheet.dart';

/// جزئیات هدف پس‌انداز، پیشرفت و تاریخچهٔ مبالغ کنارگذاشته‌شده.
class GoalDetailScreen extends StatelessWidget {
  const GoalDetailScreen({super.key, required this.goalId});

  final int goalId;

  Future<void> _openContributionSheet(BuildContext context, Goal goal) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ContributionSheet(goal: goal),
    );
    if (result == true && context.mounted) {
      showAppSnack(context, 'مبلغ به هدف اضافه شد.');
    }
  }

  Future<void> _deleteGoal(BuildContext context, Goal goal) async {
    final state = context.read<AppState>();
    final count = state.contributionsForGoal(goal.id!).length;
    final itemsCount = state.itemsForGoal(goal.id!).length;
    final extra = [
      if (itemsCount > 0) '${Fa.digits(itemsCount)} قلم',
      if (count > 0) '${Fa.digits(count)} مبلغ پس‌انداز',
    ];
    final ok = await showConfirmDialog(
      context,
      title: 'حذف هدف؟',
      message: extra.isEmpty
          ? 'هدف «${goal.title}» حذف می‌شود.'
          : 'هدف «${goal.title}» و ${extra.join(' و ')} ثبت‌شده برای آن حذف می‌شوند. موجودی حساب‌ها تغییری نمی‌کند.',
      confirmLabel: 'حذف کن',
      destructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!ok || !context.mounted) return;
    try {
      await state.deleteGoal(goal.id!);
      if (!context.mounted) return;
      Navigator.pop(context);
      showAppSnack(context, 'هدف حذف شد.');
    } catch (e) {
      if (context.mounted) {
        showAppSnack(context, 'حذف نشد: ${e is AppException ? e.message : 'دوباره تلاش کنید.'}', error: true);
      }
    }
  }

  Future<void> _addItem(BuildContext context, Goal goal) async {
    final state = context.read<AppState>();
    final saved = await showGoalItemSheet(
      context,
      goal: goal,
      onSave: (item) => state.saveGoalItem(item),
    );
    if (saved == true && context.mounted) {
      showAppSnack(context, 'قلم به هدف اضافه شد.');
    }
  }

  Future<void> _editItem(BuildContext context, Goal goal, GoalItem item) async {
    final state = context.read<AppState>();
    final saved = await showGoalItemSheet(
      context,
      goal: goal,
      existing: item,
      onSave: (updated) => state.saveGoalItem(updated),
    );
    if (saved == true && context.mounted) {
      showAppSnack(context, 'قلم هدف ویرایش شد.');
    }
  }

  Future<void> _deleteItem(BuildContext context, GoalItem item) async {
    final ok = await showConfirmDialog(
      context,
      title: 'حذف این قلم؟',
      message: 'قلم «${Fa.quantity(item.quantity)} ${item.unitLabel} ${item.kindLabel}» از هدف حذف می‌شود و از جمع مبلغ هدف کم می‌شود.',
      confirmLabel: 'حذف کن',
      destructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!ok || !context.mounted) return;
    try {
      await context.read<AppState>().deleteGoalItem(item.id!);
      if (context.mounted) showAppSnack(context, 'قلم از هدف حذف شد.');
    } catch (e) {
      if (context.mounted) {
        showAppSnack(context, 'حذف نشد: ${e is AppException ? e.message : 'دوباره تلاش کنید.'}', error: true);
      }
    }
  }

  Future<void> _deleteContribution(BuildContext context, GoalContribution contribution) async {
    final ok = await showConfirmDialog(
      context,
      title: 'حذف این مبلغ؟',
      message: 'مبلغ ${Fa.toman(contribution.amount)} از تاریخچهٔ این هدف حذف می‌شود و درصد پیشرفت کم می‌شود.',
      confirmLabel: 'حذف کن',
      destructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!ok || !context.mounted) return;
    try {
      await context.read<AppState>().deleteContribution(contribution.id!);
      if (context.mounted) showAppSnack(context, 'مبلغ از هدف برداشته شد.');
    } catch (e) {
      if (context.mounted) {
        showAppSnack(context, 'حذف نشد: ${e is AppException ? e.message : 'دوباره تلاش کنید.'}', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final goal = state.goalById(goalId);
    if (goal == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('جزئیات هدف')),
        body: const EmptyState(
          icon: Icons.flag_outlined,
          title: 'هدف پیدا نشد',
          message: 'ممکن است این هدف حذف شده باشد.',
        ),
      );
    }

    final color = Color(goal.color);
    final saved = state.goalSaved(goal.id!);
    final target = state.goalTarget(goal);
    final items = state.itemsForGoal(goal.id!);
    final ratio = state.goalProgress(goal);
    final remaining = target - saved;
    final completed = remaining <= 0;
    final contributions = state.contributionsForGoal(goal.id!);
    final targetDate = goal.targetDate;

    String? dateHint;
    if (targetDate != null) {
      final days = dateOnly(targetDate).difference(dateOnly(DateTime.now())).inDays;
      if (completed) {
        dateHint = null;
      } else if (days > 0) {
        dateHint = '${Fa.digits(days)} روز تا تاریخ هدف';
      } else if (days == 0) {
        dateHint = 'امروز آخرین روز هدف است';
      } else {
        dateHint = '${Fa.digits(-days)} روز از تاریخ هدف گذشته است';
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('جزئیات هدف'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'ویرایش هدف',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => GoalEditorScreen(existing: goal)),
            ),
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                gradient: LinearGradient(
                  colors: [color.withValues(alpha: 0.95), color.withValues(alpha: 0.7)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                boxShadow: [
                  BoxShadow(color: color.withValues(alpha: 0.24), blurRadius: 20, offset: const Offset(0, 9)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Icon(appIcon(goal.icon), color: Colors.white, size: 25),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Text(
                          goal.title,
                          style: context.texts.titleLarge?.copyWith(color: Colors.white, fontSize: 19),
                        ),
                      ),
                      if (completed)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.celebration_rounded, size: 14, color: color),
                              const SizedBox(width: 4),
                              Text('تحقق یافت', style: context.texts.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'پس‌اندازشده',
                    style: context.texts.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.8), fontSize: 12),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          Fa.number(saved),
                          style: context.texts.headlineMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(width: 7),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            'از ${Fa.number(target)} تومان',
                            style: context.texts.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.84)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: ratio),
                      duration: const Duration(milliseconds: 650),
                      curve: Curves.easeOutCubic,
                      builder: (context, v, _) => LinearProgressIndicator(
                        value: v,
                        minHeight: 9,
                        color: Colors.white,
                        backgroundColor: Colors.white.withValues(alpha: 0.22),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text(
                        completed ? 'هدف کامل شد؛ آفرین!' : '${Fa.number(remaining)} تومان تا هدف مانده',
                        style: context.texts.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.9), fontSize: 11.5),
                      ),
                      const Spacer(),
                      Text(
                        Fa.percent(ratio * 100),
                        style: context.texts.labelMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                child: Column(
                  children: [
                    InfoRow(icon: Icons.flag_outlined, label: 'مبلغ هدف', value: Fa.toman(target)),
                    Divider(height: 1, color: context.softBorder.withValues(alpha: 0.5)),
                    InfoRow(icon: Icons.savings_outlined, label: 'پس‌اندازشده', value: Fa.toman(saved), valueColor: color),
                    Divider(height: 1, color: context.softBorder.withValues(alpha: 0.5)),
                    InfoRow(
                      icon: Icons.event_outlined,
                      label: 'تاریخ هدف',
                      value: targetDate == null ? 'بدون تاریخ سررسید' : faDate(targetDate, weekday: true),
                    ),
                    if (dateHint != null) ...[
                      Divider(height: 1, color: context.softBorder.withValues(alpha: 0.5)),
                      InfoRow(
                        icon: Icons.hourglass_bottom_rounded,
                        label: 'زمان باقی‌مانده',
                        value: dateHint,
                        valueColor: targetDate != null && dateOnly(targetDate).isBefore(dateOnly(DateTime.now()))
                            ? AppColors.danger
                            : null,
                      ),
                    ],
                    if (goal.note != null && goal.note!.trim().isNotEmpty) ...[
                      Divider(height: 1, color: context.softBorder.withValues(alpha: 0.5)),
                      InfoRow(icon: Icons.notes_rounded, label: 'توضیح', value: goal.note!.trim()),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.colors.primary.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded, size: 18, color: context.colors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'مبالغ این هدف از موجودی حساب‌ها کم نمی‌شود؛ فقط برای پیگیری پیشرفت پس‌انداز است. برای کنارگذاری واقعی، مبلغ را به حساب پس‌انداز منتقل کنید.',
                      style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5, height: 1.7),
                    ),
                  ),
                ],
              ),
            ),
            const SectionHeader(title: 'اجزای هدف (اقلام)', icon: Icons.pie_chart_outline_rounded),
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (items.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          goal.targetAmount > 0
                              ? 'مبلغ فعلی «${Fa.toman(goal.targetAmount)}» به‌صورت یک‌جا ثبت شده است. می‌توانید قلم‌هایی مثل ۱۰ گرم طلا، ۱۰۰ دلار، لیر یا یورو هم به آن اضافه کنید.'
                              : 'هنوز قلمی به این هدف اضافه نشده است. مثلاً می‌توانید ۱۰ گرم طلا یا ۱۰۰ دلار با قیمت هر واحد اضافه کنید.',
                          style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5, height: 1.6),
                        ),
                      )
                    else
                      for (var i = 0; i < items.length; i++) ...[
                        if (i > 0) Divider(height: 1, indent: 46, color: context.softBorder.withValues(alpha: 0.5)),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  items[i].kind == 'gold'
                                      ? Icons.workspace_premium_outlined
                                      : items[i].kind == 'rial'
                                          ? Icons.payments_outlined
                                          : Icons.currency_exchange_rounded,
                                  color: color,
                                  size: 19,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${Fa.quantity(items[i].quantity)} ${items[i].unitLabel} • ${items[i].kindLabel}',
                                      style: context.texts.titleSmall?.copyWith(fontSize: 13),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      items[i].isRial
                                          ? 'پول اصلی (بدون قیمت واحد)'
                                          : (items[i].unitPrice == null
                                              ? 'قیمت واحد ثبت نشده؛ فقط مقدار ذخیره شده است'
                                              : 'قیمت هر ${items[i].unitLabel}: ${Fa.toman(items[i].unitPrice!)} → ${Fa.toman(items[i].valueToman)}'),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              if (!items[i].isRial)
                                Text(
                                  items[i].valueToman > 0 ? Fa.toman(items[i].valueToman) : '—',
                                  style: context.texts.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w700, fontSize: 12),
                                ),
                              IconButton(
                                tooltip: 'ویرایش قلم',
                                visualDensity: VisualDensity.compact,
                                onPressed: () => _editItem(context, goal, items[i]),
                                icon: Icon(Icons.edit_outlined, size: 18, color: context.secondaryText),
                              ),
                              IconButton(
                                tooltip: 'حذف قلم',
                                visualDensity: VisualDensity.compact,
                                onPressed: () => _deleteItem(context, items[i]),
                                icon: Icon(Icons.delete_outline_rounded, size: 19, color: context.secondaryText),
                              ),
                            ],
                          ),
                        ),
                      ],
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      onPressed: () => _addItem(context, goal),
                      icon: const Icon(Icons.add_rounded, size: 19),
                      label: const Text('افزودن قلم (دلار، طلا، لیر، یورو، تومان)'),
                    ),
                  ],
                ),
              ),
            ),
            const SectionHeader(title: 'تاریخچهٔ پس‌انداز', icon: Icons.history_rounded),
            if (contributions.isEmpty)
              Card(
                child: EmptyState(
                  icon: Icons.savings_outlined,
                  title: 'هنوز مبلغی کنار نگذاشته‌اید',
                  message: 'با دکمهٔ «افزودن به پس‌انداز» اولین مبلغ را ثبت کنید و رشد هدف را ببینید.',
                  compact: true,
                ),
              )
            else
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Column(
                    children: [
                      for (var i = 0; i < contributions.length; i++) ...[
                        if (i > 0) Divider(height: 1, indent: 52, color: context.softBorder.withValues(alpha: 0.5)),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(Icons.savings_rounded, color: color, size: 19),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      faDate(contributions[i].date, weekday: true),
                                      style: context.texts.titleSmall?.copyWith(fontSize: 13),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      [
                                        if (contributions[i].accountId != null)
                                          'از ${state.accountName(contributions[i].accountId)}',
                                        if (contributions[i].note != null && contributions[i].note!.trim().isNotEmpty)
                                          contributions[i].note!.trim(),
                                      ].join(' • '),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '+ ${Fa.number(contributions[i].amount)}',
                                style: context.texts.titleSmall?.copyWith(color: color, fontWeight: FontWeight.w700, fontSize: 13.5),
                              ),
                              IconButton(
                                tooltip: 'حذف مبلغ',
                                visualDensity: VisualDensity.compact,
                                onPressed: () => _deleteContribution(context, contributions[i]),
                                icon: Icon(Icons.delete_outline_rounded, size: 19, color: context.secondaryText),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          border: Border(top: BorderSide(color: context.softBorder.withValues(alpha: 0.6))),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _deleteGoal(context, goal),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: BorderSide(color: AppColors.danger.withValues(alpha: 0.4)),
                    ),
                    icon: const Icon(Icons.delete_outline_rounded, size: 20),
                    label: const Text('حذف'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: () => _openContributionSheet(context, goal),
                    icon: const Icon(Icons.add_rounded, size: 20),
                    label: const Text('افزودن به پس‌انداز'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ContributionSheet extends StatefulWidget {
  const _ContributionSheet({required this.goal});

  final Goal goal;

  @override
  State<_ContributionSheet> createState() => _ContributionSheetState();
}

class _ContributionSheetState extends State<_ContributionSheet> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();
  late DateTime _date;
  int _accountId = 0;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _date = dateOnly(DateTime.now());
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final amount = Fa.parseAmount(_amountController.text);
    if (amount == null || amount <= 0) {
      setState(() => _error = 'مبلغ را درست وارد کنید.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await context.read<AppState>().addContribution(
            GoalContribution(
              goalId: widget.goal.id!,
              amount: amount,
              date: _date,
              accountId: _accountId == 0 ? null : _accountId,
              note: _noteController.text.trim().isEmpty ? null : _noteController.text.trim(),
            ),
          );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = err is AppException ? 'ذخیره نشد: ${err.message}' : 'ذخیره نشد. دوباره تلاش کنید.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final remaining = state.goalTarget(widget.goal) - state.goalSaved(widget.goal.id!);
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Color(widget.goal.color).withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(appIcon(widget.goal.icon), color: Color(widget.goal.color), size: 21),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('افزودن به پس‌انداز', style: context.texts.titleMedium?.copyWith(fontSize: 16.5)),
                            const SizedBox(height: 2),
                            Text(
                              remaining > 0
                                  ? '${widget.goal.title} • ${Fa.toman(remaining)} تا هدف مانده'
                                  : '${widget.goal.title} • هدف کامل شده است',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _amountController,
                    keyboardType: TextInputType.number,
                    inputFormatters: const [AmountInputFormatter()],
                    autofocus: true,
                    validator: (v) {
                      final value = Fa.parseAmount(v ?? '');
                      if (value == null || value <= 0) return 'مبلغ را وارد کنید (بیشتر از صفر).';
                      return null;
                    },
                    decoration: const InputDecoration(
                      labelText: 'مبلغ پس‌انداز',
                      hintText: '0',
                      suffixText: 'تومان',
                      prefixIcon: Icon(Icons.savings_outlined),
                    ),
                  ),
                  const SizedBox(height: 14),
                  JalaliDateField(
                    label: 'تاریخ',
                    value: _date,
                    onChanged: (v) => setState(() => _date = v),
                  ),
                  const SizedBox(height: 14),
                  AppSelect<int>(
                    label: 'از کدام حساب؟ (اختیاری)',
                    value: _accountId,
                    prefixIcon: Icons.account_balance_wallet_outlined,
                    helper: 'فقط برای یادداشت بهتر است و موجودی حساب را تغییر نمی‌دهد.',
                    items: [
                      const DropdownMenuItem(value: 0, child: Text('بدون اشاره به حساب')),
                      for (final a in state.activeAccounts) DropdownMenuItem(value: a.id, child: Text(a.name)),
                    ],
                    onChanged: (v) => setState(() => _accountId = v ?? 0),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _noteController,
                    maxLength: 150,
                    decoration: const InputDecoration(
                      labelText: 'توضیح (اختیاری)',
                      hintText: 'مثلاً پس‌انداز حقوق این ماه',
                      prefixIcon: Icon(Icons.notes_rounded),
                      counterText: '',
                    ),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(_error!, style: context.texts.bodySmall?.copyWith(color: AppColors.danger, fontWeight: FontWeight.w600)),
                    ),
                  const SizedBox(height: 6),
                  FilledButton.icon(
                    onPressed: _saving ? null : _submit,
                    icon: _saving
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
                        : const Icon(Icons.check_rounded),
                    label: const Text('ثبت پس‌انداز'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
