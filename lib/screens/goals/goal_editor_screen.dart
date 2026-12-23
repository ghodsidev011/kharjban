import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/category_icons.dart';
import '../../core/utils/jalali.dart';
import '../../core/utils/persian.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/jalali_date_picker.dart';
import '../../core/widgets/pickers.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import 'goal_item_sheet.dart';

/// ساخت یا ویرایش هدف پس‌انداز.
class GoalEditorScreen extends StatefulWidget {
  const GoalEditorScreen({super.key, this.existing});

  final Goal? existing;

  @override
  State<GoalEditorScreen> createState() => _GoalEditorScreenState();
}

class _GoalEditorScreenState extends State<GoalEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _targetController;
  late final TextEditingController _noteController;

  late int _color;
  late String _icon;
  DateTime? _targetDate;
  bool _saving = false;
  String? _error;
  final List<GoalItem> _newItems = [];

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleController = TextEditingController(text: e?.title ?? '');
    _targetController = TextEditingController(text: e == null ? '' : _group(e.targetAmount));
    _noteController = TextEditingController(text: e?.note ?? '');
    _color = e?.color ?? const Color(0xFF0E7C72).toARGB32();
    _icon = e?.icon ?? 'flag';
    _targetDate = e?.targetDate;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _targetController.dispose();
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
    final baseTarget = Fa.parseAmount(_targetController.text) ?? 0;
    final e = widget.existing;
    final existingItems = e == null ? const <GoalItem>[] : state.itemsForGoal(e.id!);
    final existingTotal = existingItems.fold<int>(0, (sum, item) => sum + item.valueToman);
    final newTotal = _newItems.fold<int>(0, (sum, item) => sum + item.valueToman);
    final allTarget = baseTarget + existingTotal + newTotal;
    String? error;
    if (baseTarget < 0) {
      error = 'مبلغ هدف را درست وارد کنید.';
    } else if (baseTarget == 0 && existingItems.isEmpty && _newItems.isEmpty) {
      error = 'مبلغ هدف یا حداقل یک قلم (مثلاً ۱۰ گرم طلا یا ۱۰۰ دلار) وارد کنید.';
    } else if (e != null && allTarget < state.goalSaved(e.id!)) {
      error = 'مبلغ هدف نمی‌تواند کمتر از مبلغ پس‌اندازشده (${Fa.toman(state.goalSaved(e.id!))}) باشد.';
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
      await state.saveGoalWithItems(
        Goal(
          id: e?.id,
          title: _titleController.text.trim(),
          targetAmount: baseTarget,
          targetDate: _targetDate,
          color: _color,
          icon: _icon,
          note: _noteController.text.trim().isEmpty ? null : _noteController.text.trim(),
          archived: e?.archived ?? false,
          createdAt: e?.createdAt,
        ),
        _newItems,
      );
      if (!mounted) return;
      showAppSnack(context, _isEditing ? 'هدف ویرایش شد.' : 'هدف پس‌انداز ساخته شد.');
      Navigator.pop(context, true);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = err is AppException ? 'ذخیره نشد: ${err.message}' : 'ذخیره نشد. دوباره تلاش کنید.';
      });
    }
  }

  Future<void> _addItem() async {
    final existing = widget.existing;
    final draft = Goal(
      id: existing?.id ?? 0,
      title: _titleController.text.trim().isEmpty ? 'هدف جدید' : _titleController.text.trim(),
      targetAmount: 0,
      color: _color,
      icon: _icon,
    );
    final added = await showGoalItemSheet(
      context,
      goal: draft,
      onSave: (item) async {
        _newItems.add(item);
      },
    );
    if (added == true && mounted) {
      setState(() => _error = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final previewTitle = _titleController.text.trim().isEmpty ? 'عنوان هدف' : _titleController.text.trim();
    final baseTarget = Fa.parseAmount(_targetController.text) ?? 0;
    final existingItems = _isEditing ? state.itemsForGoal(widget.existing!.id!) : const <GoalItem>[];
    final existingTotal = existingItems.fold<int>(0, (sum, item) => sum + item.valueToman);
    final newTotal = _newItems.fold<int>(0, (sum, item) => sum + item.valueToman);
    final target = baseTarget + existingTotal + newTotal;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'ویرایش هدف' : 'هدف پس‌انداز جدید'),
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
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: LinearGradient(
                    colors: [Color(_color), Color(_color).withValues(alpha: 0.7)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(17)),
                      child: Icon(appIcon(_icon), color: Colors.white, size: 26),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(previewTitle, style: context.texts.titleMedium?.copyWith(color: Colors.white, fontSize: 16)),
                          const SizedBox(height: 3),
                          Text(
                            _targetDate == null ? 'بدون تاریخ سررسید' : 'تا ${faDate(_targetDate!)}',
                            style: context.texts.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.82), fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          target > 0 ? Fa.compact(target) : '—',
                          style: context.texts.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17),
                        ),
                        Text('تومان', style: context.texts.labelSmall?.copyWith(color: Colors.white.withValues(alpha: 0.82), fontSize: 10.5)),
                      ],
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
                      TextFormField(
                        controller: _titleController,
                        maxLength: 60,
                        textInputAction: TextInputAction.next,
                        onChanged: (_) => setState(() {}),
                        validator: (v) => Validators.required(v, field: 'عنوان هدف'),
                        decoration: const InputDecoration(
                          labelText: 'عنوان هدف',
                          hintText: 'مثلاً سفر به شمال، خرید لپ‌تاپ',
                          prefixIcon: Icon(Icons.flag_outlined),
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _targetController,
                        keyboardType: TextInputType.number,
                        inputFormatters: const [AmountInputFormatter()],
                        onChanged: (_) => setState(() {}),
                        validator: (v) {
                          final text = (v ?? '').trim();
                          if (text.isEmpty) return null;
                          final value = Fa.parseAmount(text);
                          if (value == null || value < 0) return 'مبلغ هدف را درست وارد کنید.';
                          return null;
                        },
                        decoration: InputDecoration(
                          labelText: 'مبلغ هدف (مبلغ یک‌جا، اختیاری)',
                          hintText: '0',
                          suffixText: 'تومان',
                          prefixIcon: const Icon(Icons.savings_outlined),
                          helperText: _isEditing
                              ? 'برای اضافه کردن دلار، طلا یا بقیهٔ قلم‌ها از بخش «اجزای هدف» پایین استفاده کنید.'
                              : 'می‌توانید خالی بگذارید و به جای آن قلم‌هایی مثل ۱۰ گرم طلا یا ۱۰۰ دلار اضافه کنید.',
                        ),
                      ),
                      const SizedBox(height: 14),
                      _OptionalDateField(
                        value: _targetDate,
                        onChanged: (v) => setState(() => _targetDate = v),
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
                          Icon(Icons.pie_chart_outline_rounded, size: 19, color: Color(_color)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text('اجزای هدف (اختیاری)', style: context.texts.titleSmall?.copyWith(fontSize: 14)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'می‌توانید هدف را از چند قلم بسازید: تومان (پول اصلی)، دلار، لیر، یورو یا طلا (گرم). قیمت هر واحد را خودتان می‌نویسید؛ قیمتی از اینترنت گرفته نمی‌شود و می‌تواند خالی بماند.',
                        style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5, height: 1.6),
                      ),
                      if (existingItems.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          'قلم‌های قبلی (${Fa.digits(existingItems.length)} قلم — از صفحهٔ جزئیات قابل ویرایش یا حذف‌اند)',
                          style: context.texts.labelSmall?.copyWith(color: context.secondaryText),
                        ),
                        const SizedBox(height: 4),
                        for (final item in existingItems)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${Fa.quantity(item.quantity)} ${item.unitLabel} ${item.kindLabel}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.texts.bodySmall?.copyWith(fontSize: 12),
                                  ),
                                ),
                                Text(
                                  item.valueToman > 0 ? Fa.toman(item.valueToman) : 'بدون قیمت',
                                  style: context.texts.labelMedium?.copyWith(fontSize: 12, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                      ],
                      if (_newItems.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          'قلم‌های تازه (${Fa.digits(_newItems.length)} قلم)',
                          style: context.texts.labelSmall?.copyWith(color: context.secondaryText),
                        ),
                        const SizedBox(height: 4),
                        for (var i = 0; i < _newItems.length; i++)
                          Container(
                            margin: const EdgeInsets.only(top: 6),
                            padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
                            decoration: BoxDecoration(
                              color: Color(_color).withValues(alpha: 0.07),
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${Fa.quantity(_newItems[i].quantity)} ${_newItems[i].unitLabel} • ${_newItems[i].kindLabel}',
                                        style: context.texts.titleSmall?.copyWith(fontSize: 12.5),
                                      ),
                                      const SizedBox(height: 1),
                                      Text(
                                        _newItems[i].isRial
                                            ? Fa.toman(_newItems[i].valueToman)
                                            : (_newItems[i].unitPrice == null
                                                ? 'قیمت واحد ثبت نشده (فقط مقدار ذخیره می‌شود)'
                                                : '${Fa.toman(_newItems[i].unitPrice!)} × ${Fa.quantity(_newItems[i].quantity)} = ${Fa.toman(_newItems[i].valueToman)}'),
                                        style: context.texts.bodySmall?.copyWith(fontSize: 10.5, color: context.secondaryText),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'حذف قلم',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => setState(() => _newItems.removeAt(i)),
                                  icon: Icon(Icons.delete_outline_rounded, size: 19, color: context.secondaryText),
                                ),
                              ],
                            ),
                          ),
                      ],
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: _saving ? null : _addItem,
                        icon: const Icon(Icons.add_rounded, size: 19),
                        label: const Text('افزودن قلم (دلار، طلا، لیر، یورو، تومان)'),
                      ),
                      if (target > 0) ...[
                        const SizedBox(height: 8),
                        Text(
                          'جمع کل هدف: ${Fa.toman(target)}',
                          style: context.texts.labelMedium?.copyWith(color: Color(_color), fontWeight: FontWeight.w700),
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
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const FieldLabel('رنگ هدف'),
                      ColorPicker(selected: _color, onChanged: (c) => setState(() => _color = c)),
                      const SizedBox(height: 18),
                      const FieldLabel('آیکون هدف'),
                      IconPicker(icons: kGoalIcons, selected: _icon, color: _color, onChanged: (i) => setState(() => _icon = i)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextFormField(
                    controller: _noteController,
                    maxLines: 2,
                    maxLength: 250,
                    decoration: const InputDecoration(
                      labelText: 'توضیح (اختیاری)',
                      hintText: 'چرا این هدف برایتان مهم است؟',
                      prefixIcon: Icon(Icons.notes_rounded),
                      counterText: '',
                    ),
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
              label: Text(_isEditing ? 'ذخیرهٔ تغییرات' : 'ساخت هدف'),
            ),
          ),
        ),
      ),
    );
  }
}

