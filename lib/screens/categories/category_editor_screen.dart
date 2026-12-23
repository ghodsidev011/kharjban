import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/category_icons.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/pickers.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';

/// ساخت یا ویرایش دسته (اصلی یا فرعی) با آیکون و رنگ اختصاصی.
class CategoryEditorScreen extends StatefulWidget {
  const CategoryEditorScreen({super.key, this.existing, this.initialType = 'expense'});

  final Category? existing;
  final String initialType;

  @override
  State<CategoryEditorScreen> createState() => _CategoryEditorScreenState();
}

class _CategoryEditorScreenState extends State<CategoryEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;

  late String _type;
  int _parentId = 0;
  late int _color;
  late String _icon;
  bool _saving = false;
  String? _error;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameController = TextEditingController(text: e?.name ?? '');
    _type = e?.type ?? widget.initialType;
    _parentId = e?.parentId ?? 0;
    _color = e?.color ?? kPaletteColors.first;
    _icon = e?.icon ?? 'other';
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _setType(String type) {
    if (_isEditing || _type == type) return;
    setState(() {
      _type = type;
      _parentId = 0;
      _error = null;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final state = context.read<AppState>();
    final e = widget.existing;
    final maxOrder = state.categories.fold<int>(0, (m, c) => math.max(m, c.sortOrder));
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await state.saveCategory(
        Category(
          id: e?.id,
          name: _nameController.text.trim(),
          type: _type,
          parentId: _parentId == 0 ? null : _parentId,
          icon: _icon,
          color: _color,
          archived: e?.archived ?? false,
          sortOrder: e?.sortOrder ?? maxOrder + 1,
          createdAt: e?.createdAt,
        ),
      );
      if (!mounted) return;
      showAppSnack(context, _isEditing ? 'دسته ویرایش شد.' : 'دستهٔ جدید ساخته شد.');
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
      title: 'حذف دسته؟',
      message: 'دستهٔ «${e.name}» حذف می‌شود. اگر در تراکنش‌ها، بودجه‌ها یا تراکنش‌های تکرارشونده استفاده شده باشد، حذف انجام نمی‌شود.',
      confirmLabel: 'حذف کن',
      destructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!ok || !mounted) return;
    try {
      await context.read<AppState>().deleteCategory(e.id!);
      if (!mounted) return;
      Navigator.pop(context, 'deleted');
      showAppSnack(context, 'دسته حذف شد.');
    } catch (err) {
      final message = err is AppException ? 'حذف نشد: ${err.message}' : 'حذف نشد. دوباره تلاش کنید.';
      setState(() => _error = message);
      if (mounted) showAppSnack(context, message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final e = widget.existing;
    final hasChildren = e != null && e.id != null && state.categoryHasChildren(e.id!);
    final hasTransactions = e != null && state.transactions.any((t) => t.categoryId == e.id);
    final roots = state.categoriesOfType(_type, rootsOnly: true).where((c) => c.id != e?.id).toList();
    final parent = state.categoryById(_parentId == 0 ? null : _parentId);
    final previewName = _nameController.text.trim().isEmpty ? 'نام دسته' : _nameController.text.trim();
    final typeLabel = _type == 'income' ? 'درآمد' : 'هزینه';

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'ویرایش دسته' : 'دستهٔ جدید'),
        centerTitle: true,
        actions: [
          if (_isEditing)
            IconButton(
              tooltip: 'حذف دسته',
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
                          Text(previewName, style: context.texts.titleMedium?.copyWith(color: Colors.white, fontSize: 16)),
                          const SizedBox(height: 3),
                          Text(
                            parent == null ? 'دستهٔ اصلی $typeLabel' : 'زیرمجموعهٔ ${parent.name}',
                            style: context.texts.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.85), fontSize: 11.5),
                          ),
                        ],
                      ),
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
                        maxLength: 40,
                        textInputAction: TextInputAction.next,
                        onChanged: (_) => setState(() {}),
                        validator: (v) => Validators.required(v, field: 'نام دسته'),
                        decoration: const InputDecoration(
                          labelText: 'نام دسته',
                          hintText: 'مثلاً خرید مواد غذایی',
                          prefixIcon: Icon(Icons.category_outlined),
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 14),
                      const FieldLabel('نوع دسته'),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'expense', label: Text('هزینه'), icon: Icon(Icons.north_east_rounded, size: 17)),
                          ButtonSegment(value: 'income', label: Text('درآمد'), icon: Icon(Icons.south_west_rounded, size: 17)),
                        ],
                        selected: {_type},
                        onSelectionChanged: (v) => _setType(v.first),
                      ),
                      if (_isEditing) ...[
                        const SizedBox(height: 6),
                        Text(
                          'نوع دسته بعد از ساخت قابل تغییر نیست تا گزارش‌ها و بودجه‌های قبلی درست بمانند.',
                          style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5, height: 1.6),
                        ),
                      ],
                      const SizedBox(height: 16),
                      AppSelect<int>(
                        label: 'دستهٔ والد',
                        value: hasChildren ? 0 : _parentId,
                        prefixIcon: Icons.account_tree_outlined,
                        helper: hasChildren
                            ? 'این دسته زیرمجموعه دارد؛ برای تغییر والد، ابتدا زیرمجموعه‌ها را جابه‌جا کنید.'
                            : 'اگر این دسته را زیر یک دستهٔ اصلی قرار دهید، هزینه‌هایش در بودجه و گزارش‌های آن دسته هم حساب می‌شود.',
                        items: [
                          const DropdownMenuItem(value: 0, child: Text('بدون والد (دستهٔ اصلی)')),
                          for (final r in roots) DropdownMenuItem(value: r.id, child: Text(r.name)),
                        ],
                        onChanged: (v) {
                          if (hasChildren) {
                            showAppSnack(context, 'ابتدا زیرمجموعه‌های این دسته را جابه‌جا یا حذف کنید.', error: true);
                            return;
                          }
                          setState(() {
                            _parentId = v ?? 0;
                            _error = null;
                          });
                        },
                      ),
                      if (hasTransactions)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(
                            'این دسته در تراکنش‌ها استفاده شده است؛ نام، آیکون و رنگ آن در همهٔ تراکنش‌ها به‌روز می‌شود.',
                            style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5, height: 1.6),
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
                      const FieldLabel('رنگ دسته'),
                      ColorPicker(selected: _color, onChanged: (c) => setState(() => _color = c)),
                      const SizedBox(height: 18),
                      const FieldLabel('آیکون دسته'),
                      IconPicker(icons: kCategoryIcons, selected: _icon, color: _color, onChanged: (i) => setState(() => _icon = i)),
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
              label: Text(_isEditing ? 'ذخیرهٔ تغییرات' : 'ساخت دسته'),
            ),
          ),
        ),
      ),
    );
  }
}
