import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/jalali.dart';
import '../../core/utils/persian.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/pickers.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import 'debt_editor_screen.dart';
import 'debt_entry_sheet.dart';

/// جزئیات بدهی/طلب، اقساط پرداخت‌شده و امکان ثبت قسط جدید.
class DebtDetailScreen extends StatelessWidget {
  const DebtDetailScreen({super.key, required this.debtId});

  final int debtId;

  Future<void> _openPaymentSheet(BuildContext context, Debt debt) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _PaymentSheet(debt: debt),
    );
    if (result == true && context.mounted) {
      showAppSnack(context, debt.isReceivable ? 'دریافت قسط ثبت شد.' : 'پرداخت قسط ثبت شد.');
    }
  }

  Future<void> _delete(BuildContext context, Debt debt) async {
    final state = context.read<AppState>();
    final count = state.paymentsForDebt(debt.id!).length;
    final entries = state.entriesForDebt(debt.id!).length;
    final extra = [
      if (entries > 0) '${Fa.digits(entries)} ثبت مبلغ',
      if (count > 0) '${Fa.digits(count)} قسط',
    ];
    final ok = await showConfirmDialog(
      context,
      title: 'حذف ${debt.typeLabel}؟',
      message: extra.isEmpty
          ? '«${debt.title}» حذف می‌شود. این کار قابل بازگشت نیست.'
          : '«${debt.title}» و ${extra.join(' و ')} ثبت‌شدهٔ آن حذف می‌شوند. تراکنش‌های مرتبط با اقساط هم حذف خواهند شد.',
      confirmLabel: 'حذف کن',
      destructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!ok || !context.mounted) return;
    try {
      await state.deleteDebt(debt.id!);
      if (!context.mounted) return;
      Navigator.pop(context);
      showAppSnack(context, '${debt.typeLabel} حذف شد.');
    } catch (e) {
      if (context.mounted) {
        showAppSnack(context, 'حذف نشد: ${e is AppException ? e.message : 'دوباره تلاش کنید.'}', error: true);
      }
    }
  }

  Future<void> _deletePayment(BuildContext context, DebtPayment payment, Debt debt) async {
    final ok = await showConfirmDialog(
      context,
      title: 'حذف این قسط؟',
      message: 'قسط ${Fa.toman(payment.amount)} حذف می‌شود و در صورت وجود، تراکنش مرتبط با آن هم برداشته می‌شود.',
      confirmLabel: 'حذف کن',
      destructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!ok || !context.mounted) return;
    try {
      await context.read<AppState>().deleteDebtPayment(payment.id!);
      if (context.mounted) showAppSnack(context, 'قسط حذف شد.');
    } catch (e) {
      if (context.mounted) {
        showAppSnack(context, 'حذف نشد: ${e is AppException ? e.message : 'دوباره تلاش کنید.'}', error: true);
      }
    }
  }

  Future<void> _addEntry(BuildContext context, Debt debt) async {
    final state = context.read<AppState>();
    final saved = await showDebtEntrySheet(
      context,
      debt: debt,
      onSave: (entry) => state.saveDebtEntry(entry),
    );
    if (saved == true && context.mounted) {
      showAppSnack(context, 'ثبت مبلغ اضافه شد.');
    }
  }

  Future<void> _editEntry(BuildContext context, Debt debt, DebtEntry entry) async {
    final state = context.read<AppState>();
    final saved = await showDebtEntrySheet(
      context,
      debt: debt,
      existing: entry,
      onSave: (updated) => state.saveDebtEntry(updated),
    );
    if (saved == true && context.mounted) {
      showAppSnack(context, 'ثبت مبلغ ویرایش شد.');
    }
  }

  Future<void> _deleteEntry(BuildContext context, DebtEntry entry) async {
    final ok = await showConfirmDialog(
      context,
      title: 'حذف این ثبت؟',
      message: 'ثبت ${Fa.toman(entry.amount)} در تاریخ ${faDate(entry.date, year: false)} حذف می‌شود و مبلغ کل کم می‌شود.',
      confirmLabel: 'حذف کن',
      destructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!ok || !context.mounted) return;
    try {
      await context.read<AppState>().deleteDebtEntry(entry.id!);
      if (context.mounted) showAppSnack(context, 'ثبت مبلغ حذف شد.');
    } catch (e) {
      if (context.mounted) {
        showAppSnack(context, 'حذف نشد: ${e is AppException ? e.message : 'دوباره تلاش کنید.'}', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final debt = state.debtById(debtId);
    if (debt == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('جزئیات بدهی/طلب')),
        body: const EmptyState(
          icon: Icons.handshake_outlined,
          title: 'مورد پیدا نشد',
          message: 'ممکن است این بدهی یا طلب حذف شده باشد.',
        ),
      );
    }

    final color = debt.isReceivable ? AppColors.income : AppColors.expense;
    final paid = state.debtPaid(debt.id!);
    final total = state.debtTotal(debt);
    final remaining = state.debtRemaining(debt);
    final ratio = state.debtProgress(debt);
    final payments = state.paymentsForDebt(debt.id!);
    final entries = state.entriesForDebt(debt.id!);
    final settled = remaining <= 0;
    final overdue = !settled && dateOnly(debt.dueDate).isBefore(dateOnly(DateTime.now()));

    return Scaffold(
      appBar: AppBar(
        title: Text('جزئیات ${debt.typeLabel}'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'ویرایش',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => DebtEditorScreen(existing: debt)),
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
                  colors: [color.withValues(alpha: 0.94), color.withValues(alpha: 0.7)],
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
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              debt.isReceivable ? Icons.south_west_rounded : Icons.north_east_rounded,
                              color: Colors.white,
                              size: 14,
                            ),
                            const SizedBox(width: 5),
                            Text(debt.typeLabel, style: context.texts.labelSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                      const Spacer(),
                      if (settled)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.check_circle_rounded, size: 14, color: color),
                              const SizedBox(width: 4),
                              Text('تسویه شد', style: context.texts.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(debt.title, style: context.texts.titleLarge?.copyWith(color: Colors.white, fontSize: 20)),
                  if (debt.counterparty != null && debt.counterparty!.trim().isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(Icons.person_outline_rounded, color: Colors.white70, size: 16),
                        const SizedBox(width: 5),
                        Text(
                          debt.counterparty!.trim(),
                          style: context.texts.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.85)),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 18),
                  Text(
                    settled ? 'همهٔ مبلغ تسویه شد' : 'باقی‌مانده',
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
                          Fa.number(remaining),
                          style: context.texts.headlineMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(width: 7),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(
                            'تومان',
                            style: context.texts.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.82)),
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
                        'پرداخت‌شده: ${Fa.number(paid)} از ${Fa.number(total)} تومان',
                        style: context.texts.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.86), fontSize: 11.5),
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
                    InfoRow(
                      icon: Icons.calendar_month_rounded,
                      label: 'سررسید اولین قسط',
                      value: faDate(debt.dueDate, weekday: true),
                      valueColor: overdue ? AppColors.danger : null,
                    ),
                    if (overdue) ...[
                      Divider(height: 1, color: context.softBorder.withValues(alpha: 0.5)),
                      const InfoRow(
                        icon: Icons.schedule_rounded,
                        label: 'وضعیت',
                        value: 'سررسید گذشته است',
                        valueColor: AppColors.danger,
                      ),
                    ],
                    Divider(height: 1, color: context.softBorder.withValues(alpha: 0.5)),
                    InfoRow(
                      icon: Icons.format_list_numbered_rounded,
                      label: 'اقساط',
                      value: '${Fa.digits(payments.length)} قسط از ${Fa.digits(debt.installmentCount)} قسط',
                    ),
                    Divider(height: 1, color: context.softBorder.withValues(alpha: 0.5)),
                    InfoRow(
                      icon: Icons.account_balance_wallet_outlined,
                      label: 'حساب متصل',
                      value: debt.accountId == null ? 'بدون حساب متصل' : state.accountName(debt.accountId),
                    ),
                    if (debt.note != null && debt.note!.trim().isNotEmpty) ...[
                      Divider(height: 1, color: context.softBorder.withValues(alpha: 0.5)),
                      InfoRow(icon: Icons.notes_rounded, label: 'توضیح', value: debt.note!.trim()),
                    ],
                  ],
                ),
              ),
            ),
            const SectionHeader(title: 'ثبت‌های مبلغ', icon: Icons.playlist_add_check_rounded),
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (entries.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          debt.totalAmount > 0
                              ? 'مبلغ فعلی «${Fa.toman(debt.totalAmount)}» به‌صورت یک‌جا ثبت شده است. می‌توانید مبلغ‌های بعدی را خرده‌خرده با تاریخ اضافه کنید.'
                              : 'هنوز ثبتی ثبت نشده است. هر مبلغی را که در یک تاریخ به این ${debt.typeLabel} اضافه شد اینجا ثبت کنید.',
                          style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5, height: 1.6),
                        ),
                      )
                    else
                      for (var i = 0; i < entries.length; i++) ...[
                        if (i > 0) Divider(height: 1, indent: 46, color: context.softBorder.withValues(alpha: 0.5)),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Icon(Icons.event_note_rounded, color: color, size: 19),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      faDate(entries[i].date, weekday: true),
                                      style: context.texts.titleSmall?.copyWith(fontSize: 13),
                                    ),
                                    if (entries[i].note != null && entries[i].note!.trim().isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        entries[i].note!.trim(),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${debt.isReceivable ? '+' : '−'} ${Fa.number(entries[i].amount)}',
                                style: context.texts.titleSmall?.copyWith(color: color, fontWeight: FontWeight.w700, fontSize: 13.5),
                              ),
                              IconButton(
                                tooltip: 'ویرایش ثبت',
                                visualDensity: VisualDensity.compact,
                                onPressed: () => _editEntry(context, debt, entries[i]),
                                icon: Icon(Icons.edit_outlined, size: 18, color: context.secondaryText),
                              ),
                              IconButton(
                                tooltip: 'حذف ثبت',
                                visualDensity: VisualDensity.compact,
                                onPressed: () => _deleteEntry(context, entries[i]),
                                icon: Icon(Icons.delete_outline_rounded, size: 19, color: context.secondaryText),
                              ),
                            ],
                          ),
                        ),
                      ],
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      onPressed: () => _addEntry(context, debt),
                      icon: const Icon(Icons.add_rounded, size: 19),
                      label: const Text('افزودن ثبت مبلغ'),
                    ),
                  ],
                ),
              ),
            ),
            const SectionHeader(title: 'اقساط ثبت‌شده', icon: Icons.receipt_long_outlined),
            if (payments.isEmpty)
              Card(
                child: EmptyState(
                  icon: Icons.payments_outlined,
                  title: 'هنوز قسطی ثبت نشده',
                  message: debt.isReceivable
                      ? 'هر بار بخشی از طلب خود را دریافت کردید، از دکمهٔ «ثبت دریافت قسط» استفاده کنید.'
                      : 'هر بار بخشی از بدهی خود را پرداخت کردید، از دکمهٔ «ثبت پرداخت قسط» استفاده کنید.',
                  compact: true,
                ),
              )
            else
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Column(
                    children: [
                      for (var i = 0; i < payments.length; i++) ...[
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
                                child: Icon(Icons.check_rounded, color: color, size: 20),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      faDate(payments[i].date, weekday: true),
                                      style: context.texts.titleSmall?.copyWith(fontSize: 13),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      [
                                        if (payments[i].accountId != null) state.accountName(payments[i].accountId),
                                        if (payments[i].note != null && payments[i].note!.trim().isNotEmpty) payments[i].note!.trim(),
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
                                '${debt.isReceivable ? '+' : '−'} ${Fa.number(payments[i].amount)}',
                                style: context.texts.titleSmall?.copyWith(color: color, fontWeight: FontWeight.w700, fontSize: 13.5),
                              ),
                              IconButton(
                                tooltip: 'حذف قسط',
                                visualDensity: VisualDensity.compact,
                                onPressed: () => _deletePayment(context, payments[i], debt),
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
                    onPressed: () => _delete(context, debt),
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
                    onPressed: settled ? null : () => _openPaymentSheet(context, debt),
                    icon: Icon(settled ? Icons.check_circle_rounded : Icons.add_rounded, size: 20),
                    label: Text(
                      settled ? 'تسویه شده' : (debt.isReceivable ? 'ثبت دریافت قسط' : 'ثبت پرداخت قسط'),
                    ),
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

class _PaymentSheet extends StatefulWidget {
  const _PaymentSheet({required this.debt});

  final Debt debt;

  @override
  State<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<_PaymentSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;
  late final TextEditingController _noteController;
  late DateTime _date;
  late int _accountId;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    final debt = widget.debt;
    final paid = state.debtPaid(debt.id!);
    final paymentsCount = state.paymentsForDebt(debt.id!).length;
    final remaining = debt.totalAmount - paid;
    final remainingInstallments = (debt.installmentCount - paymentsCount).clamp(1, 1000);
    var suggestion = (remaining / remainingInstallments).ceil();
    if (suggestion > remaining) suggestion = remaining;
    if (suggestion <= 0) suggestion = 0;
    _amountController = TextEditingController(text: suggestion == 0 ? '' : _group(suggestion));
    _noteController = TextEditingController();
    _date = dateOnly(DateTime.now());
    _accountId = debt.accountId ?? 0;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  static String _group(int value) {
    final s = value.toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return b.toString();
  }

  Future<void> _submit() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final state = context.read<AppState>();
    final debt = widget.debt;
    final amount = Fa.parseAmount(_amountController.text);
    final remaining = state.debtRemaining(debt);
    String? error;
    if (amount == null || amount <= 0) {
      error = 'مبلغ قسط را درست وارد کنید.';
    } else if (amount > remaining) {
      error = 'مبلغ قسط نمی‌تواند بیشتر از باقی‌مانده (${Fa.toman(remaining)}) باشد.';
    } else if (_accountId != 0 && !debt.isReceivable) {
      final balance = state.accountBalance(_accountId);
      if (amount > balance) {
        error = 'موجودی «${state.accountName(_accountId)}» کافی نیست. موجودی فعلی: ${Fa.toman(balance)}.';
      }
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await state.addDebtPayment(
        DebtPayment(
          debtId: debt.id!,
          amount: amount!,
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
    final debt = widget.debt;
    final accounts = state.activeAccounts;
    final remaining = state.debtRemaining(debt);
    final color = debt.isReceivable ? AppColors.income : AppColors.expense;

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
                        decoration: BoxDecoration(color: color.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(13)),
                        child: Icon(debt.isReceivable ? Icons.south_west_rounded : Icons.north_east_rounded, color: color, size: 21),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              debt.isReceivable ? 'ثبت دریافت قسط' : 'ثبت پرداخت قسط',
                              style: context.texts.titleMedium?.copyWith(fontSize: 16.5),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${debt.title} • باقی‌مانده ${Fa.toman(remaining)}',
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
                    onChanged: (_) => setState(() => _error = null),
                    validator: (v) {
                      final value = Fa.parseAmount(v ?? '');
                      if (value == null || value <= 0) return 'مبلغ قسط را وارد کنید.';
                      return null;
                    },
                    decoration: InputDecoration(
                      labelText: 'مبلغ این قسط',
                      hintText: '0',
                      suffixText: 'تومان',
                      prefixIcon: const Icon(Icons.payments_outlined),
                    ),
                  ),
                  const SizedBox(height: 14),
                  JalaliDateField(
                    label: 'تاریخ ${debt.isReceivable ? 'دریافت' : 'پرداخت'}',
                    value: _date,
                    onChanged: (v) => setState(() => _date = v),
                  ),
                  const SizedBox(height: 14),
                  AppSelect<int>(
                    label: 'از/به حساب',
                    value: _accountId,
                    prefixIcon: Icons.account_balance_wallet_outlined,
                    helper: _accountId == 0
                        ? 'بدون انتخاب حساب، فقط قسط ثبت می‌شود و موجودی حساب‌ها تغییر نمی‌کند.'
                        : (debt.isReceivable
                            ? 'مبلغ قسط به حساب «${state.accountName(_accountId)}» اضافه می‌شود و تراکنش درآمد ثبت می‌گردد.'
                            : 'مبلغ قسط از حساب «${state.accountName(_accountId)}» کم می‌شود و تراکنش هزینه ثبت می‌گردد.'),
                    items: [
                      const DropdownMenuItem(value: 0, child: Text('بدون تأثیر روی حساب‌ها')),
                      for (final a in accounts)
                        DropdownMenuItem(
                          value: a.id,
                          child: Text('${a.name} (${Fa.compact(state.accountBalance(a.id!))} تومان)'),
                        ),
                    ],
                    onChanged: (v) => setState(() {
                      _accountId = v ?? 0;
                      _error = null;
                    }),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _noteController,
                    maxLength: 150,
                    decoration: const InputDecoration(
                      labelText: 'توضیح (اختیاری)',
                      hintText: 'مثلاً قسط سوم',
                      prefixIcon: Icon(Icons.notes_rounded),
                      counterText: '',
                    ),
                  ),
                  if (_error != null)
                    Container(
                      margin: const EdgeInsets.only(top: 4, bottom: 10),
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: AppColors.danger.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.error_outline_rounded, color: AppColors.danger, size: 18),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(_error!, style: context.texts.bodySmall?.copyWith(color: AppColors.danger, fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: _saving ? null : _submit,
                    icon: _saving
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
                        : const Icon(Icons.check_rounded),
                    label: Text(debt.isReceivable ? 'ثبت دریافت' : 'ثبت پرداخت'),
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
