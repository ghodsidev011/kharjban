import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/jalali.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/jalali_date_picker.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import 'transaction_filter.dart';

/// شیت فیلتر پیشرفتهٔ تراکنش‌ها.
class TransactionFilterSheet extends StatefulWidget {
  const TransactionFilterSheet({super.key, required this.initial, required this.state});

  final TxnFilter initial;
  final AppState state;

  @override
  State<TransactionFilterSheet> createState() => _TransactionFilterSheetState();
}

class _TransactionFilterSheetState extends State<TransactionFilterSheet> {
  late String? _type;
  late int _accountId;
  late int _categoryId;
  DateTime? _from;
  DateTime? _to;
  late TextEditingController _minController;
  late TextEditingController _maxController;
  late TextEditingController _tagController;
  String? _error;

  @override
  void initState() {
    super.initState();
    final f = widget.initial;
    _type = f.type;
    _accountId = f.accountId ?? 0;
    _categoryId = f.categoryId ?? 0;
    _from = f.from;
    _to = f.to;
    _minController = TextEditingController(text: f.minAmount == null ? '' : _group(f.minAmount!));
    _maxController = TextEditingController(text: f.maxAmount == null ? '' : _group(f.maxAmount!));
    _tagController = TextEditingController(text: f.tag ?? '');
  }

