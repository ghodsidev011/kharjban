import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/jalali.dart';
import '../../core/utils/persian.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/pickers.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import 'debt_entry_sheet.dart';

/// ثبت یا ویرایش بدهی/طلب با تعداد اقساط، سررسید و ثبت‌های مبلغ خرده‌خرده.
class DebtEditorScreen extends StatefulWidget {
  const DebtEditorScreen({super.key, this.existing});

  final Debt? existing;

  @override
  State<DebtEditorScreen> createState() => _DebtEditorScreenState();
}

class _DebtEditorScreenState extends State<DebtEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _counterpartyController;
  late final TextEditingController _totalController;
  late final TextEditingController _countController;
  late final TextEditingController _noteController;

  late String _type;
  late DateTime _dueDate;
  int _accountId = 0;
  bool _saving = false;
  String? _error;
  final List<DebtEntry> _newEntries = [];

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleController = TextEditingController(text: e?.title ?? '');
    _counterpartyController = TextEditingController(text: e?.counterparty ?? '');
    _totalController = TextEditingController(text: e == null ? '' : _group(e.totalAmount));
    _countController = TextEditingController(text: (e?.installmentCount ?? 1).toString());
    _noteController = TextEditingController(text: e?.note ?? '');
    _type = e?.type ?? 'payable';
    _dueDate = e?.dueDate ?? dateOnly(DateTime.now()).add(const Duration(days: 30));
    _accountId = e?.accountId ?? 0;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _counterpartyController.dispose();
    _totalController.dispose();
    _countController.dispose();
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

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final state = context.read<AppState>();
    final total = Fa.parseAmount(_totalController.text) ?? 0;
    final count = int.tryParse(Fa.toLatinDigits(_countController.text.trim()));
    final existingEntries = _isEditing ? state.entriesForDebt(widget.existing!.id!).length : 0;
    final existingTotal = _isEditing ? state.entriesTotalForDebt(widget.existing!.id!) : 0;
    final newTotal = _newEntries.fold<int>(0, (sum, e) => sum + e.amount);
    final allTotal = total + existingTotal + newTotal;
    String? error;
    if (total < 0) {
      error = 'مبلغ کل را درست وارد کنید.';
    } else if (total == 0 && existingEntries == 0 && _newEntries.isEmpty) {
      error = 'مبلغ کل یا حداقل یک ثبت با تاریخ و مبلغ وارد کنید.';
    } else if (count == null || count < 1 || count > 1000) {
      error = 'تعداد اقساط باید بین ۱ تا ۱۰۰۰ باشد.';
    } else if (_isEditing && allTotal < state.debtPaid(widget.existing!.id!)) {
      error = 'مبلغ کل نمی‌تواند کمتر از مبلغ پرداخت‌شده (${Fa.toman(state.debtPaid(widget.existing!.id!))}) باشد.';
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
      final e = widget.existing;
      await state.saveDebtWithEntries(
        Debt(
          id: e?.id,
          title: _titleController.text.trim(),
          type: _type,
          counterparty: _counterpartyController.text.trim().isEmpty ? null : _counterpartyController.text.trim(),
          totalAmount: total,
          installmentCount: count!,
          dueDate: _dueDate,
          accountId: _accountId == 0 ? null : _accountId,
          note: _noteController.text.trim().isEmpty ? null : _noteController.text.trim(),
          archived: e?.archived ?? false,
          createdAt: e?.createdAt,
        ),
        _newEntries,
      );
      if (!mounted) return;
      showAppSnack(context, _isEditing ? 'بدهی/طلب ویرایش شد.' : 'بدهی/طلب ثبت شد.');
      Navigator.pop(context, true);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = err is AppException ? 'ذخیره نشد: ${err.message}' : 'ذخیره نشد. دوباره تلاش کنید.';
      });
    }
  }

  Future<void> _addEntry() async {
    final existing = widget.existing;
    final draft = Debt(
      id: existing?.id ?? 0,
      title: _titleController.text.trim().isEmpty ? 'بدهی/طلب جدید' : _titleController.text.trim(),
      type: _type,
      totalAmount: 0,
      dueDate: _dueDate,
    );
    final added = await showDebtEntrySheet(
      context,
      debt: draft,
      onSave: (entry) async {
        _newEntries.add(entry);
      },
    );
    if (added == true && mounted) {
      setState(() => _error = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final accounts = state.activeAccounts;
    final hasPayments = _isEditing && state.paymentsForDebt(widget.existing!.id!).isNotEmpty;
    final baseTotal = Fa.parseAmount(_totalController.text) ?? 0;
    final existingEntries = _isEditing ? state.entriesForDebt(widget.existing!.id!) : const <DebtEntry>[];
    final existingEntriesTotal = existingEntries.fold<int>(0, (sum, e) => sum + e.amount);
    final newEntriesTotal = _newEntries.fold<int>(0, (sum, e) => sum + e.amount);
    final total = baseTotal + existingEntriesTotal + newEntriesTotal;
    final count = int.tryParse(Fa.toLatinDigits(_countController.text.trim())) ?? 0;
    final perInstallment = (total > 0 && count > 0) ? (total / count).ceil() : 0;
    final isReceivable = _type == 'receivable';
    final color = isReceivable ? AppColors.income : AppColors.expense;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'ویرایش بدهی/طلب' : 'بدهی یا طلب جدید'),
        centerTitle: true,
      ),
      body: SafeArea(
        bottom: false,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'payable', label: Text('بدهی من'), icon: Icon(Icons.north_east_rounded, size: 17)),
                  ButtonSegment(value: 'receivable', label: Text('طلب من'), icon: Icon(Icons.south_west_rounded, size: 17)),
                ],
                selected: {_type},
                onSelectionChanged: (v) {
                  if (hasPayments && v.first != _type) {
                    showAppSnack(context, 'بعد از ثبت قسط، نوع بدهی/طلب قابل تغییر نیست.', error: true);
                    return;
                  }
                  setState(() {
                    _type = v.first;
                    _error = null;
                  });
                },
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (isReceivable ? AppColors.income : AppColors.expense).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Row(
                  children: [
                    Icon(
                      isReceivable ? Icons.south_west_rounded : Icons.north_east_rounded,
                      color: isReceivable ? AppColors.income : AppColors.expense,
                      size: 19,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        isReceivable
                            ? 'پولی که دیگران به شما بدهکارند و باید دریافت کنید.'
                            : 'پولی که شما به دیگران بدهکارید و باید پرداخت کنید.',
                        style: context.texts.bodySmall?.copyWith(color: context.secondaryText, height: 1.6),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: _titleController,
                        maxLength: 60,
                        textInputAction: TextInputAction.next,
                        validator: (v) => Validators.required(v, field: 'عنوان'),
                        decoration: const InputDecoration(
                          labelText: 'عنوان',
                          hintText: 'مثلاً وام مسکن، قرض از دوست',
                          prefixIcon: Icon(Icons.title_rounded),
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _counterpartyController,
                        maxLength: 50,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'طرف حساب (اختیاری)',
                          hintText: 'نام شخص یا موسسه',
                          prefixIcon: Icon(Icons.person_outline_rounded),
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _totalController,
                        keyboardType: TextInputType.number,
                        inputFormatters: const [AmountInputFormatter()],
                        onChanged: (_) => setState(() {}),
                        validator: (v) {
                          final text = (v ?? '').trim();
                          if (text.isEmpty) return null;
                          final value = Fa.parseAmount(text);
                          if (value == null || value < 0) return 'مبلغ کل را درست وارد کنید.';
                          return null;
                        },
                        decoration: InputDecoration(
                          labelText: 'مبلغ کل (مبلغ یک‌جا)',
                          hintText: '0',
                          suffixText: 'تومان',
                          prefixIcon: const Icon(Icons.payments_outlined),
                          helperText: _isEditing
                              ? 'برای اضافه‌کردن مبلغ‌های بعدی با تاریخ، از بخش «ثبت‌های مبلغ» پایین استفاده کنید.'
                              : 'می‌توانید خالی بگذارید و مبلغ‌ها را خرده‌خرده با تاریخ ثبت کنید.',
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _countController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
                        onChanged: (_) => setState(() {}),
                        validator: (v) {
                          final value = int.tryParse(Fa.toLatinDigits((v ?? '').trim()));
                          if (value == null || value < 1 || value > 1000) return 'تعداد اقساط باید بین ۱ تا ۱۰۰۰ باشد.';
                          return null;
                        },
                        decoration: InputDecoration(
                          labelText: 'تعداد اقساط',
                          hintText: '1',
                          suffixText: 'قسط',
                          prefixIcon: const Icon(Icons.format_list_numbered_rounded),
                          helperText: perInstallment > 0 ? 'مبلغ هر قسط تقریباً ${Fa.toman(perInstallment)}' : null,
                        ),
                      ),
                      const SizedBox(height: 14),
                      JalaliDateField(
                        label: 'سررسید اولین قسط',
                        value: _dueDate,
                        onChanged: (v) => setState(() => _dueDate = v),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.playlist_add_check_rounded, size: 19, color: color),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text('ثبت‌های مبلغ خرده‌خرده', style: context.texts.titleSmall?.copyWith(fontSize: 14)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'هر مبلغی که در یک تاریخ اضافه شد را جداگانه ثبت کنید؛ مثلاً «در تاریخ فلان ۵۰۰ هزار تومان». مبلغ کل از جمع همهٔ ثبت‌ها به‌روز می‌شود.',
                        style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5, height: 1.6),
                      ),
                      if (existingEntries.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          'ثبت‌های قبلی (${Fa.digits(existingEntries.length)} ثبت — از صفحهٔ جزئیات قابل ویرایش یا حذف‌اند)',
                          style: context.texts.labelSmall?.copyWith(color: context.secondaryText),
                        ),
                        const SizedBox(height: 4),
                        for (final e in existingEntries)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    [faDate(e.date, year: false), if (e.note != null && e.note!.trim().isNotEmpty) e.note!.trim()].join(' • '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.texts.bodySmall?.copyWith(fontSize: 12),
                                  ),
                                ),
                                Text(Fa.toman(e.amount), style: context.texts.labelMedium?.copyWith(fontSize: 12, fontWeight: FontWeight.w700)),
                              ],
                            ),
                          ),
                      ],
                      if (_newEntries.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          'ثبت‌های تازه (${Fa.digits(_newEntries.length)} ثبت)',
                          style: context.texts.labelSmall?.copyWith(color: context.secondaryText),
                        ),
                        const SizedBox(height: 4),
                        for (var i = 0; i < _newEntries.length; i++)
                          Container(
                            margin: const EdgeInsets.only(top: 6),
                            padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.07),
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        faDate(_newEntries[i].date, weekday: true),
                                        style: context.texts.bodySmall?.copyWith(fontSize: 10.5, color: context.secondaryText),
                                      ),
                                      const SizedBox(height: 1),
                                      Text(
                                        [Fa.toman(_newEntries[i].amount), if (_newEntries[i].note != null) _newEntries[i].note!].join(' • '),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: context.texts.titleSmall?.copyWith(fontSize: 12.5),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'حذف ثبت',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => setState(() => _newEntries.removeAt(i)),
                                  icon: Icon(Icons.delete_outline_rounded, size: 19, color: context.secondaryText),
                                ),
                              ],
                            ),
                          ),
                      ],
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: _saving ? null : _addEntry,
                        icon: const Icon(Icons.add_rounded, size: 19),
                        label: const Text('افزودن ثبت مبلغ'),
                      ),
                      if (total > 0) ...[
                        const SizedBox(height: 8),
                        Text(
                          'جمع کل: ${Fa.toman(total)}',
                          style: context.texts.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppSelect<int>(
                        label: 'حساب متصل (اختیاری)',
                        value: _accountId,
                        prefixIcon: Icons.account_balance_wallet_outlined,
                        helper: 'هنگام ثبت هر قسط، تراکنش متناظر در این حساب ثبت می‌شود. می‌توانید هنگام پرداخت هم حساب را تغییر دهید.',
                        items: [
                          const DropdownMenuItem(value: 0, child: Text('بدون اتصال به حساب')),
                          for (final a in accounts) DropdownMenuItem(value: a.id, child: Text(a.name)),
                        ],
                        onChanged: (v) => setState(() => _accountId = v ?? 0),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _noteController,
                        maxLines: 2,
                        maxLength: 300,
                        decoration: const InputDecoration(
                          labelText: 'توضیح (اختیاری)',
                          hintText: 'جزئیات بیشتر دربارهٔ این بدهی یا طلب',
                          prefixIcon: Icon(Icons.notes_rounded),
                          counterText: '',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_error != null)
                Container(
                  margin: const EdgeInsets.only(top: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.danger.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.error_outline_rounded, color: AppColors.danger, size: 19),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(_error!, style: context.texts.bodySmall?.copyWith(color: AppColors.danger, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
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
            child: FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
                  : const Icon(Icons.check_rounded),
              label: Text(_isEditing ? 'ذخیرهٔ تغییرات' : 'ثبت بدهی/طلب'),
            ),
          ),
        ),
      ),
    );
  }
}
