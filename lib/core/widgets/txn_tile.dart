import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/models.dart';
import '../../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/jalali.dart';
import '../utils/persian.dart';
import 'app_widgets.dart';

/// ردیف تراکنش با آیکون دسته، عنوان، توضیح و مبلغ رنگی.
class TxnTile extends StatelessWidget {
  const TxnTile({
    super.key,
    required this.txn,
    this.onTap,
    this.onLongPress,
    this.accountPerspectiveId,
    this.showDate = true,
    this.margin = EdgeInsets.zero,
  });

  final Txn txn;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// اگر مشخص باشد، اثر تراکنش از نگاه همین حساب نمایش داده می‌شود.
  final int? accountPerspectiveId;
  final bool showDate;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final category = state.categoryById(txn.categoryId);
    final income = AppColors.income;
    final expense = AppColors.expense;
    final primary = context.colors.primary;

    final String title;
    Color fallbackColor;
    String? subtitle;

    final fromName = state.accountName(txn.accountId);
    final toName = state.accountName(txn.toAccountId);

    if (txn.isTransfer) {
      if (accountPerspectiveId != null && accountPerspectiveId == txn.toAccountId) {
        title = 'انتقال از $fromName';
      } else {
        title = 'انتقال به $toName';
      }
      fallbackColor = primary;
      subtitle = showDate ? '${relativeDateLabel(txn.date)} • از $fromName' : 'از $fromName';
    } else if (txn.isIncome) {
      title = category?.name ?? 'درآمد بدون دسته';
      fallbackColor = income;
      subtitle = showDate ? '${relativeDateLabel(txn.date)} • $fromName' : fromName;
    } else {
      title = category?.name ?? 'هزینه بدون دسته';
      fallbackColor = expense;
      subtitle = showDate ? '${relativeDateLabel(txn.date)} • $fromName' : fromName;
    }

    final bool positiveForView;
    final bool negativeForView;
    if (accountPerspectiveId != null) {
      if (txn.isIncome) {
        positiveForView = txn.accountId == accountPerspectiveId;
        negativeForView = false;
      } else if (txn.isExpense) {
        negativeForView = txn.accountId == accountPerspectiveId;
        positiveForView = false;
      } else {
        positiveForView = txn.toAccountId == accountPerspectiveId;
        negativeForView = txn.accountId == accountPerspectiveId;
      }
    } else {
      positiveForView = txn.isIncome;
      negativeForView = txn.isExpense;
    }

    final amountColor = positiveForView
        ? income
        : negativeForView
            ? expense
            : context.colors.onSurface;
    final sign = positiveForView ? '+ ' : (negativeForView ? '− ' : '');
    final amountStyle = context.texts.titleSmall?.copyWith(
      color: amountColor,
      fontWeight: FontWeight.w700,
      fontSize: 14.5,
    );

    final hasReceipt = txn.receiptFile?.isNotEmpty ?? false;

    return Padding(
      padding: margin,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
            child: Row(
              children: [
                CategoryAvatar(
                  icon: txn.isTransfer ? 'other' : (category?.icon ?? (txn.isIncome ? 'salary' : 'debt')),
                  color: txn.isTransfer ? primary.toARGB32() : (category?.color ?? fallbackColor.toARGB32()),
                  size: 44,
                  iconSize: 21,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.texts.titleSmall?.copyWith(fontSize: 14),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                            ),
                          ),
                          if (hasReceipt) ...[
                            const SizedBox(width: 5),
                            Icon(Icons.receipt_long_rounded, size: 13, color: context.secondaryText),
                          ],
                          if (txn.tags.isNotEmpty) ...[
                            const SizedBox(width: 5),
                            Icon(Icons.label_outline_rounded, size: 13, color: context.secondaryText),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('$sign${Fa.number(txn.amount)}', style: amountStyle),
                    const SizedBox(height: 2),
                    Text(
                      'تومان',
                      style: context.texts.labelSmall?.copyWith(color: context.secondaryText, fontSize: 10.5),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
