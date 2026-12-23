import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/jalali.dart';
import '../../core/utils/persian.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_widgets.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';

/// تعیین یا ویرایش سقف بودجهٔ یک دسته در یک ماه شمسی.
class BudgetEditorScreen extends StatefulWidget {
  const BudgetEditorScreen({super.key, required this.jy, required this.jm, this.existing});

  final int jy;
  final int jm;
  final Budget? existing;

  @override
  State<BudgetEditorScreen> createState() => _BudgetEditorScreenState();
}

class _BudgetEditorScreenState extends State<BudgetEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;
  int? _categoryId;
  bool _saving = false;
  String? _error;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _categoryId = widget.existing?.categoryId;
    _amountController = TextEditingController(
      text: widget.existing == null ? '' : _group(widget.existing!.amount),
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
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

  Budget? _previousMonthBudget(AppState state) {
    if (_categoryId == null) return null;
    final prev = JalaliDate(widget.jy, widget.jm, 1).addMonths(-1);
    for (final b in state.budgets) {
      if (b.categoryId == _categoryId && b.jy == prev.year && b.jm == prev.month) return b;
    }
    return null;
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    if (_categoryId == null) {
      setState(() => _error = 'دسته‌بندی را انتخاب کنید.');
      return;
    }
    final amount = Fa.parseAmount(_amountController.text);
    final amountError = Validators.positiveAmount(amount);
    if (amountError != null) {
      setState(() => _error = amountError);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final e = widget.existing;
      await context.read<AppState>().saveBudget(
            Budget(
              id: e?.id,
              categoryId: _categoryId!,
              amount: amount!,
              jy: widget.jy,
              jm: widget.jm,
            ),
          );
      if (!mounted) return;
      showAppSnack(context, _isEditing ? 'بودجه ویرایش شد.' : 'بودجه ثبت شد.');
      Navigator.pop(context, true);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = err is AppException ? 'ذخیره نشد: ${err.message}' : 'ذخیره نشد. دوباره تلاش کنید.';
      });
    }
  }

  Future<void> _delete() async {
    final e = widget.existing;
    if (e == null) return;
    final ok = await showConfirmDialog(
      context,
      title: 'حذف بودجه؟',
      message: 'سقف بودجهٔ این دسته برای ${faMonthYear(widget.jy, widget.jm)} حذف می‌شود. تراکنش‌ها دست‌نخورده می‌مانند.',
      confirmLabel: 'حذف کن',
      destructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!ok || !mounted) return;
    try {
      await context.read<AppState>().deleteBudget(e.id!);
      if (!mounted) return;
      Navigator.pop(context, 'deleted');
      showAppSnack(context, 'بودجه حذف شد.');
    } catch (e) {
      if (mounted) {
        showAppSnack(context, 'حذف نشد: ${e is AppException ? e.message : 'دوباره تلاش کنید.'}', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final categories = state.categoriesOfType('expense');
    final previous = _previousMonthBudget(state);
    final spent = _categoryId == null ? 0 : state.spentForCategory(_categoryId!, widget.jy, widget.jm);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'ویرایش بودجه' : 'بودجهٔ جدید'),
        centerTitle: true,
        actions: [
          if (_isEditing)
            IconButton(
              tooltip: 'حذف بودجه',
              onPressed: _saving ? null : _delete,
              icon: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
            ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            children: [
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: context.colors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    Icon(Icons.calendar_month_rounded, color: context.colors.primary, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('دورهٔ بودجه', style: context.texts.labelSmall?.copyWith(color: context.secondaryText)),
                          const SizedBox(height: 2),
                          Text(faMonthYear(widget.jy, widget.jm), style: context.texts.titleSmall?.copyWith(fontSize: 14.5)),
                        ],
                      ),
                    ),
                    Text(
                      'ماهانه',
                      style: context.texts.labelSmall?.copyWith(color: context.colors.primary, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppSelect<int>(
                        label: 'دسته‌بندی هزینه',
                        value: _categoryId,
                        hint: 'انتخاب دسته',
                        prefixIcon: Icons.category_outlined,
                        helper: 'برای دسته‌های اصلی، هزینهٔ زیرمجموعه‌ها هم در بودجه حساب می‌شود.',
                        items: [
                          for (final c in categories)
                            DropdownMenuItem(
                              value: c.id,
                              child: Text(c.parentId == null ? c.name : '↳ ${c.name}', overflow: TextOverflow.ellipsis),
                            ),
                        ],
                        onChanged: (v) => setState(() {
                          _categoryId = v;
                          _error = null;
                        }),
                      ),
                      if (_categoryId != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          'هزینهٔ ثبت‌شده در این دسته برای این ماه: ${Fa.toman(spent)}',
                          style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                        ),
                      ],
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _amountController,
                        keyboardType: TextInputType.number,
                        inputFormatters: const [AmountInputFormatter()],
                        onChanged: (_) => setState(() => _error = null),
                        validator: (v) {
                          final value = Fa.parseAmount(v ?? '');
                          if (value == null || value <= 0) return 'سقف بودجه را وارد کنید (بیشتر از صفر).';
                          return null;
                        },
                        decoration: InputDecoration(
                          labelText: 'سقف بودجه',
                          hintText: '0',
                          suffixText: 'تومان',
                          prefixIcon: const Icon(Icons.savings_outlined),
                          helperText: previous == null
                              ? null
                              : 'بودجهٔ ماه قبل این دسته: ${Fa.toman(previous.amount)}',
                        ),
                      ),
                      if (previous != null && previous.amount != widget.existing?.amount)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () => setState(() {
                              _amountController.text = _group(previous.amount);
                              _error = null;
                            }),
                            icon: const Icon(Icons.copy_all_rounded, size: 16),
                            label: Text('استفاده از مبلغ ماه قبل (${Fa.number(previous.amount)} تومان)'),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded, size: 17, color: context.secondaryText),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'وقتی هزینه‌های یک دسته به ۸۰٪ سقف برسد، نشان «نزدیک سقف» و در صورت عبور از سقف، هشدار قرمز نمایش داده می‌شود.',
                      style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 12, height: 1.7),
                    ),
                  ),
                ],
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
              label: Text(_isEditing ? 'ذخیرهٔ تغییرات' : 'ثبت بودجه'),
            ),
          ),
        ),
      ),
    );
  }
}
