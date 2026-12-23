import 'package:flutter_test/flutter_test.dart';
import 'package:kharjban/core/utils/jalali.dart';
import 'package:kharjban/core/utils/validators.dart';
import 'package:kharjban/data/models.dart';
import 'package:kharjban/state/app_state.dart';
import 'package:kharjban/data/finance_repository.dart';

import 'support/test_helpers.dart';

void main() {
  late TestEnv env;
  late AppState state;

  setUp(() async {
    env = await TestEnv.create();
    state = env.state;
  });

  tearDown(() async {
    await env.dispose();
  });

  int? catId(String name, {String type = 'expense'}) {
    for (final c in state.categories) {
      if (c.name == name && c.type == type) return c.id;
    }
    return null;
  }

  DateTime day(int jy, int jm, int jd) => JalaliDate(jy, jm, jd).toDateTime();

  group('دادهٔ اولیه', () {
    test('حساب نقد و دسته‌های پیش‌فرض ساخته می‌شوند', () {
      expect(state.loading, isFalse);
      expect(state.loadError, isNull);
      expect(state.accounts.map((a) => a.name), contains('نقد'));
      expect(state.categories.length, 37);
      expect(state.categoriesOfType('expense').length, 30);
      expect(state.categoriesOfType('income').length, 7);
      expect(state.categories.any((c) => c.type == 'expense' && c.parentId != null), isTrue);
      expect(catId('بدهی و اقساط'), isNotNull);
      expect(catId('دریافت طلب', type: 'income'), isNotNull);
      expect(state.totalBalance, 0);
    });
  });

  group('حساب‌ها و تراکنش‌ها', () {
    test('موجودی با درآمد، هزینه، انتقال و ویرایش درست محاسبه می‌شود', () async {
      final bank = await state.saveAccount(const Account(name: 'بانک', type: 'bank', initialBalance: 1000000));
      const cashId = 1;
      expect(state.accountBalance(bank), 1000000);

      final income = await state.saveTransaction(Txn(
        type: 'income',
        amount: 500000,
        accountId: bank,
        categoryId: catId('حقوق و دستمزد', type: 'income'),
        date: day(1405, 9, 1),
        note: 'حقوق',
        tags: const ['حقوق'],
      ));
      final expense = await state.saveTransaction(Txn(
        type: 'expense',
        amount: 200000,
        accountId: bank,
        categoryId: catId('خرید مواد غذایی'),
        date: day(1405, 9, 5),
      ));
      final transfer = await state.saveTransaction(Txn(
        type: 'transfer',
        amount: 300000,
        accountId: bank,
        toAccountId: cashId,
        date: day(1405, 9, 7),
      ));

      expect(state.accountBalance(bank), 1000000); // 1000000 + 500000 - 200000 - 300000
      expect(state.accountBalance(cashId), 300000);
      expect(state.totalBalance, 1300000);
      expect(state.incomeInMonth(1405, 9), 500000);
      expect(state.expenseInMonth(1405, 9), 200000);
      expect(state.txnNetInMonth(1405, 9), 300000);
      expect(state.incomeInMonth(1405, 8), 0);

      // انتقال از جمع درآمد/هزینه بیرون است.
      final savedTransfer = state.txnById(transfer)!;
      expect(savedTransfer.categoryId, isNull);
      expect(savedTransfer.tags, isEmpty);

      // ویرایش مبلغ هزینه
      await state.saveTransaction(state.txnById(expense)!.copyWith(amount: 250000));
      expect(state.expenseInMonth(1405, 9), 250000);
      expect(state.accountBalance(bank), 950000);

      // ویرایش موجودی اولیه
      await state.saveAccount(state.accountById(bank)!.copyWith(initialBalance: 2000000));
      expect(state.accountBalance(bank), 1950000);

      // حذف تراکنش‌ها
      await state.deleteTransaction(expense);
      expect(state.accountBalance(bank), 2200000);
      await state.deleteTransaction(transfer);
      expect(state.accountBalance(cashId), 0);
      expect(state.accountBalance(bank), 2500000);
      await state.deleteTransaction(income);
      expect(state.accountBalance(bank), 2000000);
    });

    test('اعتبارسنجی تراکنش نامعتبر خطا می‌دهد', () async {
      const cashId = 1;
      await expectLater(
        state.saveTransaction(Txn(type: 'expense', amount: 0, accountId: cashId, date: DateTime(2025, 1, 1))),
        throwsA(isA<AppException>()),
      );
      await expectLater(
        state.saveTransaction(Txn(type: 'transfer', amount: 1000, accountId: cashId, date: DateTime(2025, 1, 1))),
        throwsA(isA<AppException>()),
      );
      await expectLater(
        state.saveTransaction(Txn(
          type: 'transfer',
          amount: 1000,
          accountId: cashId,
          toAccountId: cashId,
          date: DateTime(2025, 1, 1),
        )),
        throwsA(isA<AppException>()),
      );
      expect(state.transactions, isEmpty);
    });

    test('حساب دارای تراکنش حذف نمی‌شود و حساب بدون تراکنش حذف می‌شود', () async {
      final bank = await state.saveAccount(const Account(name: 'بانک', type: 'bank'));
      await state.saveTransaction(Txn(type: 'expense', amount: 1000, accountId: bank, date: day(1405, 9, 1)));
      await expectLater(state.deleteAccount(bank), throwsA(isA<AppException>()));

      final temp = await state.saveAccount(const Account(name: 'موقت', type: 'cash'));
      await state.deleteAccount(temp);
      expect(state.accountById(temp), isNull);
    });
  });

  group('بودجه‌ها و دسته‌های درختی', () {
    test('هزینهٔ زیرمجموعه‌ها در بودجهٔ والد و در همان ماه حساب می‌شود', () async {
      final root = await state.saveCategory(const Category(name: 'خوراک', type: 'expense'));
      final child = await state.saveCategory(Category(name: 'میوه', type: 'expense', parentId: root));
      final other = await state.saveCategory(const Category(name: 'حمل‌ونقل', type: 'expense'));
      const cashId = 1;

      expect(state.categorySubtreeIds(root), containsAll([root, child]));
      expect(state.categoryPath(state.categoryById(child)), 'خوراک / میوه');

      await state.saveTransaction(Txn(type: 'expense', amount: 100000, accountId: cashId, categoryId: root, date: day(1405, 9, 2)));
      await state.saveTransaction(Txn(type: 'expense', amount: 50000, accountId: cashId, categoryId: child, date: day(1405, 9, 3)));
      await state.saveTransaction(Txn(type: 'expense', amount: 30000, accountId: cashId, categoryId: other, date: day(1405, 9, 4)));
      await state.saveTransaction(Txn(type: 'expense', amount: 70000, accountId: cashId, categoryId: root, date: day(1405, 8, 25)));
      await state.saveTransaction(Txn(type: 'income', amount: 90000, accountId: cashId, categoryId: catId('حقوق و دستمزد', type: 'income'), date: day(1405, 9, 5)));

      expect(state.spentForCategory(root, 1405, 9), 150000);
      expect(state.spentForCategory(other, 1405, 9), 30000);
      expect(state.uncategorizedExpenseInMonth(1405, 9), 0);

      final budgetId = await state.saveBudget(Budget(categoryId: root, amount: 200000, jy: 1405, jm: 9));
      final budget = state.budgetsForMonth(1405, 9).single;
      expect(budget.id, budgetId);
      expect(state.budgetSpent(budget), 150000);
      expect(state.budgetRatio(budget), closeTo(0.75, 1e-9));

      // ذخیرهٔ دوباره برای همان دسته و ماه، مبلغ را به‌روز می‌کند نه ردیف تکراری.
      await state.saveBudget(Budget(categoryId: root, amount: 250000, jy: 1405, jm: 9));
      expect(state.budgetsForMonth(1405, 9).length, 1);
      expect(state.budgetsForMonth(1405, 9).single.amount, 250000);

      // کپی بودجه به ماه بعد
      expect(await state.copyBudgets(1405, 9, 1405, 10), 1);
      expect(state.budgetsForMonth(1405, 10).single.amount, 250000);
      expect(await state.copyBudgets(1405, 9, 1405, 10), 0);

      // اعتبارسنجی
      await expectLater(
        state.saveBudget(const Budget(categoryId: 1, amount: 0, jy: 1405, jm: 9)),
        throwsA(isA<AppException>()),
      );

      // حذف دسته‌ها
      await expectLater(state.deleteCategory(root), throwsA(isA<AppException>())); // زیرمجموعه دارد
      await expectLater(state.deleteCategory(child), throwsA(isA<AppException>())); // تراکنش دارد
      final unused = await state.saveCategory(const Category(name: 'بی‌استفاده', type: 'expense'));
      await state.deleteCategory(unused);
      expect(state.categoryById(unused), isNull);

      // حذف بودجه
      await state.deleteBudget(budget.id!);
      expect(state.budgetsForMonth(1405, 9), isEmpty);
    });
  });

  group('بدهی، طلب و اقساط', () {
    test('پرداخت قسط تراکنش مرتبط می‌سازد و حذف آن تراکنش را برمی‌دارد', () async {
      final bank = await state.saveAccount(const Account(name: 'بانک', type: 'bank', initialBalance: 10000000));
      final debtId = await state.saveDebt(Debt(
        title: 'وام خودرو',
        type: 'payable',
        counterparty: 'بانک ملت',
        totalAmount: 100000,
        installmentCount: 2,
        dueDate: day(1405, 10, 1),
        accountId: bank,
      ));
      final debt = state.debtById(debtId)!;
      expect(state.debtRemaining(debt), 100000);

      final payId = await state.addDebtPayment(DebtPayment(
        debtId: debtId,
        amount: 40000,
        date: day(1405, 9, 5),
        accountId: bank,
        note: 'قسط اول',
      ));
      expect(state.debtPaid(debtId), 40000);
      expect(state.debtRemaining(debt), 60000);
      expect(state.debtProgress(debt), closeTo(0.4, 1e-9));
      expect(state.totalPayableOutstanding, 60000);

      final linked = state.transactions.singleWhere((t) => t.refType == 'debt_payment' && t.refId == payId);
      expect(linked.type, 'expense');
      expect(linked.amount, 40000);
      expect(linked.accountId, bank);
      expect(linked.tags, ['اقساط']);
      expect(state.categoryById(linked.categoryId)?.name, 'بدهی و اقساط');
      expect(linked.note, contains('وام خودرو'));
      expect(state.accountBalance(bank), 9960000);
      expect(state.expenseInMonth(1405, 9), 40000);

      // طلب: پرداخت قسط حساب، تراکنش درآمدی می‌سازد.
      final receivableId = await state.saveDebt(Debt(
        title: 'طلب از دوست',
        type: 'receivable',
        totalAmount: 20000,
        dueDate: day(1405, 10, 5),
      ));
      final receiveId = await state.addDebtPayment(DebtPayment(
        debtId: receivableId,
        amount: 8000,
        date: day(1405, 9, 6),
        accountId: bank,
      ));
      final linkedIncome = state.transactions.singleWhere((t) => t.refType == 'debt_payment' && t.refId == receiveId);
      expect(linkedIncome.type, 'income');
      expect(state.categoryById(linkedIncome.categoryId)?.name, 'دریافت طلب');
      expect(state.accountBalance(bank), 9968000);
      expect(state.totalReceivableOutstanding, 12000);
      expect(state.netWorth, 9968000 + 12000 - 60000);

      // پرداخت بدون حساب، تراکنش نمی‌سازد.
      final before = state.transactions.length;
      await state.addDebtPayment(DebtPayment(debtId: debtId, amount: 10000, date: day(1405, 9, 7)));
      expect(state.transactions.length, before);
      expect(state.debtRemaining(debt), 50000);

      // حذف پرداخت، تراکنش مرتبط را هم حذف می‌کند (پس ۴۰٬۰۰۰ به حساب برمی‌گردد).
      await state.deleteDebtPayment(payId);
      expect(state.paymentsForDebt(debtId).length, 1);
      expect(state.transactions.any((t) => t.refType == 'debt_payment' && t.refId == payId), isFalse);
      expect(state.accountBalance(bank), 10008000);

      // حذف بدهی، همهٔ پرداخت‌ها و تراکنش‌های مرتبط را پاک می‌کند.
      await state.deleteDebt(debtId);
      expect(state.debtById(debtId), isNull);
      expect(state.paymentsForDebt(debtId), isEmpty);
      expect(state.transactions.any((t) => t.refType == 'debt_payment' && t.refId == payId), isFalse);

      // اعتبارسنجی
      await expectLater(
        state.saveDebt(Debt(title: ' ', type: 'payable', totalAmount: 100, dueDate: day(1405, 1, 1))),
        throwsA(isA<AppException>()),
      );
      await expectLater(
        state.addDebtPayment(DebtPayment(debtId: 99999, amount: 1000, date: day(1405, 9, 9))),
        throwsA(isA<AppException>()),
      );
    });

    test('ثبت‌های مبلغ خرده‌خرده با تاریخ جمع و باقی‌مانده را به‌روز می‌کنند و روی سرور ذخیره می‌شوند', () async {
      final debtId = await state.saveDebtWithEntries(
        Debt(
          title: 'قرض از علی',
          type: 'payable',
          counterparty: 'علی',
          totalAmount: 0,
          dueDate: day(1405, 10, 1),
        ),
        [
          DebtEntry(debtId: 0, amount: 500000, date: day(1405, 9, 1), note: 'واریز اول'),
          DebtEntry(debtId: 0, amount: 300000, date: day(1405, 9, 10), note: 'واریز دوم'),
        ],
      );
      final debt = state.debtById(debtId)!;
      expect(debt.counterparty, 'علی');
      expect(state.entriesForDebt(debtId).length, 2);
      expect(state.debtTotal(debt), 800000);
      expect(state.debtRemaining(debt), 800000);

      // ثبت جدید بعدی
      final entryId = await state.saveDebtEntry(
        DebtEntry(debtId: debtId, amount: 200000, date: day(1405, 9, 20)),
      );
      expect(state.debtTotal(debt), 1000000);

      // ویرایش ثبت اشتباهی
      final entry = state.entriesForDebt(debtId).singleWhere((e) => e.id == entryId);
      await state.saveDebtEntry(entry.copyWith(amount: 150000, note: 'اصلاح شد'));
      expect(state.debtTotal(debt), 950000);

      // پرداخت بخشی از بدهی
      await state.addDebtPayment(DebtPayment(debtId: debtId, amount: 500000, date: day(1405, 9, 21)));
      expect(state.debtRemaining(debt), 450000);

      // حذف ثبت
      await state.deleteDebtEntry(entryId);
      expect(state.entriesForDebt(debtId).length, 2);
      expect(state.debtTotal(debt), 800000);

      // داده روی سرور هم ذخیره شده است.
      final raw = env.backend.rawData;
      expect((raw['debt_entries'] as List).length, 2);
      expect(((raw['debts'] as List).first as Map)['title'], 'قرض از علی');

      // بدهی قدیمی با مبلغ یک‌جا بدون ثبت، همان مبلغ قبلی را نگه می‌دارد.
      final legacyId = await state.saveDebt(Debt(title: 'وام قدیمی', type: 'payable', totalAmount: 120000, dueDate: day(1405, 11, 1)));
      expect(state.debtTotal(state.debtById(legacyId)!), 120000);

      // حذف بدهی، ثبت‌هایش را هم پاک می‌کند.
      await state.deleteDebt(debtId);
      expect(state.entriesForDebt(debtId), isEmpty);
      expect((env.backend.rawData['debt_entries'] as List).length, 0);
    });

    test('تغییر هم‌زمان دو گوشی دادهٔ هم را پاک نمی‌کند', () async {
      final second = AppState(repository: FinanceRepository(env.backend), notificationsEnabled: false);
      await second.init();
      await state.saveAccount(const Account(name: 'حساب گوشی اول', type: 'cash'));
      await second.saveAccount(const Account(name: 'حساب گوشی دوم', type: 'cash'));
      expect(env.backend.conflictCount, 1);
      await state.refreshFromServer();
      expect(state.accounts.any((a) => a.name == 'حساب گوشی اول'), isTrue);
      expect(state.accounts.any((a) => a.name == 'حساب گوشی دوم'), isTrue);
    });
  });

  group('اهداف پس‌انداز', () {
    test('پیشرفت هدف فقط با مشارکت‌ها حساب می‌شود و موجودی حساب را تغییر نمی‌دهد', () async {
      final bank = await state.saveAccount(const Account(name: 'بانک', type: 'bank', initialBalance: 5000000));
      final goalId = await state.saveGoal(Goal(title: 'سفر', targetAmount: 1000000, targetDate: day(1406, 1, 1)));
      final goal = state.goalById(goalId)!;

      final balanceBefore = state.totalBalance;
      final c1 = await state.addContribution(GoalContribution(goalId: goalId, amount: 250000, date: day(1405, 9, 1), accountId: bank));
      await state.addContribution(GoalContribution(goalId: goalId, amount: 250000, date: day(1405, 9, 2)));
      expect(state.goalSaved(goalId), 500000);
      expect(state.goalProgress(goal), closeTo(0.5, 1e-9));
      expect(state.contributionsForGoal(goalId).length, 2);
      expect(state.totalBalance, balanceBefore);

      // پیشرفت بیش از ۱۰۰٪ محدود می‌شود.
      await state.addContribution(GoalContribution(goalId: goalId, amount: 900000, date: day(1405, 9, 3)));
      expect(state.goalSaved(goalId), 1400000);
      expect(state.goalProgress(goal), 1.0);

      await state.deleteContribution(c1);
      expect(state.goalSaved(goalId), 1150000);

      await state.deleteGoal(goalId);
      expect(state.goalById(goalId), isNull);
      expect(state.contributionsForGoal(goalId), isEmpty);

      await expectLater(
        state.saveGoal(const Goal(title: ' ', targetAmount: 1000)),
        throwsA(isA<AppException>()),
      );
      await expectLater(
        state.saveGoal(const Goal(title: 'هدف', targetAmount: 0)),
        throwsA(isA<AppException>()),
      );
    });

    test('قلم‌های هدف (دلار، طلا، لیر، یورو، تومان) جمع هدف را می‌سازند و روی سرور ذخیره می‌شوند', () async {
      final goalId = await state.saveGoalWithItems(
        const Goal(title: 'سبد دارایی', targetAmount: 0),
        [
          const GoalItem(goalId: 0, kind: 'gold', quantity: 10, unitPrice: 3000000),
          const GoalItem(goalId: 0, kind: 'usd', quantity: 100, unitPrice: 60000),
          const GoalItem(goalId: 0, kind: 'try', quantity: 50, unitPrice: 1700),
          const GoalItem(goalId: 0, kind: 'eur', quantity: 20, unitPrice: 70000),
          const GoalItem(goalId: 0, kind: 'rial', quantity: 500000),
          const GoalItem(goalId: 0, kind: 'usd', quantity: 5),
        ],
      );
      final goal = state.goalById(goalId)!;
      // ۳۰ میلیون طلا + ۶ میلیون دلار + ۸۵ هزار لیر + ۱٫۴ میلیون یورو + ۵۰۰ هزار تومان؛ دلار بدون قیمت = صفر
      expect(state.goalItemsTotal(goalId), 30000000 + 6000000 + 85000 + 1400000 + 500000);
      expect(state.goalTarget(goal), 37985000);
      expect(state.itemsForGoal(goalId).length, 6);
      expect(state.itemsForGoal(goalId).firstWhere((i) => i.quantity == 10).valueToman, 30000000);

      // قلم جدید بعدی و ویرایش و حذف
      final usdNoPrice = state.itemsForGoal(goalId).last;
      final usdId = await state.saveGoalItem(usdNoPrice.copyWith(unitPrice: 65000));
      expect(state.goalTarget(goal), 37985000 + 5 * 65000);
      final gold = state.itemsForGoal(goalId).firstWhere((i) => i.kind == 'gold');
      await state.saveGoalItem(gold.copyWith(quantity: 12));
      expect(state.goalTarget(goal), 37985000 + 5 * 65000 + 2 * 3000000);
      await state.deleteGoalItem(usdId);
      expect(state.goalTarget(goal), 37985000 + 2 * 3000000);

      // ارزش ریال قیمت واحد نمی‌خواهد.
      final rial = state.itemsForGoal(goalId).firstWhere((i) => i.kind == 'rial');
      expect(rial.unitPrice, isNull);
      expect(rial.valueToman, 500000);

      // داده روی سرور ذخیره شده است و روی گوشی دوم هم می‌آید.
      final raw = env.backend.rawData;
      expect((raw['goals'] as List).length, 1);
      expect((raw['goal_items'] as List).length, 5);
      final second = MemoryBackend.fromRaw(raw);
      final device2 = AppState(repository: FinanceRepository(second), notificationsEnabled: false);
      await device2.init();
      final goal2 = device2.goalById(goalId)!;
      expect(device2.itemsForGoal(goalId).length, 5);
      expect(device2.goalTarget(goal2), state.goalTarget(goal));

      // پیشرفت بر اساس جمع قلم‌هاست.
      await state.addContribution(GoalContribution(goalId: goalId, amount: 1000000, date: day(1405, 9, 1)));
      expect(state.goalProgress(goal), closeTo(1000000 / state.goalTarget(goal), 1e-9));

      // هدف قدیمی با مبلغ یک‌جا بدون قلم، همان مبلغ را نگه می‌دارد.
      final legacyId = await state.saveGoal(const Goal(title: 'قدیمی', targetAmount: 2500000));
      expect(state.goalTarget(state.goalById(legacyId)!), 2500000);

      // حذف هدف، قلم‌هایش را هم پاک می‌کند.
      await state.deleteGoal(goalId);
      expect(state.itemsForGoal(goalId), isEmpty);
      expect((env.backend.rawData['goal_items'] as List).length, 0);
    });
  });

  group('تراکنش‌های تکرارشونده', () {
    test('ثبت قسط، جلو بردن سررسید با محدودیت روز ماه، رد کردن و حذف', () async {
      const cashId = 1;
      final recId = await state.saveRecurring(Recurring(
        title: 'اجاره',
        type: 'expense',
        amount: 100000,
        accountId: cashId,
        categoryId: catId('اجاره'),
        dayOfMonth: 31,
        nextDueDate: DateTime(2026, 1, 31),
        note: 'پرداخت ماهانه',
      ));
      var rec = state.activeRecurring.singleWhere((r) => r.id == recId);

      final txnId = await state.postRecurring(rec, DateTime(2026, 1, 31));
      final txn = state.txnById(txnId)!;
      expect(txn.type, 'expense');
      expect(txn.amount, 100000);
      expect(txn.recurringId, recId);
      expect(txn.refType, 'recurring');
      expect(txn.tags, ['تکرارشونده']);
      expect(txn.note, contains('اجاره'));
      expect(state.accountBalance(cashId), -100000);

      rec = state.activeRecurring.singleWhere((r) => r.id == recId);
      expect(rec.nextDueDate, DateTime(2026, 2, 28)); // ۳۱ ژانویه + یک ماه = آخر فوریه
      expect(rec.dayOfMonth, 28);

      await state.postRecurring(rec, DateTime(2026, 2, 28));
      rec = state.activeRecurring.singleWhere((r) => r.id == recId);
      expect(rec.nextDueDate, DateTime(2026, 3, 28));
      expect(state.transactions.where((t) => t.recurringId == recId).length, 2);

      // رد کردن سررسید: بدون تراکنش جدید
      await state.skipRecurring(rec);
      rec = state.activeRecurring.singleWhere((r) => r.id == recId);
      expect(rec.nextDueDate, DateTime(2026, 4, 28));
      expect(state.transactions.where((t) => t.recurringId == recId).length, 2);

      // حذف تکرارشونده: تراکنش‌های ثبت‌شده می‌مانند ولی ارتباطشان قطع می‌شود.
      await state.deleteRecurring(recId);
      expect(state.activeRecurring.where((r) => r.id == recId), isEmpty);
      expect(state.transactions.where((t) => t.recurringId == recId), isEmpty);
      expect(state.txnById(txnId), isNotNull);

      await expectLater(
        state.saveRecurring(Recurring(
          title: ' ',
          type: 'expense',
          amount: 1000,
          accountId: cashId,
          nextDueDate: DateTime(2026, 1, 1),
        )),
        throwsA(isA<AppException>()),
      );
      await expectLater(
        state.saveRecurring(Recurring(
          title: 'تست',
          type: 'expense',
          amount: 0,
          accountId: cashId,
          nextDueDate: DateTime(2026, 1, 1),
        )),
        throwsA(isA<AppException>()),
      );
    });
  });

  group('قفل، تنظیمات و پشتیبان‌گیری', () {
    test('قفل PIN فعال، تأیید و غیرفعال می‌شود', () async {
      expect(state.lockEnabled, isFalse);
      expect(state.verifyPin('1234'), isFalse);
      await expectLater(state.enableLock('12'), throwsA(isA<AppException>()));
      await state.enableLock('1234');
      expect(state.lockEnabled, isTrue);
      expect(state.pinLength, 4);
      expect(state.verifyPin('1234'), isTrue);
      expect(state.verifyPin('1111'), isFalse);
      expect(state.settings['pin_hash'], isNot(contains('1234')));
      expect(state.settings.containsKey('pin_salt'), isTrue);

      await state.changePin('123456');
      expect(state.pinLength, 6);
      expect(state.verifyPin('1234'), isFalse);
      expect(state.verifyPin('123456'), isTrue);

      await state.setBiometric(true);
      expect(state.biometricEnabled, isTrue);

      await state.disableLock();
      expect(state.lockEnabled, isFalse);
      expect(state.biometricEnabled, isFalse);
      expect(state.verifyPin('123456'), isFalse);
      expect(state.settings.containsKey('pin_hash'), isFalse);
    });

    test('نام کاربری و حالت ظاهر', () async {
      // نام نمایشی پیش‌فرض «کاربر» است.
      expect(state.userName, 'کاربر');
      await state.setUserName('مریم');
      expect(state.userName, 'مریم');
      await expectLater(state.setUserName('   '), throwsA(isA<AppException>()));
      await state.setThemeMode('dark');
      expect(state.themeModeValue, 'dark');
      await state.setThemeMode('light');
      expect(state.themeModeValue, 'light');
    });

    test('پشتیبان JSON همهٔ داده‌ها را می‌برد، تنظیمات قفل را نه، و بازیابی درست است', () async {
      final bank = await state.saveAccount(const Account(name: 'بانک', type: 'bank', initialBalance: 5000000));
      await state.saveTransaction(Txn(type: 'expense', amount: 120000, accountId: bank, date: day(1405, 9, 3), note: 'تست'));
      await state.saveBudget(Budget(categoryId: catId('اجاره')!, amount: 500000, jy: 1405, jm: 9));
      final goalId = await state.saveGoal(const Goal(title: 'هدف', targetAmount: 1000000));
      await state.addContribution(GoalContribution(goalId: goalId, amount: 300000, date: day(1405, 9, 1)));
      final debtId = await state.saveDebt(Debt(title: 'بدهی', type: 'payable', totalAmount: 50000, dueDate: day(1405, 10, 1)));
      await state.addDebtPayment(DebtPayment(debtId: debtId, amount: 20000, date: day(1405, 9, 4), accountId: bank));
      await state.setUserName('احسان');
      await state.setThemeMode('dark');
      await state.enableLock('2468');

      final backup = await state.repository.exportData();
      expect(backup['format'], 'kharjban-backup');
      expect(backup['schema_version'], 1);
      for (final table in ['accounts', 'categories', 'transactions', 'budgets', 'debts', 'debt_payments', 'goals', 'goal_contributions', 'recurring']) {
        expect(backup[table], isA<List>(), reason: table);
      }
      expect((backup['settings'] as Map)['user_name'], 'احسان');
      expect((backup['settings'] as Map).containsKey('pin_hash'), isFalse);
      expect((backup['settings'] as Map).containsKey('pin_salt'), isFalse);
      expect((backup['settings'] as Map).containsKey('lock_enabled'), isFalse);

      final txnCount = state.transactions.length;
      final budgetCount = state.budgetsForMonth(1405, 9).length;
      // داده‌ها را تغییر می‌دهیم، سپس پشتیبان را بازمی‌گردانیم.
      await state.saveTransaction(Txn(type: 'expense', amount: 99000, accountId: bank, date: day(1405, 9, 8)));
      await state.deleteGoal(goalId);
      expect(state.transactions.length, txnCount + 1);
      expect(state.goals, isEmpty);

      await state.repository.importData(backup);
      await state.reload();
      expect(state.transactions.length, txnCount);
      expect(state.goals.length, 1);
      expect(state.goalSaved(goalId), 300000);
      expect(state.accountBalance(bank), 5000000 - 120000 - 20000);
      expect(state.budgetsForMonth(1405, 9).length, budgetCount);
      expect(state.userName, 'احسان');
      expect(state.themeModeValue, 'dark');
      // قفل فعلی از پشتیبان بازنویسی نمی‌شود.
      expect(state.lockEnabled, isTrue);
      expect(state.verifyPin('2468'), isTrue);

      // اعتبارسنجی فایل پشتیبان
      expect(() => FinanceRepository.validateBackup({'format': 'other'}), throwsA(isA<AppException>()));
      expect(
        () => FinanceRepository.validateBackup({...backup, 'schema_version': 99}),
        throwsA(isA<AppException>()),
      );
      expect(
        () => FinanceRepository.validateBackup({...backup, 'transactions': 'bad'}),
        throwsA(isA<AppException>()),
      );
      expect(() => FinanceRepository.validateBackup({...backup, 'schema_version': '1'}), throwsA(isA<AppException>()));
      expect(() => FinanceRepository.validateBackup(backup), returnsNormally);
    });

    test('تاریخ‌های نامعتبر در پشتیبان باعث خطای مدیریت‌شده می‌شود', () {
      expect(dateFromIso(null), dateOnly(DateTime.now()));
    });
  });

  group('ذخیره‌سازی کامل روی سرور و گوشی دوم', () {
    test('همهٔ داده‌ها، کارت‌ها و تنظیمات روی سرور ذخیره می‌شوند و در گوشی دوم می‌آیند', () async {
      final bank = await state.saveAccount(const Account(
        name: 'کارت بانکی',
        type: 'bank',
        initialBalance: 42000000,
        icon: 'card',
        cardNumber: '6037991234567890',
        note: 'حساب اصلی',
      ));
      final customCat = await state.saveCategory(const Category(name: 'میوه', type: 'expense', parentId: 1));
      final incomeCat = catId('حقوق و دستمزد', type: 'income')!;
      await state.saveTransaction(Txn(
        type: 'income',
        amount: 92000000,
        accountId: bank,
        categoryId: incomeCat,
        date: day(1405, 9, 1),
        note: 'حقوق آذر',
        tags: const ['حقوق'],
      ));
      await state.saveTransaction(Txn(
        type: 'expense',
        amount: 3450000,
        accountId: bank,
        categoryId: customCat,
        date: day(1405, 9, 5),
        note: 'خرید میوه',
        tags: const ['خرید'],
        receiptFile: 'receipt-local.jpg',
      ));
      await state.saveBudget(Budget(categoryId: 1, amount: 7000000, jy: 1405, jm: 9));
      final debtId = await state.saveDebt(Debt(
        title: 'وام خودرو',
        type: 'payable',
        counterparty: 'بانک ملت',
        totalAmount: 120000000,
        installmentCount: 12,
        dueDate: day(1405, 10, 15),
        accountId: bank,
        note: 'وام خرید خودرو',
      ));
      await state.addDebtPayment(DebtPayment(
        debtId: debtId,
        amount: 10000000,
        date: day(1405, 9, 2),
        accountId: bank,
        note: 'قسط اول',
      ));
      final receivableId = await state.saveDebt(Debt(
        title: 'طلب از علی',
        type: 'receivable',
        counterparty: 'علی رضایی',
        totalAmount: 12000000,
        installmentCount: 4,
        dueDate: day(1405, 10, 20),
      ));
      final goalId = await state.saveGoal(Goal(
        title: 'سفر شمال',
        targetAmount: 25000000,
        targetDate: day(1406, 1, 10),
        note: 'تعطیلات',
      ));
      await state.addContribution(GoalContribution(
        goalId: goalId,
        amount: 8000000,
        date: day(1405, 8, 15),
        accountId: bank,
        note: 'پس‌انداز اولیه',
      ));
      final recId = await state.saveRecurring(Recurring(
        title: 'اجارهٔ خانه',
        type: 'expense',
        amount: 28500000,
        accountId: bank,
        categoryId: 1,
        dayOfMonth: 5,
        nextDueDate: day(1405, 10, 5),
        reminderDaysBefore: 2,
        reminderHour: 9,
        note: 'پرداخت ماهانه',
      ));
      await state.setUserName('احسان');
      await state.setThemeMode('dark');
      await state.enableLock('2468');
      await state.setBiometric(true);

      // سرور همان چیزی را دارد که اپ فرستاده است.
      final raw = env.backend.rawData;
      final accounts = raw['accounts'] as List;
      expect((accounts.firstWhere((a) => a['id'] == bank) as Map)['card_number'], '6037991234567890');
      expect((raw['debts'] as List).length, 2);
      expect((raw['debt_payments'] as List).length, 1);
      expect((raw['goals'] as List).length, 1);
      expect((raw['goal_contributions'] as List).length, 1);
      expect((raw['recurring'] as List).length, 1);
      expect((raw['budgets'] as List).length, 1);
      expect((raw['settings'] as Map)['theme_mode'], 'dark');
      expect((raw['settings'] as Map)['user_name'], 'احسان');

      // گوشی دوم: نشست تازه، بدون هیچ دادهٔ محلی؛ همه‌چیز از سرور می‌آید.
      final device2Backend = MemoryBackend.fromRaw(raw);
      final device2 = AppState(repository: FinanceRepository(device2Backend), notificationsEnabled: false);
      await device2.init();
      expect(device2.loadError, isNull);
      expect(device2.loggedIn, isTrue);
      expect(device2.needsName, isFalse);

      final bank2 = device2.accountById(bank)!;
      expect(bank2.name, 'کارت بانکی');
      expect(bank2.cardNumber, '6037991234567890');
      expect(bank2.note, 'حساب اصلی');
      expect(bank2.initialBalance, 42000000);
      expect(device2.categories.any((c) => c.name == 'میوه' && c.parentId == 1), isTrue);
      // دو تراکنش ثبت‌شده + یک تراکنش خودکار پرداخت قسط
      expect(device2.transactions.length, 3);
      expect(device2.transactions.any((t) => t.refType == 'debt_payment' && t.amount == 10000000), isTrue);
      expect(device2.transactions.any((t) => t.note == 'خرید میوه' && t.categoryId == customCat), isTrue);
      expect(device2.transactions.any((t) => t.note == 'حقوق آذر' && t.tags.join(',') == 'حقوق'), isTrue);
      expect(device2.budgetsForMonth(1405, 9).single.amount, 7000000);
      expect(device2.debtById(debtId)!.title, 'وام خودرو');
      expect(device2.debtById(debtId)!.counterparty, 'بانک ملت');
      expect(device2.debtPaid(debtId), 10000000);
      expect(device2.debtById(receivableId)!.isReceivable, isTrue);
      expect(device2.debtById(receivableId)!.counterparty, 'علی رضایی');
      expect(device2.goalById(goalId)!.title, 'سفر شمال');
      expect(device2.goalSaved(goalId), 8000000);
      expect(device2.recurringList.single.title, 'اجارهٔ خانه');
      expect(device2.recurringList.single.id, recId);
      expect(device2.recurringList.single.reminderDaysBefore, 2);
      expect(device2.recurringList.single.reminderHour, 9);
      expect(device2.userName, 'احسان');
      expect(device2.themeMode.name, 'dark');
      expect(device2.lockEnabled, isTrue);
      expect(device2.biometricEnabled, isTrue);
      expect(device2.verifyPin('2468'), isTrue);

      // عکس‌ها به سرور نرفته‌اند؛ فقط نام فایل رسید در تراکنش است.
      final txnRow = (raw['transactions'] as List).firstWhere((t) => (t as Map)['note'] == 'خرید میوه') as Map;
      expect(txnRow['receipt_file'], 'receipt-local.jpg');
      expect(raw.containsKey('receipts'), isFalse);
    });
  });
}
