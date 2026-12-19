import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/models.dart';
import '../../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/category_icons.dart';
import '../utils/jalali.dart';
import '../utils/persian.dart';
import 'app_widgets.dart';
import 'jalali_date_picker.dart';

class CategoryPickResult {
  const CategoryPickResult(this.id);
  final int? id;
}

/// انتخاب دسته از میان دسته‌های درختی هم‌نوع (با گزینهٔ بدون دسته).
Future<CategoryPickResult?> showCategoryPicker(
  BuildContext context, {
  required String type,
  int? selectedId,
  bool allowNone = true,
}) {
  return showModalBottomSheet<CategoryPickResult>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => _CategoryPickerSheet(type: type, selectedId: selectedId, allowNone: allowNone),
  );
}

class _CategoryPickerSheet extends StatefulWidget {
  const _CategoryPickerSheet({required this.type, this.selectedId, required this.allowNone});

  final String type;
  final int? selectedId;
  final bool allowNone;

  @override
  State<_CategoryPickerSheet> createState() => _CategoryPickerSheetState();
}

class _CategoryPickerSheetState extends State<_CategoryPickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final query = Fa.normalizeText(_query);
    final roots = state.categoriesOfType(widget.type, rootsOnly: true);
    final filtered = <Widget>[];

    bool matches(String text) => query.isEmpty || Fa.normalizeText(text).contains(query);

    for (final root in roots) {
      final children = state.childrenOf(root.id!);
      final rootMatches = matches(root.name);
      final matchingChildren = children.where((c) => rootMatches || matches(c.name)).toList();
      if (!rootMatches && matchingChildren.isEmpty) continue;

      filtered.add(_CategoryOption(
        category: root,
        selected: widget.selectedId == root.id,
        indent: 0,
        onTap: () => Navigator.pop(context, CategoryPickResult(root.id)),
      ));
      for (final child in matchingChildren) {
        filtered.add(_CategoryOption(
          category: child,
          selected: widget.selectedId == child.id,
          indent: 1,
          onTap: () => Navigator.pop(context, CategoryPickResult(child.id)),
        ));
      }
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.72),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Row(
                  children: [
                    Text('انتخاب دسته', style: context.texts.titleMedium?.copyWith(fontSize: 17)),
                    const Spacer(),
                    Text(
                      widget.type == 'income' ? 'دسته‌های درآمد' : 'دسته‌های هزینه',
                      style: context.texts.bodySmall?.copyWith(color: context.secondaryText),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    hintText: 'جستجوی دسته…',
                    prefixIcon: Icon(Icons.search_rounded),
                    isDense: true,
                  ),
                ),
              ),
              Flexible(
                child: filtered.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(28),
                        child: Text(
                          'دسته‌ای پیدا نشد. می‌توانید از بخش «دسته‌بندی‌ها» دستهٔ جدید بسازید.',
                          textAlign: TextAlign.center,
                          style: context.texts.bodySmall?.copyWith(color: context.secondaryText),
                        ),
                      )
                    : ListView(
                        shrinkWrap: true,
                        padding: const EdgeInsets.fromLTRB(10, 0, 10, 16),
                        children: [
                          if (widget.allowNone && query.isEmpty)
                            ListTile(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              leading: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: context.chipColor,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(Icons.remove_circle_outline_rounded, color: context.secondaryText, size: 20),
                              ),
                              title: const Text('بدون دسته'),
                              trailing: widget.selectedId == null
                                  ? Icon(Icons.check_circle_rounded, color: context.colors.primary)
                                  : null,
                              onTap: () => Navigator.pop(context, const CategoryPickResult(null)),
                            ),
                          ...filtered,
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

class _CategoryOption extends StatelessWidget {
  const _CategoryOption({required this.category, required this.selected, required this.indent, required this.onTap});

  final Category category;
  final bool selected;
  final int indent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(right: indent * 26.0, left: 0),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        dense: indent > 0,
        leading: CategoryAvatar(
          icon: category.icon,
          color: category.color,
          size: indent > 0 ? 34 : 40,
          iconSize: indent > 0 ? 17 : 20,
        ),
        title: Text(
          category.name,
          style: indent > 0
              ? context.texts.bodyMedium
              : context.texts.titleSmall?.copyWith(fontSize: 14),
        ),
        trailing: selected ? Icon(Icons.check_circle_rounded, color: context.colors.primary) : null,
        onTap: onTap,
      ),
    );
  }
}

