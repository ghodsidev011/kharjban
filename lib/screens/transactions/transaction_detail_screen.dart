import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/jalali.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/app_widgets.dart';
import '../../services/receipt_storage.dart';
import '../../state/app_state.dart';
import 'transaction_editor_screen.dart';

class TransactionDetailScreen extends StatelessWidget {
  const TransactionDetailScreen({super.key, required this.txnId});

  final int txnId;

  Future<void> _delete(BuildContext context, dynamic txn) async {
    final ok = await showConfirmDialog(
      context,
      title: 'حذف تراکنش؟',
      message: 'این تراکنش برای همیشه حذف می‌شود و موجودی حساب‌ها به‌روز خواهد شد. این کار قابل بازگشت نیست.',
      confirmLabel: 'حذف کن',
      destructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!ok || !context.mounted) return;
    final state = context.read<AppState>();
    try {
      await state.deleteTransaction(txnId);
      if (txn.receiptFile != null) unawaited(ReceiptStorage.delete(txn.receiptFile as String));
      if (!context.mounted) return;
      Navigator.pop(context);
      showAppSnack(context, 'تراکنش حذف شد.');
    } catch (e) {
      if (context.mounted) showAppSnack(context, 'حذف تراکنش ممکن نشد.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final txn = state.txnById(txnId);
    if (txn == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('جزئیات تراکنش')),
        body: const EmptyState(
          icon: Icons.receipt_long_rounded,
          title: 'تراکنش پیدا نشد',
          message: 'ممکن است این تراکنش حذف شده باشد.',
        ),
      );
    }

    final category = state.categoryById(txn.categoryId);
    final typeColor = txn.isIncome
        ? AppColors.income
        : txn.isExpense
            ? AppColors.expense
            : context.colors.primary;
    final sign = txn.isIncome ? '+ ' : (txn.isExpense ? '− ' : '');
    final parent = state.categoryById(category?.parentId);

    return Scaffold(
      appBar: AppBar(
        title: const Text('جزئیات تراکنش'),
        centerTitle: true,
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                gradient: LinearGradient(
                  colors: [typeColor.withValues(alpha: 0.92), typeColor.withValues(alpha: 0.72)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                boxShadow: [
                  BoxShadow(
                    color: typeColor.withValues(alpha: 0.25),
                    blurRadius: 20,
                    offset: const Offset(0, 9),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Icon(
                      txn.isTransfer
                          ? Icons.swap_horiz_rounded
                          : (txn.isIncome ? Icons.south_west_rounded : Icons.north_east_rounded),
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    txn.isTransfer
                        ? 'انتقال بین حساب‌ها'
                        : (category == null ? '${txn.typeLabel} بدون دسته' : state.categoryPath(category)),
                    textAlign: TextAlign.center,
                    style: context.texts.titleMedium?.copyWith(color: Colors.white, fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '$sign${Fa.number(txn.amount)}',
                          style: context.texts.headlineMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 32,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            'تومان',
                            style: context.texts.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.85)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.calendar_month_rounded, color: Colors.white, size: 15),
                        const SizedBox(width: 5),
                        Text(
                          faDate(txn.date, weekday: true),
                          style: context.texts.labelMedium?.copyWith(color: Colors.white, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                child: Column(
                  children: [
                    InfoRow(
                      icon: Icons.swap_vert_rounded,
                      label: 'نوع',
                      value: txn.typeLabel,
                      valueColor: typeColor,
                    ),
                    if (!txn.isTransfer) ...[
                      Divider(height: 1, color: context.softBorder.withValues(alpha: 0.5)),
                      InfoRow(
                        icon: Icons.category_outlined,
                        label: 'دسته‌بندی',
                        value: category == null ? 'بدون دسته' : (parent == null ? category.name : '${parent.name} / ${category.name}'),
                      ),
                    ],
                    Divider(height: 1, color: context.softBorder.withValues(alpha: 0.5)),
                    InfoRow(
                      icon: txn.isTransfer ? Icons.logout_rounded : Icons.account_balance_wallet_outlined,
                      label: txn.isTransfer ? 'از حساب' : 'حساب',
                      value: state.accountName(txn.accountId),
                    ),
                    if (txn.isTransfer) ...[
                      Divider(height: 1, color: context.softBorder.withValues(alpha: 0.5)),
                      InfoRow(
                        icon: Icons.login_rounded,
                        label: 'به حساب',
                        value: state.accountName(txn.toAccountId),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (txn.tags.isNotEmpty) ...[
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.label_outline_rounded, size: 19, color: context.secondaryText),
                          const SizedBox(width: 8),
                          Text('برچسب‌ها', style: context.texts.titleSmall?.copyWith(fontSize: 14)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          for (final tag in txn.tags)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                              decoration: BoxDecoration(
                                color: context.colors.primary.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '#$tag',
                                style: context.texts.labelMedium?.copyWith(
                                  color: context.colors.primary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (txn.note != null && txn.note!.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.notes_rounded, size: 19, color: context.secondaryText),
                          const SizedBox(width: 8),
                          Text('یادداشت', style: context.texts.titleSmall?.copyWith(fontSize: 14)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(txn.note!, style: context.texts.bodyMedium?.copyWith(height: 1.8)),
                    ],
                  ),
                ),
              ),
            ],
            if (txn.receiptFile != null && txn.receiptFile!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.receipt_long_outlined, size: 19, color: context.secondaryText),
                          const SizedBox(width: 8),
                          Text('عکس رسید', style: context.texts.titleSmall?.copyWith(fontSize: 14)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'این عکس فقط روی همین گوشی نگهداری می‌شود و به سرور فرستاده نشده است.',
                        style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5, height: 1.6),
                      ),
                      const SizedBox(height: 10),
                      _ReceiptImage(fileName: txn.receiptFile!),
                    ],
                  ),
                ),
              ),
            ],
            if (txn.refType == 'recurring') ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: context.colors.primary.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Icon(Icons.event_repeat_rounded, color: context.colors.primary, size: 20),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'این تراکنش از یک مورد تکرارشونده ثبت شده است.',
                        style: context.texts.bodySmall?.copyWith(color: context.secondaryText),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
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
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _delete(context, txn),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: BorderSide(color: AppColors.danger.withValues(alpha: 0.4)),
                    ),
                    icon: const Icon(Icons.delete_outline_rounded, size: 20),
                    label: const Text('حذف'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => TransactionEditorScreen(existing: txn)),
                    ),
                    icon: const Icon(Icons.edit_outlined, size: 19),
                    label: const Text('ویرایش تراکنش'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReceiptImage extends StatelessWidget {
  const _ReceiptImage({required this.fileName});

  final String fileName;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<File?>(
      future: ReceiptStorage.fileFor(fileName),
      builder: (context, snapshot) {
        final file = snapshot.data;
        if (file == null) {
          return Container(
            height: 76,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: context.chipColor, borderRadius: BorderRadius.circular(14)),
            child: Text(
              snapshot.connectionState == ConnectionState.waiting ? 'در حال بارگذاری…' : 'فایل تصویر پیدا نشد.',
              style: context.texts.bodySmall?.copyWith(color: context.secondaryText),
            ),
          );
        }
        return GestureDetector(
          onTap: () => showDialog<void>(
            context: context,
            builder: (ctx) => Dialog(
              insetPadding: const EdgeInsets.all(12),
              backgroundColor: Colors.black,
              child: Stack(
                children: [
                  InteractiveViewer(
                    minScale: 1,
                    maxScale: 4,
                    child: Image.file(file, fit: BoxFit.contain),
                  ),
                  Positioned(
                    top: 6,
                    left: 6,
                    child: IconButton.filledTonal(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ),
                ],
              ),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.file(
              file,
              width: double.infinity,
              height: 210,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                height: 80,
                alignment: Alignment.center,
                color: context.chipColor,
                child: Text('نمایش تصویر ممکن نشد.', style: context.texts.bodySmall?.copyWith(color: context.secondaryText)),
              ),
            ),
          ),
        );
      },
    );
  }
}
