import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/jalali.dart';
import '../../core/utils/persian.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_widgets.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import 'recurring_editor_screen.dart';

/// مدیریت تراکنش‌های تکرارشونده (اجاره، قسط، حقوق و…) با یادآور محلی.
class RecurringScreen extends StatelessWidget {
  const RecurringScreen({super.key, this.highlightId});

  final int? highlightId;

  Future<void> _post(BuildContext context, Recurring r) async {
    final state = context.read<AppState>();
    final today = dateOnly(DateTime.now());
    final due = dateOnly(r.nextDueDate);
    final postDate = due.isBefore(today) ? today : due;
    final account = state.accountName(r.accountId);
    final ok = await showConfirmDialog(
      context,
      title: 'ثبت «${r.title}»؟',
      message: 'یک تراکنش ${r.isIncome ? 'درآمد' : 'هزینه'} ${Fa.toman(r.amount)} در حساب «$account» با تاریخ ${faDate(postDate)} ثبت می‌شود و سررسید بعدی یک ماه جلو می‌رود.',
      confirmLabel: 'ثبت کن',
      icon: Icons.event_available_rounded,
    );
    if (!ok || !context.mounted) return;
    try {
      await state.postRecurring(r, postDate);
      if (context.mounted) showAppSnack(context, 'تراکنش ثبت شد و سررسید بعدی به‌روز شد.');
    } catch (e) {
      if (context.mounted) {
        showAppSnack(context, e is AppException ? e.message : 'ثبت تراکنش ممکن نشد.', error: true);
      }
    }
  }

  Future<void> _skip(BuildContext context, Recurring r) async {
    final state = context.read<AppState>();
    final next = _addMonths(r.nextDueDate, 1);
    final ok = await showConfirmDialog(
      context,
      title: 'رد کردن این سررسید؟',
      message: 'برای «${r.title}» در این نوبت تراکنشی ثبت نمی‌شود و سررسید بعدی ${faDate(next)} خواهد بود.',
      confirmLabel: 'رد کن',
      cancelLabel: 'انصراف',
      icon: Icons.skip_next_rounded,
    );
    if (!ok || !context.mounted) return;
    try {
      await state.skipRecurring(r);
      if (context.mounted) showAppSnack(context, 'این سررسید رد شد و سررسید بعدی تنظیم گردید.');
    } catch (e) {
      if (context.mounted) {
        showAppSnack(context, 'ذخیره نشد: ${e is AppException ? e.message : 'دوباره تلاش کنید.'}', error: true);
      }
    }
  }

  Future<void> _toggleActive(BuildContext context, Recurring r, bool value) async {
    try {
      await context.read<AppState>().saveRecurring(r.copyWith(active: value));
      if (context.mounted) {
        showAppSnack(context, value ? 'یادآور و ثبت این مورد فعال شد.' : 'این مورد موقتاً غیرفعال شد.');
      }
    } catch (e) {
      if (context.mounted) {
        showAppSnack(context, 'ذخیره نشد: ${e is AppException ? e.message : 'دوباره تلاش کنید.'}', error: true);
      }
    }
  }

