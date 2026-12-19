import '../../core/utils/jalali.dart';
import '../../core/utils/persian.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';

const Object _unset = Object();

/// فیلترهای پیشرفتهٔ جستجوی تراکنش‌ها.
class TxnFilter {
  const TxnFilter({
    this.type,
    this.accountId,
    this.categoryId,
    this.from,
    this.to,
    this.minAmount,
    this.maxAmount,
    this.tag,
  });

  final String? type;
  final int? accountId;
  final int? categoryId;
  final DateTime? from;
  final DateTime? to;
  final int? minAmount;
  final int? maxAmount;
  final String? tag;

  bool get isActive => activeCount > 0;

  int get activeCount {
    var count = 0;
    if (type != null) count++;
    if (accountId != null) count++;
    if (categoryId != null) count++;
    if (from != null) count++;
    if (to != null) count++;
    if (minAmount != null) count++;
    if (maxAmount != null) count++;
    if (tag != null && tag!.isNotEmpty) count++;
    return count;
  }

  TxnFilter copyWith({
    Object? type = _unset,
    Object? accountId = _unset,
    Object? categoryId = _unset,
    Object? from = _unset,
    Object? to = _unset,
    Object? minAmount = _unset,
    Object? maxAmount = _unset,
    Object? tag = _unset,
  }) {
    return TxnFilter(
      type: identical(type, _unset) ? this.type : type as String?,
      accountId: identical(accountId, _unset) ? this.accountId : accountId as int?,
      categoryId: identical(categoryId, _unset) ? this.categoryId : categoryId as int?,
      from: identical(from, _unset) ? this.from : from as DateTime?,
      to: identical(to, _unset) ? this.to : to as DateTime?,
      minAmount: identical(minAmount, _unset) ? this.minAmount : minAmount as int?,
      maxAmount: identical(maxAmount, _unset) ? this.maxAmount : maxAmount as int?,
      tag: identical(tag, _unset) ? this.tag : tag as String?,
    );
  }
}

bool matchesFilter(Txn t, TxnFilter f) {
  if (f.type != null && t.type != f.type) return false;
  if (f.accountId != null && t.accountId != f.accountId && t.toAccountId != f.accountId) return false;
  if (f.categoryId != null && t.categoryId != f.categoryId) return false;
  final d = dateOnly(t.date);
  if (f.from != null && d.isBefore(dateOnly(f.from!))) return false;
  if (f.to != null && d.isAfter(dateOnly(f.to!))) return false;
  if (f.minAmount != null && t.amount < f.minAmount!) return false;
  if (f.maxAmount != null && t.amount > f.maxAmount!) return false;
  if (f.tag != null && f.tag!.trim().isNotEmpty) {
    final needle = Fa.normalizeText(f.tag!);
    if (!t.tags.any((tag) => Fa.normalizeText(tag).contains(needle))) return false;
  }
  return true;
}

bool matchesQuery(Txn t, AppState state, String query) {
  final q = Fa.normalizeText(query);
  if (q.isEmpty) return true;
  final category = state.categoryById(t.categoryId);
  final parent = state.categoryById(category?.parentId);
  final haystack = <String>[
    t.note ?? '',
    t.tags.join(' '),
    category?.name ?? '',
    parent?.name ?? '',
    state.accountName(t.accountId),
    if (t.toAccountId != null) state.accountName(t.toAccountId),
    t.typeLabel,
    t.amount.toString(),
    Fa.number(t.amount),
    Fa.number(t.amount).replaceAll('٬', ''),
    faDateNumeric(t.date),
  ].map(Fa.normalizeText).join(' ');
  return haystack.contains(q);
}
