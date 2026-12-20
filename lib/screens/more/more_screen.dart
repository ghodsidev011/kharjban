import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/app_widgets.dart';
import '../../state/app_state.dart';
import '../accounts/accounts_screen.dart';
import '../categories/categories_screen.dart';
import '../debts/debts_screen.dart';
import '../goals/goals_screen.dart';
import '../recurring/recurring_screen.dart';
import '../settings/settings_screen.dart';

/// صفحهٔ «بیشتر»: دسترسی به همهٔ بخش‌های مدیریتی و تنظیمات.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  void _push(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final openDebts = state.debts.where((d) => !d.archived && state.debtRemaining(d) > 0).length;
    final activeGoals = state.goals.where((g) => !g.archived).length;
    final activeRecurring = state.activeRecurring.length;
    final activeAccounts = state.activeAccounts.length;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        children: [
          Text('بیشتر', style: context.texts.titleLarge?.copyWith(fontSize: 22)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              gradient: const LinearGradient(
                colors: [Color(0xFF0A5B54), Color(0xFF10877C), Color(0xFF16A092)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              boxShadow: [
                BoxShadow(color: AppColors.brand.withValues(alpha: 0.25), blurRadius: 20, offset: const Offset(0, 9)),
              ],
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Text(
                        state.userName.trim().isEmpty ? 'ح' : state.userName.trim().characters.first,
                        style: context.texts.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            state.userName,
                            style: context.texts.titleMedium?.copyWith(color: Colors.white, fontSize: 16.5),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Icon(Icons.lock_outline_rounded, size: 13, color: Colors.white.withValues(alpha: 0.82)),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  state.lockEnabled ? 'قفل ورود فعال است' : 'قفل ورود غیرفعال است',
                                  style: context.texts.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.85), fontSize: 11.5),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(Icons.cloud_done_outlined, size: 13, color: Colors.white.withValues(alpha: 0.82)),
                              const SizedBox(width: 4),
                              Text(
                                'کاملاً آنلاین',
                                style: context.texts.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.85), fontSize: 11.5),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: _stat(context, Fa.digits(activeAccounts), 'حساب فعال')),
                    Container(width: 1, height: 30, color: Colors.white.withValues(alpha: 0.2)),
                    Expanded(child: _stat(context, Fa.digits(state.transactions.length), 'تراکنش')),
                    Container(width: 1, height: 30, color: Colors.white.withValues(alpha: 0.2)),
                    Expanded(child: _stat(context, Fa.digits(state.categories.length), 'دسته‌بندی')),
                  ],
                ),
              ],
            ),
          ),
          const SectionHeader(title: 'مدیریت دارایی', icon: Icons.dashboard_customize_outlined),
          Card(
            child: Column(
              children: [
                _MoreTile(
                  icon: Icons.account_balance_wallet_outlined,
                  color: AppColors.brand,
                  title: 'حساب‌ها و کیف پول‌ها',
                  subtitle: '${Fa.digits(activeAccounts)} حساب فعال • موجودی کل ${Fa.compact(state.totalBalance)} تومان',
                  onTap: () => _push(context, const AccountsScreen()),
                ),
                _divider(context),
                _MoreTile(
                  icon: Icons.category_outlined,
                  color: const Color(0xFF6C5CE7),
                  title: 'دسته‌بندی‌ها',
                  subtitle: '${Fa.digits(state.categories.length)} دستهٔ درختی با آیکون و رنگ',
                  onTap: () => _push(context, const CategoriesScreen()),
                ),
                _divider(context),
                _MoreTile(
                  icon: Icons.handshake_outlined,
                  color: AppColors.expense,
                  title: 'بدهی‌ها و طلب‌ها',
                  subtitle: openDebts == 0
                      ? 'مورد بازی وجود ندارد'
                      : '${Fa.digits(openDebts)} مورد باز • ${Fa.compact(state.totalPayableOutstanding)} بدهی، ${Fa.compact(state.totalReceivableOutstanding)} طلب',
                  onTap: () => _push(context, const DebtsScreen()),
                ),
                _divider(context),
                _MoreTile(
                  icon: Icons.flag_outlined,
                  color: AppColors.gold,
                  title: 'اهداف پس‌انداز',
                  subtitle: activeGoals == 0 ? 'هنوز هدفی نساخته‌اید' : '${Fa.digits(activeGoals)} هدف فعال',
                  onTap: () => _push(context, const GoalsScreen()),
                ),
                _divider(context),
                _MoreTile(
                  icon: Icons.event_repeat_rounded,
                  color: const Color(0xFF1E9AA8),
                  title: 'تراکنش‌های تکرارشونده',
                  subtitle: activeRecurring == 0 ? 'مورد فعالی ندارید' : '${Fa.digits(activeRecurring)} مورد فعال با یادآور',
                  onTap: () => _push(context, const RecurringScreen()),
                ),
              ],
            ),
          ),
          const SectionHeader(title: 'تنظیمات و داده‌ها', icon: Icons.tune_rounded),
          Card(
            child: _MoreTile(
              icon: Icons.settings_outlined,
              color: const Color(0xFF5C6BC0),
              title: 'تنظیمات',
              subtitle: 'ظاهر، نام نمایشی، قفل ورود، پشتیبان‌گیری و بازیابی',
              onTap: () => _push(context, const SettingsScreen()),
            ),
          ),
          const SizedBox(height: 22),
          Center(
            child: Column(
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: context.colors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.account_balance_wallet_rounded, size: 17, color: context.colors.primary),
                    ),
                    const SizedBox(width: 7),
                    Text('خرج‌بان', style: context.texts.titleSmall?.copyWith(fontSize: 14)),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'نسخهٔ ۱٫۰٫۰ • ساخته‌شده با Flutter',
                  style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                ),
                const SizedBox(height: 3),
                Text(
                  'بدون ثبت‌نام، بدون اینترنت؛ همهٔ داده‌ها روی همین گوشی می‌ماند.',
                  textAlign: TextAlign.center,
                  style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(BuildContext context, String value, String label) {
    return Column(
      children: [
        Text(value, style: context.texts.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17)),
        const SizedBox(height: 2),
        Text(label, style: context.texts.labelSmall?.copyWith(color: Colors.white.withValues(alpha: 0.82), fontSize: 11)),
      ],
    );
  }

  Widget _divider(BuildContext context) => Divider(
        height: 1,
        indent: 64,
        color: context.softBorder.withValues(alpha: 0.55),
      );
}

class _MoreTile extends StatelessWidget {
  const _MoreTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color, size: 21),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.texts.titleSmall?.copyWith(fontSize: 14)),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5, height: 1.5),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, color: context.secondaryText, size: 22),
          ],
        ),
      ),
    );
  }
}
