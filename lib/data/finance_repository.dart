import 'dart:math' as math;

import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;

import 'app_database.dart';
import 'models.dart';
import '../core/utils/jalali.dart';
import '../core/utils/validators.dart';

class AppData {
  const AppData({
    required this.accounts,
    required this.categories,
    required this.txns,
    required this.budgets,
    required this.debts,
    required this.debtPayments,
    required this.goals,
    required this.contributions,
    required this.recurring,
    required this.settings,
  });

  final List<Account> accounts;
  final List<Category> categories;
  final List<Txn> txns;
  final List<Budget> budgets;
  final List<Debt> debts;
  final List<DebtPayment> debtPayments;
  final List<Goal> goals;
  final List<GoalContribution> contributions;
  final List<Recurring> recurring;
  final Map<String, String> settings;
}

/// همهٔ عملیات پایگاه داده در یک جا؛ رابط بین SQLite و وضعیت برنامه.
class FinanceRepository {
  FinanceRepository(this.db);

  final AppDatabase db;

  static const List<String> _dataTables = [
    'accounts',
    'categories',
    'transactions',
    'budgets',
    'debts',
    'debt_payments',
    'goals',
    'goal_contributions',
    'recurring',
  ];

  static const Set<String> _sensitiveSettings = {
    'lock_enabled',
    'pin_hash',
    'pin_salt',
    'pin_length',
    'biometric_enabled',
  };

  Future<void> init() async {
    await db.database;
  }

  Future<AppData> loadAll() async {
    final d = await db.database;
    final results = await Future.wait([
      d.query('accounts', orderBy: 'archived ASC, id ASC'),
      d.query('categories', orderBy: 'sort_order ASC, id ASC'),
      d.query('transactions', orderBy: 'date DESC, id DESC'),
      d.query('budgets', orderBy: 'jy DESC, jm DESC, id DESC'),
      d.query('debts', orderBy: 'archived ASC, due_date ASC, id DESC'),
      d.query('debt_payments', orderBy: 'date DESC, id DESC'),
      d.query('goals', orderBy: 'archived ASC, id DESC'),
      d.query('goal_contributions', orderBy: 'date DESC, id DESC'),
      d.query('recurring', orderBy: 'active DESC, next_due_date ASC, id DESC'),
      d.query('settings'),
    ]);
    return AppData(
      accounts: results[0].map(Account.fromMap).toList(),
      categories: results[1].map(Category.fromMap).toList(),
      txns: results[2].map(Txn.fromMap).toList(),
      budgets: results[3].map(Budget.fromMap).toList(),
      debts: results[4].map(Debt.fromMap).toList(),
      debtPayments: results[5].map(DebtPayment.fromMap).toList(),
      goals: results[6].map(Goal.fromMap).toList(),
      contributions: results[7].map(GoalContribution.fromMap).toList(),
      recurring: results[8].map(Recurring.fromMap).toList(),
      settings: {
        for (final row in results[9]) row['key'] as String: row['value'] as String,
      },
    );
  }

  // -------------------------------------------------------------------------
  // تنظیمات
  // -------------------------------------------------------------------------

