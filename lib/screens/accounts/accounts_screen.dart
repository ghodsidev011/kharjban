import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/app_widgets.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import 'account_detail_screen.dart';
import 'account_editor_screen.dart';

/// فهرست حساب‌ها و کیف پول‌ها همراه موجودی هر کدام.
class AccountsScreen extends StatelessWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final active = state.accounts.where((a) => !a.archived).toList();
    final archived = state.accounts.where((a) => a.archived).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('حساب‌ها و کیف پول‌ها'),
        centerTitle: true,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const AccountEditorScreen()),
        ),
        icon: const Icon(Icons.add_rounded),
        label: const Text('حساب جدید'),
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          children: [
            _TotalCard(state: state),
            const SizedBox(height: 16),
            if (active.isEmpty)
              Card(
                child: EmptyState(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'هنوز حساب فعالی ندارید',
                  message: 'یک حساب نقد، کارت بانکی یا پس‌انداز بسازید تا موجودی‌ها را جداگانه پیگیری کنید.',
                  actionLabel: 'ساخت حساب',
                  onAction: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AccountEditorScreen()),
                  ),
                ),
              )
            else
              for (final account in active)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AccountListCard(account: account, balance: state.accountBalance(account.id!)),
                ),
            if (archived.isNotEmpty) ...[
              const SectionHeader(title: 'حساب‌های بایگانی‌شده', icon: Icons.inventory_2_outlined),
              for (final account in archived)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Opacity(
                    opacity: 0.7,
                    child: AccountListCard(account: account, balance: state.accountBalance(account.id!)),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TotalCard extends StatelessWidget {
  const _TotalCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final active = state.activeAccounts;
    final byType = <String, int>{};
    for (final a in active) {
      byType[a.type] = (byType[a.type] ?? 0) + state.accountBalance(a.id!);
    }
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: [Color(0xFF0A5B54), Color(0xFF14998B)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'موجودی کل ${Fa.digits(active.length)} حساب فعال',
            style: context.texts.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.8)),
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  Fa.number(state.totalBalance),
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
          if (byType.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in byType.entries)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${Account.typeLabels[entry.key] ?? entry.key}: ${Fa.compact(entry.value)} تومان',
                      style: context.texts.labelSmall?.copyWith(color: Colors.white, fontSize: 11.5),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class AccountListCard extends StatelessWidget {
  const AccountListCard({super.key, required this.account, required this.balance});

  final Account account;
  final int balance;

  @override
  Widget build(BuildContext context) {
    final last4 = account.cardNumber == null || account.cardNumber!.length < 4
        ? null
        : account.cardNumber!.substring(account.cardNumber!.length - 4);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => AccountDetailScreen(accountId: account.id!)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CategoryAvatar(icon: account.icon, color: account.color, size: 48, iconSize: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            account.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.texts.titleSmall?.copyWith(fontSize: 15),
                          ),
                        ),
                        if (account.archived) ...[
                          const SizedBox(width: 6),
                          const AppPill(label: 'بایگانی', color: Color(0xFF78909C)),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${account.typeLabel}${last4 == null ? '' : ' • •••• ${Fa.digits(last4)}'}',
                      style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    Fa.number(balance),
                    style: context.texts.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: balance < 0 ? AppColors.danger : Color(account.color).withValues(alpha: context.isDark ? 1 : 0.9),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text('تومان', style: context.texts.labelSmall?.copyWith(color: context.secondaryText, fontSize: 10.5)),
                ],
              ),
              const SizedBox(width: 2),
              Icon(Icons.chevron_right_rounded, color: context.secondaryText, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
