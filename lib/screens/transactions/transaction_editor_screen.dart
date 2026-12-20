import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/jalali.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/pickers.dart';
import '../../data/models.dart';
import '../../services/receipt_storage.dart';
import '../../state/app_state.dart';

/// فرم ثبت یا ویرایش تراکنش (هزینه، درآمد، انتقال) همراه عکس رسید.
class TransactionEditorScreen extends StatefulWidget {
  const TransactionEditorScreen({
    super.key,
    this.existing,
    this.initialType = 'expense',
    this.initialAccountId,
  });

  final Txn? existing;
  final String initialType;
  final int? initialAccountId;

  @override
  State<TransactionEditorScreen> createState() => _TransactionEditorScreenState();
}

class _TransactionEditorScreenState extends State<TransactionEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;
  late final TextEditingController _noteController;
  late final TextEditingController _tagsController;

  late String _type;
  int? _accountId;
  int? _toAccountId;
  int? _categoryId;
  late DateTime _date;
  String? _receiptFile;
  String? _pickedReceipt;
  bool _saved = false;
  bool _saving = false;
  String? _error;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _type = e?.type ?? widget.initialType;
    _amountController = TextEditingController(text: e == null ? '' : _group(e.amount));
    _noteController = TextEditingController(text: e?.note ?? '');
    _tagsController = TextEditingController(text: e?.tags.join('، ') ?? '');
    final state = context.read<AppState>();
    if (e != null) {
      _accountId = e.accountId;
      _toAccountId = e.toAccountId;
      _categoryId = e.categoryId;
      _date = dateOnly(e.date);
      _receiptFile = e.receiptFile;
    } else {
      _date = dateOnly(DateTime.now());
      _accountId = widget.initialAccountId ??
          (state.activeAccounts.isNotEmpty ? state.activeAccounts.first.id : null);
    }
  }

  @override
  void dispose() {
    if (!_saved && _pickedReceipt != null) {
      unawaited(ReceiptStorage.delete(_pickedReceipt!));
    }
    _amountController.dispose();
    _noteController.dispose();
    _tagsController.dispose();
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
      _error = null;
      if (type == 'transfer') {
        _categoryId = null;
        if (_toAccountId == _accountId) _toAccountId = null;
      } else {
        _toAccountId = null;
        final cat = context.read<AppState>().categoryById(_categoryId);
        if (cat != null && cat.type != type) _categoryId = null;
      }
    });
  }

  Future<void> _pickReceipt(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: source, maxWidth: 1600, imageQuality: 78);
      if (picked == null) return;
      var ext = p.extension(picked.path).toLowerCase();
      if (ext.isEmpty || ext.length > 6) ext = '.jpg';
      final name = 'receipt-${DateTime.now().millisecondsSinceEpoch}$ext';
      await ReceiptStorage.storePicked(picked.path, name);
      if (!mounted) return;
      final previousPicked = _pickedReceipt;
      setState(() {
        _pickedReceipt = name;
        _receiptFile = name;
        _error = null;
      });
      showAppSnack(context, 'عکس فقط روی همین گوشی ذخیره شد و به سرور فرستاده نمی‌شود.');
      if (previousPicked != null && previousPicked != name) {
        unawaited(ReceiptStorage.delete(previousPicked));
      }
    } catch (_) {
      if (mounted) showAppSnack(context, 'انتخاب تصویر ممکن نشد. دوباره تلاش کنید.', error: true);
    }
  }

  void _removeReceipt() {
    final current = _pickedReceipt;
    setState(() {
      _receiptFile = null;
      _pickedReceipt = null;
    });
    if (current != null) unawaited(ReceiptStorage.delete(current));
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    final state = context.read<AppState>();
    final amount = Fa.parseAmount(_amountController.text);
    String? error;
    if (!_formKey.currentState!.validate()) return;
    if (amount == null || amount <= 0) {
      error = 'مبلغ را درست وارد کنید.';
    } else if (_accountId == null) {
      error = _type == 'transfer' ? 'حساب مبدأ را انتخاب کنید.' : 'حساب را انتخاب کنید.';
    } else if (_type == 'transfer' && _toAccountId == null) {
      error = 'حساب مقصد را انتخاب کنید.';
    } else if (_type == 'transfer' && _toAccountId == _accountId) {
      error = 'حساب مبدأ و مقصد نباید یکی باشند.';
    } else if (state.accountById(_accountId) == null) {
      error = 'حساب انتخاب‌شده پیدا نشد.';
    } else if (_type != 'income') {
      final available = state.accountBalance(_accountId!, excludeTxnId: widget.existing?.id);
      if (amount > available) {
        error = 'موجودی «${state.accountName(_accountId)}» کافی نیست. '
            'موجودی فعلی: ${Fa.toman(available)}. می‌توانید موجودی اولیهٔ حساب را در بخش حساب‌ها تنظیم کنید.';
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
      final e = widget.existing;
      final txn = Txn(
        id: e?.id,
        type: _type,
        amount: amount!,
        accountId: _accountId!,
        toAccountId: _type == 'transfer' ? _toAccountId : null,
        categoryId: _type == 'transfer' ? null : _categoryId,
        date: _date,
        note: _noteController.text.trim().isEmpty ? null : _noteController.text.trim(),
        tags: Fa.parseTags(_tagsController.text),
        receiptFile: _receiptFile,
        recurringId: e?.recurringId,
        refType: e?.refType,
        refId: e?.refId,
        createdAt: e?.createdAt,
      );
      await state.saveTransaction(txn);
      _saved = true;
      if (e?.receiptFile != null && e!.receiptFile != _receiptFile) {
        unawaited(ReceiptStorage.delete(e.receiptFile!));
      }
      if (!mounted) return;
      showAppSnack(context, _isEditing ? 'تراکنش ویرایش شد.' : 'تراکنش با موفقیت ثبت شد.');
      Navigator.pop(context, true);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = err is Exception ? err.toString().replaceFirst('Exception: ', '') : 'ذخیرهٔ تراکنش ممکن نشد.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final activeAccounts = state.accounts
        .where((a) => !a.archived || a.id == _accountId || a.id == _toAccountId)
        .toList();
    final amount = Fa.parseAmount(_amountController.text);
    final tags = Fa.parseTags(_tagsController.text);
    final title = _isEditing ? 'ویرایش تراکنش' : 'ثبت تراکنش';

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        centerTitle: true,
      ),
      body: SafeArea(
        bottom: false,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'expense', label: Text('هزینه'), icon: Icon(Icons.north_east_rounded, size: 18)),
                    ButtonSegment(value: 'income', label: Text('درآمد'), icon: Icon(Icons.south_west_rounded, size: 18)),
                    ButtonSegment(value: 'transfer', label: Text('انتقال'), icon: Icon(Icons.swap_horiz_rounded, size: 18)),
                  ],
                  selected: {_type},
                  onSelectionChanged: (values) => _setType(values.first),
                ),
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: _amountController,
                          autofocus: !_isEditing,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          inputFormatters: const [AmountInputFormatter()],
                          textAlign: TextAlign.right,
                          style: context.texts.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            fontSize: 26,
                            color: _type == 'income'
                                ? AppColors.income
                                : _type == 'expense'
                                    ? AppColors.expense
                                    : context.colors.primary,
                          ),
                          onChanged: (_) => setState(() => _error = null),
                          validator: (v) {
                            final value = Fa.parseAmount(v ?? '');
                            if (value == null || value <= 0) return 'مبلغ را وارد کنید (بیشتر از صفر).';
                            return null;
                          },
                          decoration: InputDecoration(
                            labelText: 'مبلغ',
                            hintText: '0',
                            suffixText: 'تومان',
                            suffixStyle: context.texts.bodyMedium?.copyWith(color: context.secondaryText),
                          ),
                        ),
                        if (amount != null && amount > 0)
                          Padding(
                            padding: const EdgeInsets.only(top: 8, right: 4),
                            child: Text(
                              'معادل ${Fa.toman(amount)}',
                              style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                            ),
                          ),
                        const SizedBox(height: 16),
                        AppSelect<int>(
                          label: _type == 'transfer' ? 'از حساب (مبدأ)' : 'حساب',
                          value: _accountId,
                          prefixIcon: Icons.account_balance_wallet_outlined,
                          helper: _accountId == null
                              ? null
                              : 'موجودی قابل استفاده: ${Fa.toman(state.accountBalance(_accountId!, excludeTxnId: widget.existing?.id))}',
                          items: [
                            for (final a in activeAccounts)
                              DropdownMenuItem(
                                value: a.id,
                                child: Text(a.archived ? '${a.name} (بایگانی)' : a.name),
                              ),
                          ],
                          onChanged: (value) => setState(() {
                            _accountId = value;
                            if (_toAccountId == value) _toAccountId = null;
                            _error = null;
                          }),
                        ),
                        if (_type == 'transfer') ...[
                          const SizedBox(height: 14),
                          AppSelect<int>(
                            label: 'به حساب (مقصد)',
                            value: _toAccountId,
                            prefixIcon: Icons.move_to_inbox_outlined,
                            hint: 'انتخاب حساب مقصد',
                            items: [
                              for (final a in activeAccounts.where((a) => a.id != _accountId))
                                DropdownMenuItem(value: a.id, child: Text(a.name)),
                            ],
                            onChanged: (value) => setState(() {
                              _toAccountId = value;
                              _error = null;
                            }),
                          ),
                        ] else ...[
                          const SizedBox(height: 14),
                          CategorySelector(
                            type: _type,
                            selectedId: _categoryId,
                            onChanged: (value) => setState(() => _categoryId = value),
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
                        JalaliDateField(
                          label: 'تاریخ',
                          value: _date,
                          onChanged: (value) => setState(() => _date = value),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _noteController,
                          maxLines: 2,
                          maxLength: 300,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'یادداشت',
                            hintText: 'مثلاً خرید هفتگی سوپرمارکت',
                            prefixIcon: Icon(Icons.notes_rounded),
                            counterText: '',
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _tagsController,
                          textInputAction: TextInputAction.done,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'برچسب‌ها',
                            hintText: 'با ویرگول جدا کنید؛ مثلاً سفر، خانواده',
                            prefixIcon: Icon(Icons.label_outline_rounded),
                          ),
                        ),
                        if (tags.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final t in tags)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: context.colors.primary.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      '#$t',
                                      style: context.texts.labelSmall?.copyWith(
                                        color: context.colors.primary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                              ],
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
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.receipt_long_outlined, size: 19, color: context.secondaryText),
                            const SizedBox(width: 8),
                            Text('عکس رسید', style: context.texts.titleSmall?.copyWith(fontSize: 14)),
                            const Spacer(),
                            Text('اختیاری', style: context.texts.labelSmall?.copyWith(color: context.secondaryText)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'عکس رسید فقط روی همین گوشی ذخیره می‌شود و به سرور فرستاده نمی‌شود.',
                          style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5, height: 1.6),
                        ),
                        const SizedBox(height: 12),
                        if (_receiptFile != null) _receiptPreview(context),
                        if (_receiptFile != null) const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _saving ? null : () => _pickReceipt(ImageSource.gallery),
                                icon: const Icon(Icons.photo_library_outlined, size: 19),
                                label: const Text('گالری'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _saving ? null : () => _pickReceipt(ImageSource.camera),
                                icon: const Icon(Icons.photo_camera_outlined, size: 19),
                                label: const Text('دوربین'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                if (_error != null)
                  Container(
                    margin: const EdgeInsets.only(top: 14),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.danger.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.danger.withValues(alpha: 0.25)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.error_outline_rounded, color: AppColors.danger, size: 19),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _error!,
                            style: context.texts.bodySmall?.copyWith(color: AppColors.danger, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 8),
                Text(
                  'اطلاعات این تراکنش فقط روی همین گوشی ذخیره می‌شود.',
                  textAlign: TextAlign.center,
                  style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11),
                ),
              ],
            ),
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
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                    )
                  : const Icon(Icons.check_rounded),
              label: Text(_isEditing ? 'ذخیرهٔ تغییرات' : 'ثبت تراکنش'),
            ),
          ),
        ),
      ),
    );
  }

  Widget _receiptPreview(BuildContext context) {
    return FutureBuilder<File?>(
      future: ReceiptStorage.fileFor(_receiptFile),
      builder: (context, snapshot) {
        final file = snapshot.data;
        if (file == null) {
          return Container(
            height: 72,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: context.chipColor,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              snapshot.connectionState == ConnectionState.waiting ? 'در حال بارگذاری تصویر…' : 'تصویر رسید در دسترس نیست.',
              style: context.texts.bodySmall?.copyWith(color: context.secondaryText),
            ),
          );
        }
        return Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.file(
                file,
                width: double.infinity,
                height: 170,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  height: 80,
                  alignment: Alignment.center,
                  color: context.chipColor,
                  child: Text('نمایش تصویر ممکن نشد.', style: context.texts.bodySmall?.copyWith(color: context.secondaryText)),
                ),
              ),
            ),
            Positioned(
              top: 8,
              left: 8,
              child: Material(
                color: Colors.black.withValues(alpha: 0.55),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _removeReceipt,
                  child: const Padding(
                    padding: EdgeInsets.all(7),
                    child: Icon(Icons.delete_outline_rounded, color: Colors.white, size: 19),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