  Future<void> setSetting(String key, String? value) async {
    final d = await db.database;
    if (value == null) {
      await d.delete('settings', where: 'key = ?', whereArgs: [key]);
    } else {
      await d.insert(
        'settings',
        {'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  // -------------------------------------------------------------------------
  // حساب‌ها
  // -------------------------------------------------------------------------

  Future<int> saveAccount(Account account) async {
    final d = await db.database;
    if (account.name.trim().isEmpty) throw const AppException('نام حساب را وارد کنید.');
    if (account.id == null) {
      return d.insert('accounts', account.toMap(includeId: false)..remove('id'));
    }
    await d.update('accounts', account.toMap(includeId: false), where: 'id = ?', whereArgs: [account.id]);
    return account.id!;
  }

  Future<void> deleteAccount(int id) async {
    final d = await db.database;
    final tx = await d.query(
      'transactions',
      columns: ['id'],
      where: 'account_id = ? OR to_account_id = ?',
      whereArgs: [id, id],
      limit: 1,
    );
    if (tx.isNotEmpty) {
      throw const AppException('این حساب در تراکنش‌ها استفاده شده است؛ برای حذف، ابتدا تراکنش‌ها را جابه‌جا یا حذف کنید.');
    }
    final rec = await d.query('recurring', columns: ['id'], where: 'account_id = ?', whereArgs: [id], limit: 1);
    if (rec.isNotEmpty) {
      throw const AppException('این حساب در تراکنش‌های تکرارشونده استفاده شده است.');
    }
    final dp = await d.query('debt_payments', columns: ['id'], where: 'account_id = ?', whereArgs: [id], limit: 1);
    if (dp.isNotEmpty) {
      throw const AppException('این حساب در پرداخت اقساط استفاده شده است.');
    }
    final debts = await d.query('debts', columns: ['id'], where: 'account_id = ?', whereArgs: [id], limit: 1);
    if (debts.isNotEmpty) {
      throw const AppException('این حساب به یک بدهی یا طلب متصل است.');
    }
    await d.delete('accounts', where: 'id = ?', whereArgs: [id]);
  }

  // -------------------------------------------------------------------------
  // دسته‌بندی‌ها
  // -------------------------------------------------------------------------

  Future<int> saveCategory(Category category) async {
    final d = await db.database;
    if (category.name.trim().isEmpty) throw const AppException('نام دسته را وارد کنید.');
    if (category.parentId != null) {
      if (category.parentId == category.id) {
        throw const AppException('دسته نمی‌تواند والد خودش باشد.');
      }
      final parent = await d.query('categories', where: 'id = ?', whereArgs: [category.parentId], limit: 1);
      if (parent.isEmpty) throw const AppException('دستهٔ والد پیدا نشد.');
      if (parent.first['type'] != category.type) {
        throw const AppException('دستهٔ والد باید هم‌نوع همین دسته باشد.');
      }
      if (category.id != null) {
        final kids = await d.query('categories', columns: ['id'], where: 'parent_id = ?', whereArgs: [category.id], limit: 1);
        if (kids.isNotEmpty) throw const AppException('دسته‌ای که زیرمجموعه دارد نمی‌تواند زیرمجموعهٔ دستهٔ دیگری شود.');
      }
    }
    if (category.id == null) {
      return d.insert('categories', category.toMap(includeId: false)..remove('id'));
    }
    await d.update('categories', category.toMap(includeId: false), where: 'id = ?', whereArgs: [category.id]);
    return category.id!;
  }

  Future<void> deleteCategory(int id) async {
    final d = await db.database;
    final kids = await d.query('categories', columns: ['id'], where: 'parent_id = ?', whereArgs: [id], limit: 1);
    if (kids.isNotEmpty) throw const AppException('ابتدا زیرمجموعه‌های این دسته را حذف یا جابه‌جا کنید.');
    final tx = await d.query('transactions', columns: ['id'], where: 'category_id = ?', whereArgs: [id], limit: 1);
    if (tx.isNotEmpty) throw const AppException('این دسته در تراکنش‌ها استفاده شده است و قابل حذف نیست.');
    final rec = await d.query('recurring', columns: ['id'], where: 'category_id = ?', whereArgs: [id], limit: 1);
    if (rec.isNotEmpty) throw const AppException('این دسته در تراکنش‌های تکرارشونده استفاده شده است.');
    await d.delete('categories', where: 'id = ?', whereArgs: [id]);
  }

  // -------------------------------------------------------------------------
  // تراکنش‌ها
  // -------------------------------------------------------------------------

  Future<int> saveTransaction(Txn txn) async {
    final d = await db.database;
    if (txn.amount <= 0) throw const AppException('مبلغ باید بیشتر از صفر باشد.');
    if (txn.isTransfer) {
      if (txn.toAccountId == null) throw const AppException('حساب مقصد را انتخاب کنید.');
      if (txn.toAccountId == txn.accountId) throw const AppException('حساب مبدأ و مقصد نباید یکی باشند.');
    }
    final map = txn.toMap(includeId: false)..remove('id');
    if (txn.isTransfer) {
      map['category_id'] = null;
    }
    if (txn.id == null) {
      return d.insert('transactions', map);
    }
    await d.update('transactions', map, where: 'id = ?', whereArgs: [txn.id]);
    return txn.id!;
  }

  Future<void> deleteTransaction(int id) async {
    final d = await db.database;
    await d.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }

  // -------------------------------------------------------------------------
  // بودجه‌ها
  // -------------------------------------------------------------------------

  Future<int> saveBudget(Budget budget) async {
    final d = await db.database;
    if (budget.amount <= 0) throw const AppException('مبلغ بودجه باید بیشتر از صفر باشد.');
    final existing = await d.query(
      'budgets',
      where: 'category_id = ? AND jy = ? AND jm = ? AND id != ?',
      whereArgs: [budget.categoryId, budget.jy, budget.jm, budget.id ?? -1],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      final id = existing.first['id'] as int;
      await d.update('budgets', {'amount': budget.amount}, where: 'id = ?', whereArgs: [id]);
      return id;
    }
    if (budget.id == null) {
      return d.insert('budgets', budget.toMap(includeId: false)..remove('id'));
    }
    await d.update('budgets', budget.toMap(includeId: false), where: 'id = ?', whereArgs: [budget.id]);
    return budget.id!;
  }

  Future<void> deleteBudget(int id) async {
    final d = await db.database;
    await d.delete('budgets', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> copyBudgets(int fromJy, int fromJm, int toJy, int toJm) async {
    final d = await db.database;
    final source = await d.query('budgets', where: 'jy = ? AND jm = ?', whereArgs: [fromJy, fromJm]);
    var count = 0;
    for (final row in source) {
      final existing = await d.query(
        'budgets',
        columns: ['id'],
        where: 'category_id = ? AND jy = ? AND jm = ?',
        whereArgs: [row['category_id'], toJy, toJm],
        limit: 1,
      );
      if (existing.isNotEmpty) continue;
      await d.insert('budgets', {
        'category_id': row['category_id'],
        'amount': row['amount'],
        'jy': toJy,
        'jm': toJm,
      });
      count++;
    }
    return count;
  }

  // -------------------------------------------------------------------------
  // بدهی‌ها و اقساط
  // -------------------------------------------------------------------------

  Future<int> saveDebt(Debt debt) async {
    final d = await db.database;
    if (debt.title.trim().isEmpty) throw const AppException('عنوان بدهی یا طلب را وارد کنید.');
    if (debt.totalAmount <= 0) throw const AppException('مبلغ کل باید بیشتر از صفر باشد.');
    if (debt.id == null) {
      return d.insert('debts', debt.toMap(includeId: false)..remove('id'));
    }
    await d.update('debts', debt.toMap(includeId: false), where: 'id = ?', whereArgs: [debt.id]);
    return debt.id!;
  }

  Future<void> deleteDebt(int id) async {
    final d = await db.database;
    await d.transaction((txn) async {
      final payments = await txn.query('debt_payments', columns: ['id'], where: 'debt_id = ?', whereArgs: [id]);
      for (final row in payments) {
        await txn.delete('transactions', where: 'ref_type = ? AND ref_id = ?', whereArgs: ['debt_payment', row['id']]);
      }
      await txn.delete('debts', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<int> addDebtPayment(DebtPayment payment) async {
    final d = await db.database;
    if (payment.amount <= 0) throw const AppException('مبلغ قسط باید بیشتر از صفر باشد.');
    return d.transaction((txn) async {
      final rows = await txn.query('debts', where: 'id = ?', whereArgs: [payment.debtId], limit: 1);
      if (rows.isEmpty) throw const AppException('بدهی/طلب پیدا نشد.');
      final debt = Debt.fromMap(rows.first);
      final id = await txn.insert('debt_payments', payment.toMap(includeId: false)..remove('id'));
      if (payment.accountId != null) {
        final isReceivable = debt.isReceivable;
        final type = isReceivable ? 'income' : 'expense';
        final catName = isReceivable ? 'دریافت طلب' : 'بدهی و اقساط';
        final cats = await txn.query(
          'categories',
          columns: ['id'],
          where: 'name = ? AND type = ?',
          whereArgs: [catName, type],
          limit: 1,
        );
        final linked = Txn(
          type: type,
          amount: payment.amount,
          accountId: payment.accountId!,
          categoryId: cats.isEmpty ? null : cats.first['id'] as int,
          date: payment.date,
          note: '${isReceivable ? 'دریافت قسط' : 'پرداخت قسط'} «${debt.title}»${payment.note == null || payment.note!.trim().isEmpty ? '' : ' — ${payment.note!.trim()}'}',
          tags: const ['اقساط'],
          refType: 'debt_payment',
          refId: id,
        );
        await txn.insert('transactions', linked.toMap(includeId: false)..remove('id'));
      }
      return id;
    });
  }

  Future<void> deleteDebtPayment(int id) async {
    final d = await db.database;
    await d.transaction((txn) async {
      await txn.delete('transactions', where: 'ref_type = ? AND ref_id = ?', whereArgs: ['debt_payment', id]);
      await txn.delete('debt_payments', where: 'id = ?', whereArgs: [id]);
    });
  }

  // -------------------------------------------------------------------------
  // اهداف پس‌انداز
  // -------------------------------------------------------------------------

  Future<int> saveGoal(Goal goal) async {
    final d = await db.database;
    if (goal.title.trim().isEmpty) throw const AppException('عنوان هدف را وارد کنید.');
    if (goal.targetAmount <= 0) throw const AppException('مبلغ هدف باید بیشتر از صفر باشد.');
    if (goal.id == null) {
      return d.insert('goals', goal.toMap(includeId: false)..remove('id'));
    }
    await d.update('goals', goal.toMap(includeId: false), where: 'id = ?', whereArgs: [goal.id]);
    return goal.id!;
  }

  Future<void> deleteGoal(int id) async {
    final d = await db.database;
    await d.delete('goals', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> addContribution(GoalContribution contribution) async {
    final d = await db.database;
    if (contribution.amount <= 0) throw const AppException('مبلغ پس‌انداز باید بیشتر از صفر باشد.');
    return d.insert('goal_contributions', contribution.toMap(includeId: false)..remove('id'));
  }

  Future<void> deleteContribution(int id) async {
    final d = await db.database;
    await d.delete('goal_contributions', where: 'id = ?', whereArgs: [id]);
  }

  // -------------------------------------------------------------------------
  // تراکنش‌های تکرارشونده
  // -------------------------------------------------------------------------

  Future<int> saveRecurring(Recurring recurring) async {
    final d = await db.database;
    if (recurring.title.trim().isEmpty) throw const AppException('عنوان را وارد کنید.');
    if (recurring.amount <= 0) throw const AppException('مبلغ باید بیشتر از صفر باشد.');
    final map = recurring.toMap(includeId: false)..remove('id');
    if (recurring.id == null) return d.insert('recurring', map);
    await d.update('recurring', map, where: 'id = ?', whereArgs: [recurring.id]);
    return recurring.id!;
  }

  Future<void> deleteRecurring(int id) async {
    final d = await db.database;
    await d.update('transactions', {'recurring_id': null}, where: 'recurring_id = ?', whereArgs: [id]);
    await d.delete('recurring', where: 'id = ?', whereArgs: [id]);
  }

  /// ثبت یک قسط/حقوق سررسیدشده به‌عنوان تراکنش و جلو بردن سررسید بعدی.
  Future<int> postRecurring(Recurring recurring, DateTime date) async {
    final d = await db.database;
    if (recurring.id == null) throw const AppException('تراکنش تکرارشونده ذخیره نشده است.');
    return d.transaction((txn) async {
      final map = Txn(
        type: recurring.type,
        amount: recurring.amount,
        accountId: recurring.accountId,
        categoryId: recurring.categoryId,
        date: date,
        note: recurring.note == null || recurring.note!.trim().isEmpty
            ? recurring.title.trim()
            : '${recurring.title.trim()} — ${recurring.note!.trim()}',
        tags: const ['تکرارشونده'],
        recurringId: recurring.id,
        refType: 'recurring',
        refId: recurring.id,
      ).toMap(includeId: false)
        ..remove('id');
      final id = await txn.insert('transactions', map);
      final next = addMonthsClamped(recurring.nextDueDate, 1);
      await txn.update(
        'recurring',
        {'next_due_date': isoFromDate(next), 'day_of_month': next.day},
        where: 'id = ?',
        whereArgs: [recurring.id],
      );
      return id;
    });
  }

  /// رد کردن این سررسید بدون ثبت تراکنش.
  Future<void> skipRecurring(Recurring recurring) async {
    if (recurring.id == null) return;
    final d = await db.database;
    final next = addMonthsClamped(recurring.nextDueDate, 1);
    await d.update(
      'recurring',
      {'next_due_date': isoFromDate(next), 'day_of_month': next.day},
      where: 'id = ?',
      whereArgs: [recurring.id],
    );
  }

  // -------------------------------------------------------------------------
  // پشتیبان‌گیری
  // -------------------------------------------------------------------------

  /// داده‌های خام همهٔ جدول‌ها برای پشتیبان JSON. تنظیمات امنیتی خارج از پشتیبان‌اند.
  Future<Map<String, dynamic>> exportData() async {
    final d = await db.database;
    final data = <String, dynamic>{
      'format': 'hesabdar-backup',
      'schema_version': AppDatabase.schemaVersion,
      'exported_at': DateTime.now().toIso8601String(),
    };
    for (final table in _dataTables) {
      data[table] = await d.query(table, orderBy: 'id ASC');
    }
    final settingsRows = await d.query('settings');
    data['settings'] = {
      for (final row in settingsRows)
        if (!_sensitiveSettings.contains(row['key'])) row['key'] as String: row['value'] as String,
    };
    return data;
  }

  /// اعتبارسنجی سبک فایل پشتیبان پیش از بازیابی.
  static void validateBackup(Map<String, dynamic> data) {
    if (data['format'] != 'hesabdar-backup') {
      throw const AppException('این فایل، پشتیبان معتبر حساب‌دار نیست.');
    }
    final version = data['schema_version'];
    if (version is! int || version > AppDatabase.schemaVersion) {
      throw const AppException('نسخهٔ این پشتیبان با برنامه سازگار نیست.');
    }
    for (final table in _dataTables) {
      if (data[table] is! List) {
        throw const AppException('ساختار فایل پشتیبان ناقص است.');
      }
    }
  }

  /// جایگزینی کامل داده‌های فعلی با داده‌های پشتیبان (در یک تراکنش).
  Future<void> importData(Map<String, dynamic> data) async {
    validateBackup(data);
    final d = await db.database;
    final tables = Map<String, dynamic>.from(data);
    await d.transaction((txn) async {
      // ریشه‌های دسته‌ها اول جدا می‌شوند تا محدودیت کلید خارجیِ خودارجاع هنگام حذف نقض نشود.
      await txn.update('categories', {'parent_id': null});
      for (final table in [
        'goal_contributions',
        'goals',
        'debt_payments',
        'debts',
        'budgets',
        'transactions',
        'recurring',
        'categories',
        'accounts',
      ]) {
        await txn.delete(table);
      }
      // حساب‌ها
      for (final row in (tables['accounts'] as List)) {
        await txn.insert('accounts', _cleanRow(row, const {
          'id', 'name', 'type', 'initial_balance', 'color', 'icon', 'card_number', 'note', 'archived', 'created_at',
        }), conflictAlgorithm: ConflictAlgorithm.replace);
      }
      // دسته‌ها: ابتدا ریشه‌ها، سپس زیرمجموعه‌ها (کلید خارجی)
      final cats = (tables['categories'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      cats.sort((a, b) {
        final ap = a['parent_id'] == null ? 0 : 1;
        final bp = b['parent_id'] == null ? 0 : 1;
        if (ap != bp) return ap.compareTo(bp);
        return ((a['id'] as num?) ?? 0).compareTo((b['id'] as num?) ?? 0);
      });
      for (final row in cats) {
        await txn.insert('categories', _cleanRow(row, const {
          'id', 'name', 'type', 'parent_id', 'icon', 'color', 'archived', 'sort_order', 'created_at',
        }), conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in (tables['transactions'] as List)) {
        await txn.insert('transactions', _cleanRow(row, const {
          'id', 'type', 'amount', 'account_id', 'to_account_id', 'category_id', 'date', 'note', 'tags',
          'receipt_file', 'recurring_id', 'ref_type', 'ref_id', 'created_at',
        }), conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in (tables['budgets'] as List)) {
        await txn.insert('budgets', _cleanRow(row, const {'id', 'category_id', 'amount', 'jy', 'jm'}),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in (tables['debts'] as List)) {
        await txn.insert('debts', _cleanRow(row, const {
          'id', 'title', 'type', 'counterparty', 'total_amount', 'installment_count', 'due_date', 'account_id', 'note', 'archived', 'created_at',
        }), conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in (tables['debt_payments'] as List)) {
        await txn.insert('debt_payments', _cleanRow(row, const {
          'id', 'debt_id', 'amount', 'date', 'account_id', 'note', 'created_at',
        }), conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in (tables['goals'] as List)) {
        await txn.insert('goals', _cleanRow(row, const {
          'id', 'title', 'target_amount', 'target_date', 'color', 'icon', 'note', 'archived', 'created_at',
        }), conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in (tables['goal_contributions'] as List)) {
        await txn.insert('goal_contributions', _cleanRow(row, const {
          'id', 'goal_id', 'amount', 'date', 'account_id', 'note', 'created_at',
        }), conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in (tables['recurring'] as List)) {
        await txn.insert('recurring', _cleanRow(row, const {
          'id', 'title', 'type', 'amount', 'account_id', 'category_id', 'day_of_month', 'next_due_date',
          'reminder_enabled', 'reminder_days_before', 'reminder_hour', 'active', 'note', 'created_at',
        }), conflictAlgorithm: ConflictAlgorithm.replace);
      }
      // تنظیمات ظاهری/پروفایل؛ تنظیمات قفل هرگز از پشتیبان بازیابی نمی‌شود.
      final importedSettings = tables['settings'];
      if (importedSettings is Map) {
        for (final entry in importedSettings.entries) {
          final key = entry.key.toString();
          if (_sensitiveSettings.contains(key)) continue;
          if (key == 'theme_mode' || key == 'user_name') {
            await txn.insert('settings', {'key': key, 'value': entry.value.toString()},
                conflictAlgorithm: ConflictAlgorithm.replace);
          }
        }
      }
    });
  }

  static Map<String, Object?> _cleanRow(dynamic raw, Set<String> allowed) {
    final map = Map<String, dynamic>.from(raw as Map);
    final result = <String, Object?>{};
    for (final key in allowed) {
      if (!map.containsKey(key)) continue;
      final value = map[key];
      result[key] = value is bool ? (value ? 1 : 0) : value;
    }
    return result;
  }

  // -------------------------------------------------------------------------
  // کمکی‌ها
  // -------------------------------------------------------------------------

  /// افزودن ماه با محدودکردن روز به آخرین روز ماه مقصد.
  static DateTime addMonthsClamped(DateTime date, int months) {
    final total = date.year * 12 + (date.month - 1) + months;
    final y = total ~/ 12;
    final m = total % 12 + 1;
    final lastDay = DateTime(y, m + 1, 0).day;
    return DateTime(y, m, math.min(date.day, lastDay));
  }
}
