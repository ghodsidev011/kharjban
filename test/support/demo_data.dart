import 'package:kharjban/core/utils/jalali.dart';
import 'package:kharjban/data/models.dart';
import 'package:kharjban/state/app_state.dart';

/// دادهٔ نمونهٔ واقع‌نما برای اسکرین‌شات‌ها و تست جریان‌ها.
class DemoData {
  DemoData._(this.state, this.ids);

  final AppState state;
  final DemoIds ids;

  static Future<DemoIds> seed(AppState state) async {
    final demo = DemoData._(state, DemoIds());
    await demo._seed();
    return demo.ids;
  }

  Future<void> _seed() async {
    final today = JalaliDate.today();
    final todayDate = dateOnly(DateTime.now());
    await state.setUserName('امیرحسین کریمی');

    DateTime monthDate(int monthsAgo, int day) {
      final base = JalaliDate(today.year, today.month, 1).addMonths(-monthsAgo);
      var d = day.clamp(1, base.daysInMonth);
      if (monthsAgo == 0 && d > today.day) d = today.day;
      return JalaliDate(base.year, base.month, d).toDateTime();
    }

    // حساب‌ها -------------------------------------------------------------
    final cash = state.accountById(1)!;
    await state.saveAccount(cash.copyWith(initialBalance: 2500000, icon: 'cash'));
    ids.cash = 1;
    ids.bank = await state.saveAccount(const Account(
      name: 'کارت بانکی',
      type: 'bank',
      initialBalance: 42000000,
      color: 0xFF2F6FED,
      icon: 'card',
      cardNumber: '6037991234567890',
      note: 'حساب اصلی حقوق و خریدهای روزمره',
    ));
    ids.savings = await state.saveAccount(const Account(
      name: 'پس‌انداز',
      type: 'savings',
      initialBalance: 85000000,
      color: 0xFFD4A017,
      icon: 'savings',
      note: 'پس‌انداز بلندمدت',
    ));

    int? catId(String name, {String type = 'expense'}) {
      for (final c in state.categories) {
        if (c.name == name && c.type == type) return c.id;
      }
      return null;
    }

    Future<void> tx({
      required String type,
      required String category,
      required int accountId,
      required int amount,
      required DateTime date,
      String? note,
      List<String> tags = const [],
      int? toAccountId,
    }) async {
      await state.saveTransaction(Txn(
        type: type,
        amount: amount,
        accountId: accountId,
        toAccountId: toAccountId,
        categoryId: type == 'transfer' ? null : catId(category, type: type == 'income' ? 'income' : 'expense'),
        date: date,
        note: note,
        tags: tags,
      ));
    }

    // تراکنش‌های ماه جاری ------------------------------------------------
    await tx(type: 'income', category: 'حقوق و دستمزد', accountId: ids.bank, amount: 92000000, date: monthDate(0, 1), note: 'واریز حقوق آذرماه', tags: ['حقوق']);
    await tx(type: 'income', category: 'درآمد پروژه و فریلنسری', accountId: ids.bank, amount: 24500000, date: monthDate(0, 12), note: 'طراحی وب‌سایت فروشگاه', tags: ['پروژه', 'فریلنسری']);
    await tx(type: 'income', category: 'فروش', accountId: ids.cash, amount: 3200000, date: monthDate(0, 17), note: 'فروش گوشی قدیمی', tags: ['فروش']);
    await tx(type: 'income', category: 'سود و سرمایه‌گذاری', accountId: ids.savings, amount: 6800000, date: monthDate(0, 20), note: 'سود سپرده', tags: ['سود']);

    await tx(type: 'expense', category: 'اجاره', accountId: ids.bank, amount: 28000000, date: monthDate(0, 3), note: 'اجارهٔ خانه، آذرماه', tags: ['اجاره', 'خانه']);
    await tx(type: 'expense', category: 'خرید مواد غذایی', accountId: ids.bank, amount: 3450000, date: monthDate(0, 5), note: 'خرید هفتگی از هایپر', tags: ['خرید', 'خانه']);
    await tx(type: 'expense', category: 'خرید مواد غذایی', accountId: ids.cash, amount: 1870000, date: monthDate(0, 19), note: 'میوه و سبزیجات', tags: ['خرید']);
    await tx(type: 'expense', category: 'رستوران و کافه', accountId: ids.bank, amount: 1250000, date: monthDate(0, 9), note: 'شام تولد دوست', tags: ['خانواده', 'رستوران']);
    await tx(type: 'expense', category: 'قبوض آب، برق و گاز', accountId: ids.bank, amount: 1140000, date: monthDate(0, 10), note: 'قبض برق و گاز', tags: ['قبض']);
    await tx(type: 'expense', category: 'شارژ و تعمیرات', accountId: ids.cash, amount: 850000, date: monthDate(0, 15), note: 'تعمیر شیر آب آشپزخانه');
    await tx(type: 'expense', category: 'بنزین', accountId: ids.bank, amount: 900000, date: monthDate(0, 6), note: 'سوخت خودرو');
    await tx(type: 'expense', category: 'تاکسی و مترو', accountId: ids.cash, amount: 450000, date: monthDate(0, 14), tags: ['حمل‌ونقل']);
    await tx(type: 'expense', category: 'پوشاک', accountId: ids.bank, amount: 2300000, date: monthDate(0, 11), note: 'کاپشن زمستانی', tags: ['خرید']);
    await tx(type: 'expense', category: 'لوازم خانه', accountId: ids.bank, amount: 1450000, date: monthDate(0, 22), note: 'چراغ رومیزی و روتختی');
    await tx(type: 'expense', category: 'دارو و درمان', accountId: ids.cash, amount: 620000, date: monthDate(0, 16), note: 'ویزیت و دارو', tags: ['سلامت']);
    await tx(type: 'expense', category: 'اشتراک‌ها', accountId: ids.bank, amount: 350000, date: monthDate(0, 8), note: 'اشتراک سرویس فیلم');
    await tx(type: 'expense', category: 'سفر', accountId: ids.bank, amount: 4800000, date: monthDate(0, 18), note: 'سفر آخر هفته به کاشان', tags: ['سفر', 'خانواده']);
    await tx(type: 'expense', category: 'کتاب و دوره', accountId: ids.bank, amount: 480000, date: monthDate(0, 13), note: 'کتاب و دورهٔ آنلاین');
    await tx(type: 'expense', category: 'اینترنت', accountId: ids.bank, amount: 420000, date: monthDate(0, 4), note: 'اینترنت خانگی');
    await tx(type: 'expense', category: 'تلفن همراه', accountId: ids.bank, amount: 350000, date: monthDate(0, 7), note: 'شارژ ماهانه');
    await tx(type: 'expense', category: 'هدایا و خیریه', accountId: ids.cash, amount: 1500000, date: monthDate(0, 21), note: 'هدیهٔ تولد و کمک خیریه', tags: ['خانواده']);
    await tx(type: 'expense', category: 'سایر هزینه‌ها', accountId: ids.cash, amount: 600000, date: monthDate(0, 23));

    // انتقال‌ها
    await tx(type: 'transfer', category: '', accountId: ids.bank, toAccountId: ids.savings, amount: 12000000, date: monthDate(0, 2), note: 'پس‌انداز ماهانه', tags: ['پس‌انداز']);
    await tx(type: 'transfer', category: '', accountId: ids.bank, toAccountId: ids.cash, amount: 2000000, date: monthDate(0, 5), note: 'برداشت نقدی');

    // روند ماه‌های قبل ---------------------------------------------------
    final history = <(int, int, int, int, int, int, int, int, int)>[
      // monthsAgo, salary, project, rent, food, taxi, clothes, other, loan
      (1, 88000000, 12000000, 26000000, 5100000, 1300000, 2200000, 1800000, 0),
      (2, 82000000, 9000000, 26000000, 4800000, 1200000, 1600000, 1500000, 0),
      (3, 80000000, 14000000, 25000000, 4600000, 1500000, 2400000, 1200000, 0),
      (4, 78000000, 7000000, 25000000, 4400000, 1100000, 1200000, 1900000, 0),
      (5, 75000000, 8000000, 24000000, 4100000, 1000000, 1500000, 1300000, 0),
    ];
    for (final h in history) {
      final m = h.$1;
      await tx(type: 'income', category: 'حقوق و دستمزد', accountId: ids.bank, amount: h.$2, date: monthDate(m, 1));
      await tx(type: 'income', category: 'درآمد پروژه و فریلنسری', accountId: ids.bank, amount: h.$3, date: monthDate(m, 12));
      await tx(type: 'expense', category: 'اجاره', accountId: ids.bank, amount: h.$4, date: monthDate(m, 3));
      await tx(type: 'expense', category: 'خرید مواد غذایی', accountId: ids.bank, amount: h.$5, date: monthDate(m, 8));
      await tx(type: 'expense', category: 'تاکسی و مترو', accountId: ids.bank, amount: h.$6, date: monthDate(m, 14));
      await tx(type: 'expense', category: 'پوشاک', accountId: ids.bank, amount: h.$7, date: monthDate(m, 17));
      await tx(type: 'expense', category: 'سایر هزینه‌ها', accountId: ids.bank, amount: h.$8, date: monthDate(m, 21));
    }

    // بودجه‌های ماه جاری --------------------------------------------------
    final budgets = <String, int>{
      'خوراک و نوشیدنی': 7000000,
      'مسکن': 30500000,
      'حمل‌ونقل': 1500000,
      'خرید': 5000000,
      'سرگرمی': 4500000,
      'ارتباطات': 800000,
    };
    for (final entry in budgets.entries) {
      final id = catId(entry.key);
      if (id == null) continue;
      await state.saveBudget(Budget(categoryId: id, amount: entry.value, jy: today.year, jm: today.month));
    }

    // بدهی و طلب ---------------------------------------------------------
    ids.loanDebt = await state.saveDebt(Debt(
      title: 'وام خودرو',
      type: 'payable',
      counterparty: 'بانک ملت',
      totalAmount: 120000000,
      installmentCount: 12,
      dueDate: todayDate.add(const Duration(days: 5)),
      accountId: ids.bank,
      note: 'وام خرید خودرو با ۱۲ قسط ماهانه',
    ));
    for (var i = 2; i >= 0; i--) {
      await state.addDebtPayment(DebtPayment(
        debtId: ids.loanDebt,
        amount: 10000000,
        date: monthDate(i, 2),
        accountId: ids.bank,
        note: 'قسط ${_faOrdinal(3 - i)}',
      ));
    }
    ids.receivable = await state.saveDebt(Debt(
      title: 'طلب از علی رضایی',
      type: 'receivable',
      counterparty: 'علی رضایی',
      totalAmount: 12000000,
      installmentCount: 4,
      dueDate: todayDate.add(const Duration(days: 10)),
      accountId: ids.bank,
      note: 'قرض کوتاه‌مدت برای تعمیر خودرو',
    ));

    // اهداف پس‌انداز ------------------------------------------------------
    ids.tripGoal = await state.saveGoal(Goal(
      title: 'سفر شمال',
      targetAmount: 25000000,
      targetDate: todayDate.add(const Duration(days: 120)),
      color: 0xFF0E7C72,
      icon: 'travel',
      note: 'تعطیلات نوروز با خانواده',
    ));
    await _contribution(ids.tripGoal, 8000000, monthDate(3, 15), 'پس‌انداز اولیه');
    await _contribution(ids.tripGoal, 6500000, monthDate(1, 20), 'پس‌انداز پاداش');

    ids.laptopGoal = await state.saveGoal(Goal(
      title: 'خرید لپ‌تاپ',
      targetAmount: 85000000,
      targetDate: todayDate.add(const Duration(days: 210)),
      color: 0xFF2F6FED,
      icon: 'laptop',
      note: 'لپ‌تاپ کاری برای پروژه‌های طراحی',
    ));
    await _contribution(ids.laptopGoal, 12000000, monthDate(4, 10), null);
    await _contribution(ids.laptopGoal, 10000000, monthDate(1, 5), 'پس‌انداز پروژه');

    ids.emergencyGoal = await state.saveGoal(Goal(
      title: 'صندوق روز مبادا',
      targetAmount: 100000000,
      color: 0xFFD4A017,
      icon: 'emergency',
      note: 'حداقل سه ماه هزینهٔ زندگی',
    ));
    await _contribution(ids.emergencyGoal, 50000000, monthDate(5, 2), 'مبلغ اولیه');
    await _contribution(ids.emergencyGoal, 35000000, monthDate(2, 12), 'پس‌انداز ماهانه');

    // تراکنش‌های تکرارشونده ----------------------------------------------
    await state.saveRecurring(Recurring(
      title: 'اجارهٔ خانه',
      type: 'expense',
      amount: 28500000,
      accountId: ids.bank,
      categoryId: catId('اجاره'),
      dayOfMonth: todayDate.add(const Duration(days: 4)).day,
      nextDueDate: todayDate.add(const Duration(days: 4)),
      reminderEnabled: true,
      reminderDaysBefore: 2,
      reminderHour: 9,
      note: 'پرداخت ماهانه به صاحب‌خانه',
    ));
    await state.saveRecurring(Recurring(
      title: 'حقوق ماهانه',
      type: 'income',
      amount: 92000000,
      accountId: ids.bank,
      categoryId: catId('حقوق و دستمزد', type: 'income'),
      dayOfMonth: todayDate.add(const Duration(days: 6)).day,
      nextDueDate: todayDate.add(const Duration(days: 6)),
      reminderEnabled: true,
      reminderDaysBefore: 1,
      reminderHour: 18,
      note: 'واریز حقوق از شرکت',
    ));
    await state.saveRecurring(Recurring(
      title: 'اینترنت خانگی',
      type: 'expense',
      amount: 420000,
      accountId: ids.bank,
      categoryId: catId('اینترنت'),
      dayOfMonth: todayDate.add(const Duration(days: 2)).day,
      nextDueDate: todayDate.add(const Duration(days: 2)),
      reminderEnabled: true,
      reminderDaysBefore: 1,
      reminderHour: 10,
    ));
    await state.saveRecurring(Recurring(
      title: 'باشگاه ورزشی',
      type: 'expense',
      amount: 600000,
      accountId: ids.cash,
      categoryId: catId('ورزش'),
      dayOfMonth: todayDate.subtract(const Duration(days: 1)).day,
      nextDueDate: todayDate.subtract(const Duration(days: 1)),
      reminderEnabled: true,
      reminderDaysBefore: 0,
      reminderHour: 8,
    ));
  }

  Future<void> _contribution(int goalId, int amount, DateTime date, String? note) async {
    await state.addContribution(GoalContribution(goalId: goalId, amount: amount, date: date, note: note));
  }

  static String _faOrdinal(int n) {
    switch (n) {
      case 1:
        return 'اول';
      case 2:
        return 'دوم';
      case 3:
        return 'سوم';
      case 4:
        return 'چهارم';
      default:
        return n.toString();
    }
  }
}

class DemoIds {
  int cash = 1;
  int bank = 2;
  int savings = 3;
  int loanDebt = 1;
  int receivable = 2;
  int tripGoal = 1;
  int laptopGoal = 2;
  int emergencyGoal = 3;
}
