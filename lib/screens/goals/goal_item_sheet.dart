import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/persian.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/pickers.dart';
import '../../data/models.dart';

/// پنجرهٔ افزودن یا ویرایش یک قلم از اجزای مبلغ هدف پس‌انداز
/// (تومان/ریال، دلار، لیر، یورو یا گرم طلا) با قیمت واحد اختیاری به تومان.
Future<bool?> showGoalItemSheet(
  BuildContext context, {
  required Goal goal,
  GoalItem? existing,
  required Future<void> Function(GoalItem item) onSave,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _GoalItemSheet(goal: goal, existing: existing, onSave: onSave),
  );
}

class _GoalItemSheet extends StatefulWidget {
  const _GoalItemSheet({required this.goal, this.existing, required this.onSave});

  final Goal goal;
  final GoalItem? existing;
  final Future<void> Function(GoalItem item) onSave;

  @override
  State<_GoalItemSheet> createState() => _GoalItemSheetState();
}

class _GoalItemSheetState extends State<_GoalItemSheet> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _quantityController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();
  late String _kind;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _kind = e?.kind ?? 'rial';
    if (e != null) {
      _quantityController.text = _kind == 'rial' ? _group(e.quantity.round()) : Fa.quantity(e.quantity);
      if (e.unitPrice != null && e.unitPrice! > 0) _priceController.text = _group(e.unitPrice!);
    }
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _priceController.dispose();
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

  double? get _quantityValue => Fa.parseQuantity(_quantityController.text);

  int? get _unitPriceValue {
    final text = _priceController.text.trim();
    if (text.isEmpty) return null;
    return Fa.parseAmount(text);
  }

  Future<void> _submit() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final qty = _quantityValue;
    if (qty == null || qty <= 0) {
      setState(() => _error = 'مقدار را درست وارد کنید.');
      return;
    }
    int? price;
    if (_kind != 'rial') {
      final raw = _priceController.text.trim();
      if (raw.isNotEmpty) {
        price = _unitPriceValue;
        if (price == null || price <= 0) {
          setState(() => _error = 'قیمت هر واحد را درست وارد کنید یا خالی بگذارید.');
          return;
        }
      }
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final e = widget.existing;
      await widget.onSave(
        GoalItem(
          id: e?.id,
          goalId: widget.goal.id ?? 0,
          kind: _kind,
          quantity: _kind == 'rial' ? qty.roundToDouble() : qty,
          unitPrice: _kind == 'rial' ? null : price,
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

  String get _valuePreview {
    final qty = _quantityValue;
    if (qty == null || qty <= 0) return '';
    if (_kind == 'rial') return 'ارزش این قلم: ${Fa.toman(qty.round())}';
    final price = _unitPriceValue;
    if (price == null || price <= 0) {
      return 'قیمت واحد ثبت نشده؛ فقط مقدار (${Fa.quantity(qty)} ${GoalItem.unitFor(_kind)}) ذخیره می‌شود.';
    }
    return 'ارزش این قلم: ${Fa.toman((qty * price).round())}';
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existing != null;
    final color = Color(widget.goal.color);
    final unit = GoalItem.unitFor(_kind);
    final isRial = _kind == 'rial';

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.92),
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
                        child: Icon(Icons.pie_chart_outline_rounded, color: color, size: 22),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isEditing ? 'ویرایش قلم هدف' : 'افزودن قلم به هدف',
                              style: context.texts.titleMedium?.copyWith(fontSize: 16.5),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${widget.goal.title} • مثلاً ۱۰ گرم طلا یا ۱۰۰ دلار',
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
                  AppSelect<String>(
                    label: 'نوع قلم',
                    value: _kind,
                    prefixIcon: Icons.category_outlined,
                    helper: isRial
                        ? 'تومان پول اصلی است؛ قیمت واحد لازم ندارد و خود مقدار در جمع هدف حساب می‌شود.'
                        : 'مقدار را به ${GoalItem.unitFor(_kind)} وارد کنید و در صورت دانستن، قیمت هر ${GoalItem.unitFor(_kind)} را به تومان بنویسید.',
                    items: [
                      for (final k in GoalItem.kinds)
                        DropdownMenuItem(
                          value: k,
                          child: Text(k == 'rial' ? 'تومان (پول اصلی)' : '${GoalItem.labelFor(k)} (${GoalItem.unitFor(k)})'),
                        ),
                    ],
                    onChanged: (v) => setState(() {
                      _kind = v ?? 'rial';
                      _error = null;
                    }),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _quantityController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: isRial
                        ? const [AmountInputFormatter()]
                        : [FilteringTextInputFormatter.allow(RegExp(r'[0-9۰-۹٠-٩.,٫٬]'))],
                    autofocus: true,
                    onChanged: (_) => setState(() => _error = null),
                    validator: (v) {
                      final value = Fa.parseQuantity(v ?? '');
                      if (value == null || value <= 0) return 'مقدار را وارد کنید (بیشتر از صفر).';
                      return null;
                    },
                    decoration: InputDecoration(
                      labelText: isRial ? 'مبلغ' : 'مقدار',
                      hintText: isRial ? '0' : 'مثلاً ۱۰',
                      suffixText: unit,
                      prefixIcon: const Icon(Icons.numbers_rounded),
                    ),
                  ),
                  if (!isRial) ...[
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _priceController,
                      keyboardType: TextInputType.number,
                      inputFormatters: const [AmountInputFormatter()],
                      onChanged: (_) => setState(() => _error = null),
                      validator: (v) {
                        final text = (v ?? '').trim();
                        if (text.isEmpty) return null;
                        final value = Fa.parseAmount(text);
                        if (value == null || value <= 0) return 'قیمت هر واحد را درست وارد کنید.';
                        return null;
                      },
                      decoration: InputDecoration(
                        labelText: GoalItem.priceLabelFor(_kind),
                        hintText: 'اختیاری',
                        suffixText: 'تومان',
                        prefixIcon: const Icon(Icons.sell_outlined),
                        helperText: 'قیمت را خودتان وارد می‌کنید؛ برنامه از اینترنت قیمتی نمی‌گیرد. اگر خالی بماند فقط مقدار ذخیره می‌شود.',
                        helperMaxLines: 2,
                      ),
                    ),
                  ],
                  if (_valuePreview.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 10, right: 4),
                      child: Text(
                        _valuePreview,
                        style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5, height: 1.6),
                      ),
                    ),
                  if (_error != null)
                    Container(
                      margin: const EdgeInsets.only(top: 10, bottom: 6),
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
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _saving ? null : _submit,
                    icon: _saving
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
                        : const Icon(Icons.check_rounded),
                    label: Text(isEditing ? 'ذخیرهٔ تغییرات' : 'افزودن قلم'),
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