  @override
  void dispose() {
    _minController.dispose();
    _maxController.dispose();
    _tagController.dispose();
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

  void _apply() {
    final min = _minController.text.trim().isEmpty ? null : Fa.parseAmount(_minController.text);
    final max = _maxController.text.trim().isEmpty ? null : Fa.parseAmount(_maxController.text);
    if (_minController.text.trim().isNotEmpty && min == null) {
      setState(() => _error = 'حداقل مبلغ نامعتبر است.');
      return;
    }
    if (_maxController.text.trim().isNotEmpty && max == null) {
      setState(() => _error = 'حداکثر مبلغ نامعتبر است.');
      return;
    }
    if (min != null && max != null && min > max) {
      setState(() => _error = 'حداقل مبلغ نباید بیشتر از حداکثر باشد.');
      return;
    }
    if (_from != null && _to != null && dateOnly(_from!).isAfter(dateOnly(_to!))) {
      setState(() => _error = 'تاریخ شروع نباید بعد از تاریخ پایان باشد.');
      return;
    }
    final tag = _tagController.text.trim();
    Navigator.pop(
      context,
      TxnFilter(
        type: _type,
        accountId: _accountId == 0 ? null : _accountId,
        categoryId: _categoryId == 0 ? null : _categoryId,
        from: _from,
        to: _to,
        minAmount: min,
        maxAmount: max,
        tag: tag.isEmpty ? null : tag,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final accounts = state.accounts;
    final categories = state.categories.where((c) => !c.archived).toList()
      ..sort((a, b) => a.type == b.type ? a.sortOrder.compareTo(b.sortOrder) : a.type.compareTo(b.type));

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.88),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 12, 6),
                child: Row(
                  children: [
                    Icon(Icons.tune_rounded, color: context.colors.primary, size: 22),
                    const SizedBox(width: 8),
                    Text('فیلتر پیشرفته', style: context.texts.titleMedium?.copyWith(fontSize: 17)),
                    const Spacer(),
                    TextButton(
                      onPressed: () => Navigator.pop(context, const TxnFilter()),
                      child: const Text('پاک‌کردن همه'),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const FieldLabel('نوع تراکنش'),
                      Wrap(
                        spacing: 8,
                        children: [
                          ChoiceChip(
                            label: const Text('همه'),
                            selected: _type == null,
                            onSelected: (_) => setState(() => _type = null),
                          ),
                          for (final entry in Txn.typeLabels.entries)
                            ChoiceChip(
                              label: Text(entry.value),
                              selected: _type == entry.key,
                              onSelected: (_) => setState(() => _type = entry.key),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      AppSelect<int>(
                        label: 'حساب',
                        value: _accountId,
                        prefixIcon: Icons.account_balance_wallet_outlined,
                        items: [
                          const DropdownMenuItem(value: 0, child: Text('همه حساب‌ها')),
                          for (final a in accounts)
                            DropdownMenuItem(value: a.id, child: Text(a.archived ? '${a.name} (بایگانی)' : a.name)),
                        ],
                        onChanged: (v) => setState(() => _accountId = v ?? 0),
                      ),
                      const SizedBox(height: 14),
                      AppSelect<int>(
                        label: 'دسته‌بندی',
                        value: _categoryId,
                        prefixIcon: Icons.category_outlined,
                        items: [
                          const DropdownMenuItem(value: 0, child: Text('همه دسته‌ها')),
                          for (final c in categories)
                            DropdownMenuItem(
                              value: c.id,
                              child: Text(
                                '${c.type == 'income' ? 'درآمد' : 'هزینه'} • ${c.parentId == null ? c.name : '↳ ${c.name}'}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) => setState(() => _categoryId = v ?? 0),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _DateFilterBox(
                              label: 'از تاریخ',
                              value: _from,
                              onTap: () async {
                                final picked = await showJalaliDatePicker(
                                  context,
                                  initial: _from ?? _to ?? DateTime.now(),
                                  lastDate: _to,
                                  title: 'از تاریخ',
                                );
                                if (picked != null) setState(() => _from = picked);
                              },
                              onClear: _from == null ? null : () => setState(() => _from = null),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _DateFilterBox(
                              label: 'تا تاریخ',
                              value: _to,
                              onTap: () async {
                                final picked = await showJalaliDatePicker(
                                  context,
                                  initial: _to ?? _from ?? DateTime.now(),
                                  firstDate: _from,
                                  title: 'تا تاریخ',
                                );
                                if (picked != null) setState(() => _to = picked);
                              },
                              onClear: _to == null ? null : () => setState(() => _to = null),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const FieldLabel('حداقل مبلغ', optional: true),
                                TextField(
                                  controller: _minController,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: const [AmountInputFormatter()],
                                  decoration: const InputDecoration(hintText: 'مثلاً 100,000', suffixText: 'تومان'),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const FieldLabel('حداکثر مبلغ', optional: true),
                                TextField(
                                  controller: _maxController,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: const [AmountInputFormatter()],
                                  decoration: const InputDecoration(hintText: 'مثلاً 5,000,000', suffixText: 'تومان'),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const FieldLabel('برچسب', optional: true),
                      TextField(
                        controller: _tagController,
                        decoration: const InputDecoration(
                          hintText: 'مثلاً سفر',
                          prefixIcon: Icon(Icons.label_outline_rounded),
                        ),
                      ),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            _error!,
                            style: context.texts.bodySmall?.copyWith(color: AppColors.danger, fontWeight: FontWeight.w600),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: context.softBorder.withValues(alpha: 0.6))),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context, const TxnFilter()),
                        child: const Text('حذف فیلترها'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        onPressed: _apply,
                        icon: const Icon(Icons.check_rounded, size: 20),
                        label: const Text('اعمال فیلتر'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DateFilterBox extends StatelessWidget {
  const _DateFilterBox({required this.label, required this.value, required this.onTap, this.onClear});

  final String label;
  final DateTime? value;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(label, optional: true),
        Material(
          color: context.isDark ? const Color(0xFF1A2825) : const Color(0xFFF3F6F4),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: context.softBorder.withValues(alpha: 0.6)),
              ),
              child: Row(
                children: [
                  Icon(Icons.calendar_month_rounded, size: 18, color: context.secondaryText),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      value == null ? 'انتخاب' : faDate(value!, year: false),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.texts.bodySmall?.copyWith(
                        color: value == null ? context.secondaryText : context.colors.onSurface,
                        fontWeight: value == null ? FontWeight.w400 : FontWeight.w600,
                      ),
                    ),
                  ),
                  if (onClear != null)
                    InkWell(
                      onTap: onClear,
                      borderRadius: BorderRadius.circular(10),
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Icon(Icons.close_rounded, size: 16, color: context.secondaryText),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
