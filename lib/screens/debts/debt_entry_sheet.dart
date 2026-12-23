import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/jalali.dart';
import '../../core/utils/persian.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/pickers.dart';
import '../../data/models.dart';

/// پنجرهٔ افزودن یا ویرایش یک ثبت مبلغ خرده‌خرده برای بدهی/طلب.
/// ذخیره از طریق [onSave] انجام می‌شود تا در صورت خطا، فرم باز بماند و کاربر بتواند دوباره تلاش کند.
Future<bool?> showDebtEntrySheet(
  BuildContext context, {
  required Debt debt,
  DebtEntry? existing,
  required Future<void> Function(DebtEntry entry) onSave,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _DebtEntrySheet(debt: debt, existing: existing, onSave: onSave),
  );
}

class _DebtEntrySheet extends StatefulWidget {
  const _DebtEntrySheet({required this.debt, this.existing, required this.onSave});

  final Debt debt;
  final DebtEntry? existing;
  final Future<void> Function(DebtEntry entry) onSave;

  @override
  State<_DebtEntrySheet> createState() => _DebtEntrySheetState();
}

class _DebtEntrySheetState extends State<_DebtEntrySheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;
  late final TextEditingController _noteController;
  late DateTime _date;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _amountController = TextEditingController(text: e == null ? '' : _group(e.amount));
    _noteController = TextEditingController(text: e?.note ?? '');
    _date = e == null ? dateOnly(DateTime.now()) : dateOnly(e.date);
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
    final amount = Fa.parseAmount(_amountController.text);
    if (amount == null || amount <= 0) {
      setState(() => _error = 'مبلغ ثبت را درست وارد کنید.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final e = widget.existing;
      await widget.onSave(
        DebtEntry(
          id: e?.id,
          debtId: widget.debt.id ?? 0,
          amount: amount,
          date: _date,
          note: _noteController.text.trim().isEmpty ? null : _noteController.text.trim(),
          createdAt: e?.createdAt,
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
    final debt = widget.debt;
    final isEditing = widget.existing != null;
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
                        child: Icon(Icons.playlist_add_rounded, color: color, size: 22),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isEditing ? 'ویرایش ثبت مبلغ' : 'افزودن ثبت مبلغ',
                              style: context.texts.titleMedium?.copyWith(fontSize: 16.5),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isEditing
                                  ? debt.title
                                  : '${debt.title} • مبلغی که در یک تاریخ ' '${debt.isReceivable ? 'طلب' : 'بدهی'} ' 'شما اضافه می‌کند',
                              maxLines: 2,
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
                      if (value == null || value <= 0) return 'مبلغ این ثبت را وارد کنید.';
                      return null;
                    },
                    decoration: const InputDecoration(
                      labelText: 'مبلغ',
                      hintText: '0',
                      suffixText: 'تومان',
                      prefixIcon: Icon(Icons.payments_outlined),
                    ),
                  ),
                  const SizedBox(height: 14),
                  JalaliDateField(
                    label: 'تاریخ ثبت',
                    value: _date,
                    onChanged: (v) => setState(() => _date = v),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _noteController,
                    maxLength: 150,
                    decoration: const InputDecoration(
                      labelText: 'توضیح (اختیاری)',
                      hintText: 'مثلاً واریز کارت‌به‌کارت',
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
                    label: Text(isEditing ? 'ذخیرهٔ تغییرات' : 'ثبت مبلغ'),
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