  static DateTime _addMonths(DateTime date, int months) {
    final total = date.year * 12 + (date.month - 1) + months;
    final y = total ~/ 12;
    final m = total % 12 + 1;
    final last = DateTime(y, m + 1, 0).day;
    return DateTime(y, m, date.day > last ? last : date.day);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final items = [...state.recurringList];
    items.sort((a, b) {
      if (a.active != b.active) return a.active ? -1 : 1;
      return a.nextDueDate.compareTo(b.nextDueDate);
    });

    return Scaffold(
      appBar: AppBar(title: const Text('تراکنش‌های تکرارشونده'), centerTitle: true),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const RecurringEditorScreen()),
        ),
        icon: const Icon(Icons.add_rounded),
        label: const Text('مورد جدید'),
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          children: [
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: context.colors.primary.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.notifications_active_outlined, size: 19, color: context.colors.primary),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'اجاره، اقساط، حقوق و هر پرداخت ماهانه را اینجا ثبت کنید. در روز یادآور، اعلان محلی دریافت می‌کنید و با یک لمس تراکنش را ثبت می‌کنید.',
                      style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5, height: 1.7),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (items.isEmpty)
              Card(
                child: EmptyState(
                  icon: Icons.event_repeat_rounded,
                  title: 'هنوز مورد تکرارشونده‌ای ندارید',
                  message: 'مثلاً اجارهٔ خانه در پنجم هر ماه یا حقوق در پایان ماه را ثبت کنید تا دیگر فراموش نشود.',
                  actionLabel: 'ساخت مورد تکرارشونده',
                  onAction: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const RecurringEditorScreen()),
                  ),
                ),
              )
            else
              for (final r in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _RecurringCard(
                    recurring: r,
                    highlighted: r.id == highlightId,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => RecurringEditorScreen(existing: r)),
                    ),
                    onPost: () => _post(context, r),
                    onSkip: () => _skip(context, r),
                    onToggle: (v) => _toggleActive(context, r, v),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _RecurringCard extends StatelessWidget {
  const _RecurringCard({
    required this.recurring,
    required this.highlighted,
    required this.onTap,
    required this.onPost,
    required this.onSkip,
    required this.onToggle,
  });

  final Recurring recurring;
  final bool highlighted;
  final VoidCallback onTap;
  final VoidCallback onPost;
  final VoidCallback onSkip;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final color = recurring.isIncome ? AppColors.income : AppColors.expense;
    final today = dateOnly(DateTime.now());
    final due = dateOnly(recurring.nextDueDate);
    final overdue = recurring.active && due.isBefore(today);
    final category = state.categoryById(recurring.categoryId);

    String reminderText;
    if (!recurring.reminderEnabled) {
      reminderText = 'یادآور خاموش است';
    } else {
      final days = recurring.reminderDaysBefore;
      reminderText = days == 0
          ? 'یادآور در روز سررسید، ساعت ${Fa.digits(recurring.reminderHour.toString().padLeft(2, '0'))}:۰۰'
          : 'یادآور ${Fa.digits(days)} روز قبل، ساعت ${Fa.digits(recurring.reminderHour.toString().padLeft(2, '0'))}:۰۰';
    }

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
          color: highlighted ? context.colors.primary : context.softBorder.withValues(alpha: 0.7),
          width: highlighted ? 1.6 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            children: [
              Row(
                children: [
                  CategoryAvatar(
                    icon: category?.icon ?? (recurring.isIncome ? 'salary' : 'debt'),
                    color: category?.color ?? color.toARGB32(),
                    size: 44,
                    iconSize: 22,
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                recurring.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.texts.titleSmall?.copyWith(color: recurring.active ? null : context.secondaryText, fontSize: 14.5),
                              ),
                            ),
                            const SizedBox(width: 6),
                            AppPill(label: recurring.typeLabel, color: color),
                            if (!recurring.active) ...[
                              const SizedBox(width: 5),
                              const AppPill(label: 'غیرفعال', color: Color(0xFF78909C)),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'سررسید بعدی: ${faDate(due, weekday: true)}',
                          style: context.texts.bodySmall?.copyWith(
                            color: overdue ? AppColors.danger : context.secondaryText,
                            fontSize: 11.5,
                            fontWeight: overdue ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${recurring.isIncome ? '+' : '−'} ${Fa.number(recurring.amount)}',
                        style: context.texts.titleSmall?.copyWith(color: color, fontWeight: FontWeight.w800, fontSize: 14.5),
                      ),
                      const SizedBox(height: 2),
                      Text('تومان', style: context.texts.labelSmall?.copyWith(color: context.secondaryText, fontSize: 10.5)),
                    ],
                  ),
                  Transform.scale(
                    scale: 0.82,
                    child: Switch(value: recurring.active, onChanged: onToggle),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.notifications_none_rounded, size: 15, color: context.secondaryText),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      reminderText,
                      style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                    ),
                  ),
                  if (overdue) const AppPill(label: 'سررسید گذشته', color: AppColors.danger),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: recurring.active ? onSkip : null,
                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42), padding: const EdgeInsets.symmetric(horizontal: 8)),
                      icon: const Icon(Icons.skip_next_rounded, size: 18),
                      label: const Text('رد کردن', style: TextStyle(fontSize: 13)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: recurring.active ? onPost : null,
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
                      icon: const Icon(Icons.event_available_rounded, size: 18),
                      label: const Text('ثبت شد', style: TextStyle(fontSize: 13.5)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
