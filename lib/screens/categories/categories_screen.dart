import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/app_widgets.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import 'category_editor_screen.dart';

/// مدیریت دسته‌بندی‌های درختی درآمد و هزینه.
class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key, this.initialType = 'expense'});

  final String initialType;

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  late String _type;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType == 'income' ? 'income' : 'expense';
  }

  void _openEditor({Category? existing}) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CategoryEditorScreen(existing: existing, initialType: _type)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final roots = state.categoriesOfType(_type, rootsOnly: true);
    final allCount = state.categories.where((c) => c.type == _type && !c.archived).length;

    return Scaffold(
      appBar: AppBar(title: const Text('دسته‌بندی‌ها'), centerTitle: true),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('دستهٔ جدید'),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'expense', label: Text('هزینه‌ها (${Fa.digits(state.categoriesOfType('expense').length)})')),
                  ButtonSegment(value: 'income', label: Text('درآمدها (${Fa.digits(state.categoriesOfType('income').length)})')),
                ],
                selected: {_type},
                onSelectionChanged: (v) => setState(() => _type = v.first),
              ),
            ),
            Expanded(
              child: roots.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
                      children: [
                        Card(
                          child: EmptyState(
                            icon: Icons.category_outlined,
                            title: 'دسته‌ای وجود ندارد',
                            message: 'یک دستهٔ جدید برای ${_type == 'income' ? 'درآمدها' : 'هزینه‌ها'} بسازید.',
                            actionLabel: 'ساخت دسته',
                            onAction: () => _openEditor(),
                          ),
                        ),
                      ],
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 110),
                      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
                          child: Text(
                            '${Fa.digits(allCount)} دسته • با لمس هر دسته آن را ویرایش کنید. دسته‌های فرعی زیر دستهٔ اصلی نمایش داده می‌شوند و در بودجه و گزارش‌ها با آن جمع می‌شوند.',
                            style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5, height: 1.7),
                          ),
                        ),
                        for (final root in roots)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _CategoryGroup(
                              root: root,
                              onTap: (c) => _openEditor(existing: c),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryGroup extends StatelessWidget {
  const _CategoryGroup({required this.root, required this.onTap});

  final Category root;
  final ValueChanged<Category> onTap;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final children = state.childrenOf(root.id!);
    final rootTxnCount = state.transactions.where((t) => t.categoryId == root.id).length;

    return Card(
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: () => onTap(root),
            child: Padding(
              padding: const EdgeInsets.all(13),
              child: Row(
                children: [
                  CategoryAvatar(icon: root.icon, color: root.color, size: 44, iconSize: 22),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(root.name, style: context.texts.titleSmall?.copyWith(fontSize: 14.5)),
                        const SizedBox(height: 2),
                        Text(
                          children.isEmpty
                              ? '${Fa.digits(rootTxnCount)} تراکنش • بدون زیرمجموعه'
                              : '${Fa.digits(children.length)} زیرمجموعه',
                          style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  if (children.isNotEmpty)
                    AppPill(label: '${Fa.digits(children.length)} زیرشاخه', color: Color(root.color)),
                  const SizedBox(width: 4),
                  Icon(Icons.edit_outlined, size: 18, color: context.secondaryText),
                ],
              ),
            ),
          ),
          if (children.isNotEmpty) ...[
            Divider(height: 1, indent: 16, endIndent: 16, color: context.softBorder.withValues(alpha: 0.6)),
            for (final child in children)
              InkWell(
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(22)),
                onTap: () => onTap(child),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(13, 9, 13, 9),
                  child: Row(
                    children: [
                      const SizedBox(width: 26),
                      CategoryAvatar(icon: child.icon, color: child.color, size: 34, iconSize: 17),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(child.name, style: context.texts.bodyMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 13)),
                      ),
                      Text(
                        '${Fa.digits(state.transactions.where((t) => t.categoryId == child.id).length)} تراکنش',
                        style: context.texts.labelSmall?.copyWith(color: context.secondaryText, fontSize: 11),
                      ),
                      const SizedBox(width: 6),
                      Icon(Icons.chevron_right_rounded, size: 18, color: context.secondaryText),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
