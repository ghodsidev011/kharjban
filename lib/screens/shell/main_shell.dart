import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../budgets/budgets_screen.dart';
import '../home/home_screen.dart';
import '../more/more_screen.dart';
import '../reports/reports_screen.dart';
import '../transactions/transaction_editor_screen.dart';
import '../transactions/transactions_screen.dart';

/// پوستهٔ اصلی با نوار ناوبری پایین و دکمهٔ ثبت سریع تراکنش.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _pages = [
      HomeScreen(onSelectTab: _select),
      const TransactionsScreen(),
      const ReportsScreen(),
      const BudgetsScreen(),
      const MoreScreen(),
    ];
  }

  void _select(int index) {
    if (_index == index) return;
    setState(() => _index = index);
  }

  void _openNewTransaction() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const TransactionEditorScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showFab = _index == 0 || _index == 1;
    return Scaffold(
      body: IndexedStack(index: _index, children: _pages),
      floatingActionButton: showFab
          ? FloatingActionButton.extended(
              onPressed: _openNewTransaction,
              icon: const Icon(Icons.add_rounded),
              label: const Text('ثبت تراکنش'),
            )
          : null,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: context.softBorder.withValues(alpha: 0.6))),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: _select,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.space_dashboard_outlined),
              selectedIcon: Icon(Icons.space_dashboard_rounded),
              label: 'خانه',
            ),
            NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon: Icon(Icons.receipt_long_rounded),
              label: 'تراکنش‌ها',
            ),
            NavigationDestination(
              icon: Icon(Icons.pie_chart_outline_rounded),
              selectedIcon: Icon(Icons.pie_chart_rounded),
              label: 'گزارش‌ها',
            ),
            NavigationDestination(
              icon: Icon(Icons.track_changes_outlined),
              selectedIcon: Icon(Icons.track_changes_rounded),
              label: 'بودجه',
            ),
            NavigationDestination(
              icon: Icon(Icons.grid_view_outlined),
              selectedIcon: Icon(Icons.grid_view_rounded),
              label: 'بیشتر',
            ),
          ],
        ),
      ),
    );
  }
}