/// فیلد انتخاب دسته با ظاهر هماهنگ با سایر ورودی‌ها.
class CategorySelector extends StatelessWidget {
  const CategorySelector({
    super.key,
    required this.type,
    required this.selectedId,
    required this.onChanged,
    this.label = 'دسته‌بندی',
    this.allowNone = true,
  });

  final String type;
  final int? selectedId;
  final ValueChanged<int?> onChanged;
  final String label;
  final bool allowNone;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final category = state.categoryById(selectedId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(label),
        Material(
          color: context.isDark ? const Color(0xFF1A2825) : const Color(0xFFF3F6F4),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () async {
              final res = await showCategoryPicker(
                context,
                type: type,
                selectedId: selectedId,
                allowNone: allowNone,
              );
              if (res != null) onChanged(res.id);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: context.softBorder.withValues(alpha: 0.6)),
              ),
              child: Row(
                children: [
                  if (category != null) ...[
                    CategoryAvatar(icon: category.icon, color: category.color, size: 34, iconSize: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        state.categoryPath(category),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.texts.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ] else ...[
                    Icon(Icons.category_outlined, color: context.secondaryText, size: 21),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        allowNone ? 'بدون دسته' : 'انتخاب دسته',
                        style: context.texts.bodyMedium?.copyWith(color: context.secondaryText),
                      ),
                    ),
                  ],
                  Icon(Icons.expand_more_rounded, color: context.secondaryText),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// انتخاب رنگ از پالت اپ.
class ColorPicker extends StatelessWidget {
  const ColorPicker({super.key, required this.selected, required this.onChanged});

  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final color in kPaletteColors)
          Semantics(
            button: true,
            selected: color == selected,
            label: 'رنگ',
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => onChanged(color),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: Color(color),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: color == selected ? context.colors.onSurface : Colors.transparent,
                    width: 2.5,
                  ),
                  boxShadow: color == selected
                      ? [BoxShadow(color: Color(color).withValues(alpha: 0.35), blurRadius: 8, offset: const Offset(0, 2))]
                      : null,
                ),
                child: color == selected
                    ? const Icon(Icons.check_rounded, color: Colors.white, size: 20)
                    : null,
              ),
            ),
          ),
      ],
    );
  }
}

/// انتخاب آیکون از مجموعهٔ آیکون‌های اپ.
class IconPicker extends StatelessWidget {
  const IconPicker({
    super.key,
    required this.icons,
    required this.selected,
    required this.onChanged,
    required this.color,
  });

  final List<String> icons;
  final String selected;
  final ValueChanged<String> onChanged;
  final int color;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final key in icons)
          InkWell(
            borderRadius: BorderRadius.circular(13),
            onTap: () => onChanged(key),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: key == selected ? Color(color) : context.chipColor,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                appIcon(key),
                size: 22,
                color: key == selected ? Colors.white : context.colors.onSurface.withValues(alpha: 0.75),
              ),
            ),
          ),
      ],
    );
  }
}

/// فیلد تاریخ شمسی؛ با لمس، انتخابگر باز می‌شود.
class JalaliDateField extends StatelessWidget {
  const JalaliDateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.firstDate,
    this.lastDate,
    this.icon = Icons.calendar_month_rounded,
    this.optionalHint,
  });

  final String label;
  final DateTime value;
  final ValueChanged<DateTime> onChanged;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final IconData icon;
  final String? optionalHint;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(label, optional: optionalHint != null),
        Material(
          color: context.isDark ? const Color(0xFF1A2825) : const Color(0xFFF3F6F4),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () async {
              final picked = await showJalaliDatePicker(
                context,
                initial: value,
                firstDate: firstDate,
                lastDate: lastDate,
                title: label,
              );
              if (picked != null) onChanged(picked);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: context.softBorder.withValues(alpha: 0.6)),
              ),
              child: Row(
                children: [
                  Icon(icon, color: context.secondaryText, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      faDate(value, weekday: true),
                      style: context.texts.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (optionalHint != null)
                    Text(optionalHint!, style: context.texts.labelSmall?.copyWith(color: context.secondaryText)),
                  const SizedBox(width: 6),
                  Icon(Icons.edit_calendar_rounded, color: context.secondaryText, size: 18),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

