import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/category_icons.dart';
import '../../core/utils/persian.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/pickers.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';

/// ساخت یا ویرایش حساب (نقد، کارت بانکی، پس‌انداز).
class AccountEditorScreen extends StatefulWidget {
  const AccountEditorScreen({super.key, this.existing});

  final Account? existing;

  @override
  State<AccountEditorScreen> createState() => _AccountEditorScreenState();
}

class _AccountEditorScreenState extends State<AccountEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _initialController;
  late final TextEditingController _cardController;
  late final TextEditingController _noteController;

  late String _type;
  late int _color;
  late String _icon;
  late bool _archived;
  bool _saving = false;
  String? _error;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameController = TextEditingController(text: e?.name ?? '');
    _initialController = TextEditingController(text: e == null || e.initialBalance == 0 ? '' : _group(e.initialBalance));
    _cardController = TextEditingController(text: e?.cardNumber ?? '');
    _noteController = TextEditingController(text: e?.note ?? '');
    _type = e?.type ?? 'cash';
    _color = e?.color ?? kPaletteColors.first;
    _icon = e?.icon ?? kAccountIcons.first;
    _archived = e?.archived ?? false;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _initialController.dispose();
    _cardController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  static String _group(int value) {
    final negative = value < 0;
    final s = value.abs().toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return negative ? '-$b' : b.toString();
  }

  int get _initialBalance {
    final raw = _initialController.text.trim();
    if (raw.isEmpty) return 0;
    final cleaned = raw.replaceAll(',', '').replaceAll('−', '-');
    return int.tryParse(Fa.toLatinDigits(cleaned)) ?? 0;
  }

  int _currentBalance(AppState state) {
    final e = widget.existing;
    if (e == null) return _initialBalance;
    return state.accountBalance(e.id!) - e.initialBalance + _initialBalance;
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final state = context.read<AppState>();
    if (_archived && (widget.existing == null || !widget.existing!.archived) && state.activeAccounts.length <= 1) {
      setState(() => _error = 'حداقل یک حساب فعال باید باقی بماند؛ نمی‌توان تنها حساب فعال را بایگانی کرد.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final e = widget.existing;
      final account = Account(
        id: e?.id,
        name: _nameController.text.trim(),
        type: _type,
        initialBalance: _initialBalance,
        color: _color,
        icon: _icon,
        cardNumber: _cardController.text.trim().isEmpty ? null : Fa.toLatinDigits(_cardController.text.trim()),
        note: _noteController.text.trim().isEmpty ? null : _noteController.text.trim(),
        archived: _archived,
        createdAt: e?.createdAt,
      );
      await state.saveAccount(account);
      if (!mounted) return;
      showAppSnack(context, _isEditing ? 'حساب ویرایش شد.' : 'حساب جدید ساخته شد.');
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
      title: 'حذف حساب؟',
      message: 'حساب «${e.name}» حذف می‌شود. اگر در تراکنش‌ها استفاده شده باشد، حذف انجام نمی‌شود.',
      confirmLabel: 'حذف کن',
      destructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!ok || !mounted) return;
    try {
      await context.read<AppState>().deleteAccount(e.id!);
      if (!mounted) return;
      Navigator.pop(context, 'deleted');
      showAppSnack(context, 'حساب حذف شد.');
    } catch (err) {
      final message = err is AppException ? 'حذف نشد: ${err.message}' : 'حذف نشد. دوباره تلاش کنید.';
      setState(() => _error = message);
      if (mounted) showAppSnack(context, message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final previewName = _nameController.text.trim().isEmpty ? 'نام حساب' : _nameController.text.trim();
    final currentBalance = _currentBalance(state);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'ویرایش حساب' : 'حساب جدید'),
        centerTitle: true,
        actions: [
          if (_isEditing)
            IconButton(
              tooltip: 'حذف حساب',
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
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: LinearGradient(
                    colors: [
                      Color(_color).withValues(alpha: 0.9),
                      Color(_color).withValues(alpha: 0.68),
                    ],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(17),
                      ),
                      child: Icon(appIcon(_icon), color: Colors.white, size: 26),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(previewName, style: context.texts.titleMedium?.copyWith(color: Colors.white, fontSize: 16)),
                          const SizedBox(height: 3),
                          Text(
                            '${Account.typeLabels[_type]} • موجودی کنونی',
                            style: context.texts.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.8), fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          Fa.number(currentBalance),
                          style: context.texts.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17),
                        ),
                        Text(
                          'تومان',
                          style: context.texts.labelSmall?.copyWith(color: Colors.white.withValues(alpha: 0.8), fontSize: 10.5),
                        ),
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
                        controller: _nameController,
                        textInputAction: TextInputAction.next,
                        maxLength: 40,
                        onChanged: (_) => setState(() {}),
                        validator: (v) => Validators.required(v, field: 'نام حساب'),
                        decoration: const InputDecoration(
                          labelText: 'نام حساب',
                          hintText: 'مثلاً کارت حقوق، نقد کیف پول',
                          prefixIcon: Icon(Icons.drive_file_rename_outline_rounded),
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 14),
                      const FieldLabel('نوع حساب'),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'cash', label: Text('نقد'), icon: Icon(Icons.payments_outlined, size: 17)),
                          ButtonSegment(value: 'bank', label: Text('کارت بانکی'), icon: Icon(Icons.credit_card_rounded, size: 17)),
                          ButtonSegment(value: 'savings', label: Text('پس‌انداز'), icon: Icon(Icons.savings_outlined, size: 17)),
                        ],
                        selected: {_type},
                        onSelectionChanged: (v) => setState(() {
                          _type = v.first;
                          if (_type == 'bank' && _icon == 'cash') _icon = 'card';
                          if (_type == 'savings') _icon = 'savings';
                          if (_type == 'cash' && (_icon == 'card' || _icon == 'savings')) _icon = 'cash';
                        }),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _initialController,
                        keyboardType: const TextInputType.numberWithOptions(signed: true),
                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9۰-۹٠-٩,\-]'))],
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: 'موجودی اولیه',
                          hintText: '0',
                          suffixText: 'تومان',
                          prefixIcon: const Icon(Icons.account_balance_outlined),
                          helperText: _isEditing
                              ? 'با تغییر این عدد، موجودی کنونی حساب نیز به همان اندازه تغییر می‌کند.'
                              : 'موجودی فعلی حساب قبل از ثبت تراکنش‌ها. می‌توانید صفر بگذارید.',
                          helperMaxLines: 2,
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _cardController,
                        keyboardType: TextInputType.number,
                        maxLength: 16,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(16)],
                        decoration: const InputDecoration(
                          labelText: 'شماره کارت (اختیاری)',
                          hintText: '۱۶ رقم؛ فقط ۴ رقم آخر نمایش داده می‌شود',
                          prefixIcon: Icon(Icons.credit_card_rounded),
                          counterText: '',
                        ),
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
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const FieldLabel('رنگ حساب'),
                      ColorPicker(
                        selected: _color,
                        onChanged: (c) => setState(() => _color = c),
                      ),
                      const SizedBox(height: 18),
                      const FieldLabel('آیکون حساب'),
                      IconPicker(
                        icons: kAccountIcons,
                        selected: _icon,
                        color: _color,
                        onChanged: (i) => setState(() => _icon = i),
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
                    children: [
                      TextFormField(
                        controller: _noteController,
                        maxLines: 2,
                        maxLength: 200,
                        decoration: const InputDecoration(
                          labelText: 'توضیح (اختیاری)',
                          hintText: 'مثلاً حساب اصلی خریدهای روزمره',
                          prefixIcon: Icon(Icons.notes_rounded),
                          counterText: '',
                        ),
                      ),
                      if (_isEditing) ...[
                        const SizedBox(height: 8),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text('بایگانی حساب', style: context.texts.titleSmall?.copyWith(fontSize: 14)),
                          subtitle: Text(
                            'حساب بایگانی‌شده از موجودی کل و انتخابگرها کنار گذاشته می‌شود.',
                            style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                          ),
                          value: _archived,
                          onChanged: (v) => setState(() => _archived = v),
                        ),
                      ],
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
              label: Text(_isEditing ? 'ذخیرهٔ تغییرات' : 'ساخت حساب'),
            ),
          ),
        ),
      ),
    );
  }
}
