import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/jalali.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/txn_tile.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import 'transaction_detail_screen.dart';
import 'transaction_filter.dart';
import 'transaction_filter_sheet.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  TxnFilter _filter = const TxnFilter();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openFilters() async {
    final result = await showModalBottomSheet<TxnFilter>(
      context: context,
      isScrollControlled: true,
      builder: (_) => TransactionFilterSheet(initial: _filter, state: context.read<AppState>()),
    );
    if (result != null && mounted) setState(() => _filter = result);
  }

  void _clearAll() {
    _searchController.clear();
    setState(() {
      _query = '';
      _filter = const TxnFilter();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final all = state.transactions;
    final filtered = all
        .where((t) => matchesFilter(t, _filter) && matchesQuery(t, state, _query))
        .toList();

    final groups = <DateTime, List<Txn>>{};
    for (final t in filtered) {
      groups.putIfAbsent(dateOnly(t.date), () => []).add(t);
    }

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
            child: Row(
              children: [
                Text('تراکنش‌ها', style: context.texts.titleLarge?.copyWith(fontSize: 22)),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: context.colors.primary.withValues(alpha: 0.11),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${Fa.digits(filtered.length)} مورد',
                    style: context.texts.labelSmall?.copyWith(
                      color: context.colors.primary,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                    ),
                  ),
                ),
                const Spacer(),
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    IconButton(
                      tooltip: 'فیلتر پیشرفته',
                      onPressed: _openFilters,
                      icon: const Icon(Icons.tune_rounded),
                      style: IconButton.styleFrom(
                        backgroundColor: _filter.isActive ? context.colors.primary.withValues(alpha: 0.12) : null,
                        foregroundColor: _filter.isActive ? context.colors.primary : null,
                      ),
                    ),
                    if (_filter.isActive)
                      Positioned(
                        left: 4,
                        top: 2,
                        child: Container(
                          width: 18,
                          height: 18,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(color: AppColors.expense, shape: BoxShape.circle),
                          child: Text(
                            Fa.digits(_filter.activeCount),
                            style: const TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              height: 1.1,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: (v) => setState(() => _query = v),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'جستجو در یادداشت، برچسب، دسته، حساب و مبلغ…',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: (_query.isNotEmpty)
                    ? IconButton(
                        tooltip: 'پاک کردن جستجو',
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(Icons.close_rounded),
                      )
                    : null,
                isDense: true,
              ),
            ),
          ),
          if (_filter.isActive)
            SizedBox(
              height: 42,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final chip in _summaries(state)) ...[
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: InputChip(
                        label: Text(chip.label, style: context.texts.labelSmall?.copyWith(fontSize: 11.5)),
                        onDeleted: () => setState(() => _filter = chip.onRemove(_filter)),
                        deleteIcon: const Icon(Icons.close_rounded, size: 15),
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ],
                  TextButton(
                    onPressed: () => setState(() => _filter = const TxnFilter()),
                    child: const Text('پاک‌کردن فیلترها', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
          Expanded(
            child: all.isEmpty
                ? ListView(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 130),
                    children: [
                      Card(
                        child: EmptyState(
                          icon: Icons.receipt_long_rounded,
                          title: 'دفتر تراکنش‌ها خالی است',
                          message: 'با دکمهٔ «ثبت تراکنش» اولین درآمد، هزینه یا انتقال را ثبت کنید. همه‌چیز روی همین گوشی می‌ماند.',
                        ),
                      ),
                    ],
                  )
                : filtered.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 130),
                        children: [
                          Card(
                            child: EmptyState(
                              icon: Icons.search_off_rounded,
                              title: 'نتیجه‌ای پیدا نشد',
                              message: 'عبارت جستجو یا فیلترها را تغییر دهید.',
                              actionLabel: 'پاک‌کردن جستجو و فیلترها',
                              onAction: _clearAll,
                            ),
                          ),
                        ],
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(16, 2, 16, 130),
                        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                        children: [
                          for (final entry in groups.entries) ...[
                            _dayHeader(context, entry.key, entry.value),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                child: Column(
                                  children: [
                                    for (var i = 0; i < entry.value.length; i++) ...[
                                      if (i > 0)
                                        Divider(
                                          height: 1,
                                          indent: 58,
                                          color: context.softBorder.withValues(alpha: 0.5),
                                        ),
                                      TxnTile(
                                        txn: entry.value[i],
                                        onTap: () => Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) => TransactionDetailScreen(txnId: entry.value[i].id!),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _dayHeader(BuildContext context, DateTime day, List<Txn> txns) {
    var net = 0;
    for (final t in txns) {
      if (t.isIncome) net += t.amount;
      if (t.isExpense) net -= t.amount;
    }
    final j = JalaliDate.fromDateTime(day);
    final label = relativeDateLabel(day);
    final showRelative = label == 'امروز' || label == 'دیروز' || label == 'فردا';
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 16, 6, 8),
      child: Row(
        children: [
          Text(
            showRelative ? label : weekdayName(day),
            style: context.texts.titleSmall?.copyWith(fontSize: 13.5),
          ),
          const SizedBox(width: 7),
          Text(
            showRelative
                ? faDate(day, weekday: true)
                : '${faDigits(j.day.toString())} ${j.monthName} ${faDigits(j.year.toString())}',
            style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
          ),
          const Spacer(),
          if (net != 0)
            Text(
              'خالص ${net > 0 ? '+' : '−'} ${Fa.number(net.abs())}',
              style: context.texts.labelSmall?.copyWith(
                color: net > 0 ? AppColors.income : AppColors.expense,
                fontWeight: FontWeight.w700,
                fontSize: 11.5,
              ),
            ),
        ],
      ),
    );
  }

  List<_FilterChipData> _summaries(AppState state) {
    final f = _filter;
    final result = <_FilterChipData>[];
    if (f.type != null) {
      result.add(_FilterChipData('نوع: ${Txn.typeLabels[f.type]}', (f) => f.copyWith(type: null)));
    }
    if (f.accountId != null) {
      result.add(_FilterChipData('حساب: ${state.accountName(f.accountId)}', (f) => f.copyWith(accountId: null)));
    }
    if (f.categoryId != null) {
      result.add(_FilterChipData('دسته: ${state.categoryById(f.categoryId)?.name ?? '—'}', (f) => f.copyWith(categoryId: null)));
    }
    if (f.from != null) {
      result.add(_FilterChipData('از ${faDate(f.from!, year: false)}', (f) => f.copyWith(from: null)));
    }
    if (f.to != null) {
      result.add(_FilterChipData('تا ${faDate(f.to!, year: false)}', (f) => f.copyWith(to: null)));
    }
    if (f.minAmount != null) {
      result.add(_FilterChipData('حداقل ${Fa.number(f.minAmount!)} تومان', (f) => f.copyWith(minAmount: null)));
    }
    if (f.maxAmount != null) {
      result.add(_FilterChipData('حداکثر ${Fa.number(f.maxAmount!)} تومان', (f) => f.copyWith(maxAmount: null)));
    }
    if (f.tag != null && f.tag!.isNotEmpty) {
      result.add(_FilterChipData('برچسب: ${f.tag}', (f) => f.copyWith(tag: null)));
    }
    return result;
  }
}

class _FilterChipData {
  const _FilterChipData(this.label, this.onRemove);
  final String label;
  final TxnFilter Function(TxnFilter) onRemove;
}
