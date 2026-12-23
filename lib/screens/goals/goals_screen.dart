import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/jalali.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/app_widgets.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import 'goal_detail_screen.dart';
import 'goal_editor_screen.dart';

/// فهرست اهداف پس‌انداز با درصد پیشرفت هر هدف.
class GoalsScreen extends StatelessWidget {
  const GoalsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final goals = [...state.goals];
    goals.sort((a, b) {
      final aa = a.archived ? 1 : 0;
      final ba = b.archived ? 1 : 0;
      if (aa != ba) return aa.compareTo(ba);
      return (b.id ?? 0).compareTo(a.id ?? 0);
    });

    var totalSaved = 0;
    var totalTarget = 0;
    for (final g in goals.where((g) => !g.archived)) {
      totalSaved += state.goalSaved(g.id!);
      totalTarget += state.goalTarget(g);
    }
    final overall = totalTarget <= 0 ? 0.0 : totalSaved / totalTarget;

    return Scaffold(
      appBar: AppBar(title: const Text('اهداف پس‌انداز'), centerTitle: true),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const GoalEditorScreen()),
        ),
        icon: const Icon(Icons.add_rounded),
        label: const Text('هدف جدید'),
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          children: [
            if (goals.isNotEmpty) ...[
              _SummaryCard(saved: totalSaved, target: totalTarget, ratio: overall, count: goals.where((g) => !g.archived).length),
              const SizedBox(height: 14),
            ],
            if (goals.isEmpty)
              Card(
                child: EmptyState(
                  icon: Icons.flag_rounded,
                  title: 'هنوز هدفی تعیین نکرده‌اید',
                  message: 'برای خرید خانه، سفر یا صندوق روز مبادا هدف بسازید و هر بار که کنار می‌گذارید، پیشرفتتان را ثبت کنید.',
                  actionLabel: 'ساخت اولین هدف',
                  onAction: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const GoalEditorScreen()),
                  ),
                ),
              )
            else
              for (final goal in goals)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _GoalCard(goal: goal),
                ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, size: 16, color: context.secondaryText),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'مبالغ اهداف، سهمی از موجودی شماست و از موجودی حساب‌ها کم نمی‌شود. برای کنارگذاری واقعی، مبلغ را با «انتقال» به حساب پس‌انداز ببرید.',
                    style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5, height: 1.7),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.saved, required this.target, required this.ratio, required this.count});

  final int saved;
  final int target;
  final double ratio;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: [Color(0xFFB8862B), Color(0xFFD9A441), Color(0xFFE7BC68)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        boxShadow: [
          BoxShadow(color: const Color(0xFFB8862B).withValues(alpha: 0.25), blurRadius: 20, offset: const Offset(0, 9)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.savings_rounded, color: Colors.white, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'مجموع پس‌انداز ${Fa.digits(count)} هدف فعال',
                  style: context.texts.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.9)),
                ),
              ),
              Text(
                Fa.percent(ratio * 100),
                style: context.texts.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  Fa.number(saved),
                  style: context.texts.headlineMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                ),
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    'از ${Fa.number(target)} تومان',
                    style: context.texts.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.88)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: ratio.clamp(0.0, 1.0)),
              duration: const Duration(milliseconds: 650),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 9,
                color: Colors.white,
                backgroundColor: Colors.white.withValues(alpha: 0.25),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({required this.goal});

  final Goal goal;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final saved = state.goalSaved(goal.id!);
    final target = state.goalTarget(goal);
    final itemsCount = state.itemsForGoal(goal.id!).length;
    final ratio = state.goalProgress(goal);
    final color = Color(goal.color);
    final completed = saved >= target;
    final remaining = target - saved;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => GoalDetailScreen(goalId: goal.id!)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            children: [
              Row(
                children: [
                  CategoryAvatar(icon: goal.icon, color: goal.color, size: 46, iconSize: 23),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                goal.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.texts.titleSmall?.copyWith(fontSize: 15),
                              ),
                            ),
                            if (completed) ...[
                              const SizedBox(width: 6),
                              const AppPill(label: 'تحقق یافت', color: AppColors.income, icon: Icons.check_circle_rounded),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          [
                            if (goal.targetDate != null) 'هدف: ${faDate(goal.targetDate!, year: false)}'
                            else 'بدون تاریخ سررسید',
                            if (itemsCount > 0) '${Fa.digits(itemsCount)} قلم',
                          ].join(' • '),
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
                        Fa.percent(ratio * 100),
                        style: context.texts.titleMedium?.copyWith(color: color, fontWeight: FontWeight.w800, fontSize: 17),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        remaining > 0 ? '${Fa.number(remaining)} تومان مانده' : '${Fa.number(saved - target)} تومان بیشتر',
                        style: context.texts.labelSmall?.copyWith(color: context.secondaryText, fontSize: 10.5),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              AnimatedProgressBar(value: ratio, color: color, height: 8),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    'پس‌انداز: ${Fa.number(saved)} تومان',
                    style: context.texts.bodySmall?.copyWith(color: color, fontWeight: FontWeight.w600, fontSize: 11.5),
                  ),
                  const Spacer(),
                  Text(
                    'هدف: ${Fa.number(target)} تومان',
                    style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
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