class _OptionalDateField extends StatelessWidget {
  const _OptionalDateField({required this.value, required this.onChanged});

  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FieldLabel('تاریخ هدف', optional: true),
        Material(
          color: context.isDark ? const Color(0xFF1A2825) : const Color(0xFFF3F6F4),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () async {
              final picked = await showJalaliDatePicker(
                context,
                initial: value ?? dateOnly(DateTime.now()).add(const Duration(days: 90)),
                firstDate: dateOnly(DateTime.now()),
                title: 'تاریخ هدف',
              );
              if (picked != null) onChanged(picked);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: context.softBorder.withValues(alpha: 0.6)),
              ),
              child: Row(
                children: [
                  Icon(Icons.event_rounded, size: 20, color: context.secondaryText),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      value == null ? 'بدون تاریخ سررسید' : faDate(value!, weekday: true),
                      style: context.texts.bodyMedium?.copyWith(
                        fontWeight: value == null ? FontWeight.w400 : FontWeight.w600,
                        color: value == null ? context.secondaryText : context.colors.onSurface,
                      ),
                    ),
                  ),
                  if (value != null)
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => onChanged(null),
                      child: Padding(
                        padding: const EdgeInsets.all(3),
                        child: Icon(Icons.close_rounded, size: 18, color: context.secondaryText),
                      ),
                    )
                  else
                    Icon(Icons.add_rounded, size: 19, color: context.colors.primary),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
