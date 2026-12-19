import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/category_icons.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/txn_tile.dart';
import '../../state/app_state.dart';
import '../transactions/transaction_detail_screen.dart';
import '../transactions/transaction_editor_screen.dart';
import 'account_editor_screen.dart';

/// جزئیات یک حساب: موجودی، مشخصات و تراکنش‌های همان حساب.
class AccountDetailScreen extends StatelessWidget {
  const AccountDetailScreen({super.key, required this.accountId});

  final int accountId;

  String _groupCard(String raw) {
    final digits = Fa.toLatinDigits(raw).replaceAll(RegExp(r'\D'), '');
    final b = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && i % 4 == 0) b.write('  ');
      b.write(digits[i]);
    }
    return Fa.digits(b.toString());
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final account = state.accountById(accountId);
    if (account == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('جزئیات حساب')),
        body: const EmptyState(
          icon: Icons.account_balance_wallet_outlined,
          title: 'حساب پیدا نشد',
          message: 'ممکن است این حساب حذف شده باشد.',
        ),
      );
    }

    final balance = state.accountBalance(accountId);
    final color = Color(account.color);
    final txns = state.transactions
        .where((t) => t.accountId == accountId || t.toAccountId == accountId)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(account.name),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'ویرایش حساب',
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => AccountEditorScreen(existing: account)),
              );
              if (context.mounted && context.read<AppState>().accountById(accountId) == null) {
                Navigator.of(context).pop();
              }
            },
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => TransactionEditorScreen(initialAccountId: accountId, initialType: 'expense'),
          ),
        ),
        icon: const Icon(Icons.add_rounded),
        label: const Text('تراکنش جدید'),
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                gradient: LinearGradient(
                  colors: [color.withValues(alpha: 0.95), color.withValues(alpha: 0.72)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                boxShadow: [
                  BoxShadow(color: color.withValues(alpha: 0.24), blurRadius: 20, offset: const Offset(0, 9)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Icon(appIcon(account.icon), color: Colors.white, size: 24),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(account.name, style: context.texts.titleMedium?.copyWith(color: Colors.white, fontSize: 16)),
                            const SizedBox(height: 2),
                            Text(
                              account.typeLabel,
                              style: context.texts.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.82), fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      if (account.archived)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text('بایگانی', style: context.texts.labelSmall?.copyWith(color: Colors.white)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'موجودی کنونی',
                    style: context.texts.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.8), fontSize: 12),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          Fa.number(balance),
                          style: context.texts.headlineMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(width: 7),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(
                            'تومان',
                            style: context.texts.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.82)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (account.cardNumber != null && account.cardNumber!.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Icon(Icons.credit_card_rounded, color: Colors.white70, size: 17),
                        const SizedBox(width: 7),
                        Text(
                          _groupCard(account.cardNumber!),
                          style: context.texts.bodyMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            letterSpacing: 1,
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _MiniStat(label: 'موجودی اولیه', value: Fa.number(account.initialBalance)),
                      ),
                      Container(width: 1, height: 32, color: Colors.white.withValues(alpha: 0.2)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _MiniStat(label: 'تعداد تراکنش', value: '${Fa.digits(txns.length)} مورد'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (account.note != null && account.note!.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.notes_rounded, size: 19, color: context.secondaryText),
                      const SizedBox(width: 9),
                      Expanded(child: Text(account.note!, style: context.texts.bodyMedium)),
                    ],
                  ),
                ),
              ),
            ],
            const SectionHeader(title: 'تراکنش‌های این حساب', icon: Icons.receipt_long_outlined),
            if (txns.isEmpty)
              Card(
                child: EmptyState(
                  icon: Icons.receipt_long_rounded,
                  title: 'تراکنشی برای این حساب نیست',
                  message: 'اولین درآمد، هزینه یا انتقال این حساب را ثبت کنید.',
                  actionLabel: 'ثبت تراکنش',
                  onAction: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => TransactionEditorScreen(initialAccountId: accountId, initialType: 'expense'),
                    ),
                  ),
                  compact: true,
                ),
              )
            else
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: Column(
                    children: [
                      for (var i = 0; i < txns.length; i++) ...[
                        if (i > 0) Divider(height: 1, indent: 58, color: context.softBorder.withValues(alpha: 0.5)),
                        TxnTile(
                          txn: txns[i],
                          accountPerspectiveId: accountId,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => TransactionDetailScreen(txnId: txns[i].id!)),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.texts.labelSmall?.copyWith(color: Colors.white.withValues(alpha: 0.75), fontSize: 11)),
        const SizedBox(height: 3),
        Text(value, style: context.texts.labelLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.5)),
      ],
    );
  }
}
