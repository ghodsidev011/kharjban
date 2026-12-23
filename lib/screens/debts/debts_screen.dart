import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/jalali.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/app_widgets.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import 'debt_detail_screen.dart';
import 'debt_editor_screen.dart';

/// فهرست بدهی‌ها و طلب‌ها با خلاصهٔ مبلغ و وضعیت سررسید.
class DebtsScreen extends StatefulWidget {
  const DebtsScreen({super.key});

  @override
  State<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends State<DebtsScreen> {
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final all = [...state.debts];
    all.sort((a, b) {
      final ar = state.debtRemaining(a) <= 0 ? 1 : 0;
      final br = state.debtRemaining(b) <= 0 ? 1 : 0;
      if (ar != br) return ar.compareTo(br);
      return a.dueDate.compareTo(b.dueDate);
    });
    final debts = all.where((d) {
      if (_filter == 'payable') return !d.isReceivable;
      if (_filter == 'receivable') return d.isReceivable;
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('بدهی‌ها و طلب‌ها'), centerTitle: true),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const DebtEditorScreen()),
        ),
        icon: const Icon(Icons.add_rounded),
        label: const Text('مورد جدید'),
      ),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => context.read<AppState>().refreshSilently(),
          child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          children: [
            Row(
              children: [
                Expanded(
                  child: _SummaryTile(
                    label: 'طلب‌های من',
                    amount: state.totalReceivableOutstanding,
                    icon: Icons.south_west_rounded,
                    color: AppColors.income,
                    caption: 'وصول‌نشده',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SummaryTile(
                    label: 'بدهی‌های من',
                    amount: state.totalPayableOutstanding,
                    icon: Icons.north_east_rounded,
                    color: AppColors.expense,
                    caption: 'پرداخت‌نشده',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'all', label: Text('همه')),
                ButtonSegment(value: 'receivable', label: Text('طلب‌ها')),
                ButtonSegment(value: 'payable', label: Text('بدهی‌ها')),
              ],
              selected: {_filter},
              onSelectionChanged: (v) => setState(() => _filter = v.first),
            ),
            const SizedBox(height: 14),
            if (debts.isEmpty)
              Card(
                child: EmptyState(
                  icon: Icons.handshake_outlined,
                  title: _filter == 'all' ? 'بدهی یا طلبی ثبت نشده' : 'موردی در این دسته نیست',
                  message: 'بدهی‌ها، طلب‌ها و اقساط را اینجا ثبت کنید تا سررسید و باقی‌ماندهٔ هر کدام را دقیق پیگیری کنید.',
                  actionLabel: _filter == 'all' ? 'ثبت بدهی یا طلب' : null,
                  onAction: _filter == 'all'
                      ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DebtEditorScreen()))
                      : null,
                ),
              )
            else
              for (final debt in debts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _DebtCard(debt: debt),
                ),
          ],
          ),
        ),
      ),
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.label,
    required this.amount,
    required this.icon,
    required this.color,
    required this.caption,
  });

  final String label;
  final int amount;
  final IconData icon;
  final Color color;
  final String caption;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: context.isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(11)),
                child: Icon(icon, color: color, size: 18),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(label, style: context.texts.labelLarge?.copyWith(fontSize: 12.5)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              '${Fa.number(amount)} تومان',
              style: context.texts.titleSmall?.copyWith(color: color, fontWeight: FontWeight.w800, fontSize: 14.5),
            ),
          ),
          const SizedBox(height: 2),
          Text(caption, style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11)),
        ],
      ),
    );
  }
}

class _DebtCard extends StatelessWidget {
  const _DebtCard({required this.debt});

  final Debt debt;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final color = debt.isReceivable ? AppColors.income : AppColors.expense;
    final paid = state.debtPaid(debt.id!);
    final total = state.debtTotal(debt);
    final entriesCount = state.entriesForDebt(debt.id!).length;
    final remaining = state.debtRemaining(debt);
    final ratio = state.debtProgress(debt);
    final settled = remaining <= 0;
    final overdue = !settled && dateOnly(debt.dueDate).isBefore(dateOnly(DateTime.now()));

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => DebtDetailScreen(debtId: debt.id!)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      debt.isReceivable ? Icons.south_west_rounded : Icons.north_east_rounded,
                      color: color,
                      size: 22,
                    ),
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
                                debt.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.texts.titleSmall?.copyWith(fontSize: 14.5),
                              ),
                            ),
                            const SizedBox(width: 6),
                            AppPill(
                              label: debt.typeLabel,
                              color: color,
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          [
                            if (debt.counterparty != null && debt.counterparty!.trim().isNotEmpty) debt.counterparty!.trim(),
                            if (entriesCount > 0) '${Fa.digits(entriesCount)} ثبت',
                            'سررسید ${faDate(debt.dueDate, year: false)}',
                          ].join(' • '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        settled ? 'تسویه شد' : '${Fa.number(remaining)} تومان',
                        style: context.texts.titleSmall?.copyWith(
                          color: settled ? AppColors.income : context.colors.onSurface,
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        settled ? 'پایان‌یافته' : 'باقی‌مانده',
                        style: context.texts.labelSmall?.copyWith(color: context.secondaryText, fontSize: 10.5),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              AnimatedProgressBar(value: ratio, color: settled ? AppColors.income : color, height: 7),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    settled
                        ? 'همهٔ ${Fa.number(total)} تومان پرداخت/دریافت شد'
                        : 'پرداخت‌شده: ${Fa.number(paid)} از ${Fa.number(total)} تومان',
                    style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11),
                  ),
                  const Spacer(),
                  if (overdue)
                    const AppPill(label: 'سررسید گذشته', color: AppColors.danger, icon: Icons.schedule_rounded)
                  else if (!settled)
                    Text(
                      Fa.percent(ratio * 100),
                      style: context.texts.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w700),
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
