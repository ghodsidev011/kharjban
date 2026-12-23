import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/jalali.dart';
import '../../core/utils/persian.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/pickers.dart';
import '../../data/models.dart';
import '../../services/notification_service.dart';
import '../../state/app_state.dart';

/// ثبت یا ویرایش یک تراکنش تکرارشوندهٔ ماهانه همراه تنظیم یادآور.
class RecurringEditorScreen extends StatefulWidget {
  const RecurringEditorScreen({super.key, this.existing});

  final Recurring? existing;

  @override
  State<RecurringEditorScreen> createState() => _RecurringEditorScreenState();
}

class _RecurringEditorScreenState extends State<RecurringEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _amountController;
  late final TextEditingController _noteController;

  late String _type;
  int? _accountId;
  int? _categoryId;
  late DateTime _nextDueDate;
  late bool _reminderEnabled;
  late int _daysBefore;
  late int _hour;
  late bool _active;
  bool _saving = false;
  String? _error;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final state = context.read<AppState>();
    _titleController = TextEditingController(text: e?.title ?? '');
    _amountController = TextEditingController(text: e == null ? '' : _group(e.amount));
    _noteController = TextEditingController(text: e?.note ?? '');
    _type = e?.type ?? 'expense';
    _accountId = e?.accountId ?? (state.activeAccounts.isNotEmpty ? state.activeAccounts.first.id : null);
    _categoryId = e?.categoryId;
    _nextDueDate = e?.nextDueDate ?? dateOnly(DateTime.now());
    _reminderEnabled = e?.reminderEnabled ?? true;
    _daysBefore = e?.reminderDaysBefore ?? 1;
    _hour = e?.reminderHour ?? 9;
    _active = e?.active ?? true;
  }

  @override
  void dispose() {
    _titleController.dispose();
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

  void _setType(String type) {
    if (_type == type) return;
    setState(() {
      _type = type;
      final cat = context.read<AppState>().categoryById(_categoryId);
      if (cat != null && cat.type != type) _categoryId = null;
      _error = null;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final state = context.read<AppState>();
    final amount = Fa.parseAmount(_amountController.text);
    String? error;
    if (amount == null || amount <= 0) {
      error = 'مبلغ را درست وارد کنید.';
    } else if (_accountId == null || state.accountById(_accountId) == null) {
      error = 'حساب را انتخاب کنید.';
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
      await state.saveRecurring(
        Recurring(
          id: e?.id,
          title: _titleController.text.trim(),
          type: _type,
          amount: amount!,
          accountId: _accountId!,
          categoryId: _categoryId,
          dayOfMonth: _nextDueDate.day,
          nextDueDate: dateOnly(_nextDueDate),
          reminderEnabled: _reminderEnabled,
          reminderDaysBefore: _daysBefore,
          reminderHour: _hour,
          active: _active,
          note: _noteController.text.trim().isEmpty ? null : _noteController.text.trim(),
          createdAt: e?.createdAt,
        ),
      );
      if (_reminderEnabled && _active) {
        await NotificationService.instance.requestPermission();
      }
      if (!mounted) return;
      showAppSnack(
        context,
        _isEditing
            ? 'تغییرات ذخیره شد.'
            : (_reminderEnabled ? 'ثبت شد؛ یادآور برای سررسید تنظیم می‌شود.' : 'ثبت شد.'),
      );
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
      title: 'حذف مورد تکرارشونده؟',
      message: '«${e.title}» و یادآورهای آن حذف می‌شوند. تراکنش‌هایی که قبلاً از این مورد ثبت شده‌اند باقی می‌مانند.',
      confirmLabel: 'حذف کن',
      destructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!ok || !mounted) return;
    try {
      await context.read<AppState>().deleteRecurring(e.id!);
      if (!mounted) return;
      Navigator.pop(context, 'deleted');
      showAppSnack(context, 'مورد تکرارشونده حذف شد.');
    } catch (e) {
      if (mounted) {
        showAppSnack(context, 'حذف نشد: ${e is AppException ? e.message : 'دوباره تلاش کنید.'}', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final accounts = state.accounts.where((a) => !a.archived || a.id == _accountId).toList();
    final reminderDate = dateOnly(_nextDueDate).subtract(Duration(days: _daysBefore));
    final hourText = '${_hour.toString().padLeft(2, '0')}:۰۰';

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'ویرایش مورد تکرارشونده' : 'مورد تکرارشوندهٔ جدید'),
        centerTitle: true,
        actions: [
          if (_isEditing)
            IconButton(
              tooltip: 'حذف',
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
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'expense', label: Text('هزینهٔ ماهانه'), icon: Icon(Icons.north_east_rounded, size: 17)),
                  ButtonSegment(value: 'income', label: Text('درآمد ماهانه'), icon: Icon(Icons.south_west_rounded, size: 17)),
                ],
                selected: {_type},
                onSelectionChanged: (v) => _setType(v.first),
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
                          hintText: 'مثلاً اجارهٔ خانه، حقوق ماهانه',
                          prefixIcon: Icon(Icons.event_repeat_rounded),
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _amountController,
                        keyboardType: TextInputType.number,
                        inputFormatters: const [AmountInputFormatter()],
                        onChanged: (_) => setState(() => _error = null),
                        validator: (v) {
                          final value = Fa.parseAmount(v ?? '');
                          if (value == null || value <= 0) return 'مبلغ را وارد کنید (بیشتر از صفر).';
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
                      AppSelect<int>(
                        label: 'حساب',
                        value: _accountId,
                        prefixIcon: Icons.account_balance_wallet_outlined,
                        items: [
                          for (final a in accounts)
                            DropdownMenuItem(value: a.id, child: Text(a.archived ? '${a.name} (بایگانی)' : a.name)),
                        ],
                        onChanged: (v) => setState(() => _accountId = v),
                      ),
                      const SizedBox(height: 14),
                      CategorySelector(
                        type: _type,
                        selectedId: _categoryId,
                        onChanged: (v) => setState(() => _categoryId = v),
                      ),
                      const SizedBox(height: 14),
                      JalaliDateField(
                        label: 'سررسید بعدی',
                        value: _nextDueDate,
                        onChanged: (v) => setState(() => _nextDueDate = v),
                        icon: Icons.event_available_rounded,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'این مورد هر ماه در همین روز تکرار می‌شود. اگر روز آخر ماه نباشد، در ماه‌های کوتاه‌تر به آخرین روز ماه تنظیم می‌گردد.',
                        style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5, height: 1.6),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('یادآور محلی', style: context.texts.titleSmall?.copyWith(fontSize: 14)),
                        subtitle: Text(
                          'در روز تعیین‌شده یک اعلان روی همین گوشی نمایش داده می‌شود.',
                          style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                        ),
                        value: _reminderEnabled,
                        onChanged: (v) => setState(() => _reminderEnabled = v),
                      ),
                      if (_reminderEnabled) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: AppSelect<int>(
                                label: 'چه زمانی یادآوری شود؟',
                                value: _daysBefore,
                                prefixIcon: Icons.notifications_none_rounded,
                                items: const [
                                  DropdownMenuItem(value: 0, child: Text('روز سررسید')),
                                  DropdownMenuItem(value: 1, child: Text('۱ روز قبل')),
                                  DropdownMenuItem(value: 2, child: Text('۲ روز قبل')),
                                  DropdownMenuItem(value: 3, child: Text('۳ روز قبل')),
                                  DropdownMenuItem(value: 5, child: Text('۵ روز قبل')),
                                  DropdownMenuItem(value: 7, child: Text('۷ روز قبل')),
                                ],
                                onChanged: (v) => setState(() => _daysBefore = v ?? 1),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: AppSelect<int>(
                                label: 'ساعت',
                                value: _hour,
                                prefixIcon: Icons.schedule_rounded,
                                items: [
                                  for (var h = 7; h <= 22; h++)
                                    DropdownMenuItem(
                                      value: h,
                                      child: Text('${Fa.digits(h.toString().padLeft(2, '0'))}:۰۰'),
                                    ),
                                ],
                                onChanged: (v) => setState(() => _hour = v ?? 9),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: context.colors.primary.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.notifications_active_outlined, size: 18, color: context.colors.primary),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'اعلان بعدی: ${weekdayName(reminderDate)} ${faDate(reminderDate)}، ساعت $hourText',
                                  style: context.texts.bodySmall?.copyWith(color: context.colors.primary, fontWeight: FontWeight.w600, fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('فعال باشد', style: context.texts.titleSmall?.copyWith(fontSize: 14)),
                        subtitle: Text(
                          'با غیرفعال کردن، مورد و یادآورش موقتاً کنار گذاشته می‌شوند.',
                          style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                        ),
                        value: _active,
                        onChanged: (v) => setState(() => _active = v),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _noteController,
                        maxLines: 2,
                        maxLength: 250,
                        decoration: const InputDecoration(
                          labelText: 'توضیح (اختیاری)',
                          hintText: 'جزئیات بیشتر؛ در تراکنش ثبت‌شده هم می‌آید',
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
              label: Text(_isEditing ? 'ذخیرهٔ تغییرات' : 'ثبت مورد تکرارشونده'),
            ),
          ),
        ),
      ),
    );
  }
}
