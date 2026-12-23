import 'dart:async';
import 'dart:math' as math;

import '../core/utils/jalali.dart';
import '../core/utils/validators.dart';
import '../services/api_client.dart';
import 'models.dart';
import 'seed_data.dart';

class AppData {
  const AppData({
    required this.accounts,
    required this.categories,
    required this.txns,
    required this.budgets,
    required this.debts,
    required this.debtPayments,
    required this.debtEntries,
    required this.goals,
    required this.goalItems,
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
  final List<DebtEntry> debtEntries;
  final List<Goal> goals;
  final List<GoalItem> goalItems;
  final List<GoalContribution> contributions;
  final List<Recurring> recurring;
  final Map<String, String> settings;
}

/// همهٔ عملیات داده‌ها در یک جا؛ داده‌ها روی سرور آنلاین ذخیره می‌شوند.
///
/// برنامه هیچ پایگاه دادهٔ محلی ندارد. پس از هر تغییر، نسخهٔ کامل داده‌های کاربر
/// با API به سرور فرستاده می‌شود و سرور آن را در دیتابیس نگه می‌دارد.
class FinanceRepository {
  FinanceRepository(this.backend);

  final ApiBackend backend;

  static const int schemaVersion = 1;
  static const String backupFormat = 'kharjban-backup';

  static const List<String> dataTables = [
    'accounts',
    'categories',
    'transactions',
    'budgets',
    'debts',
    'debt_payments',
    'debt_entries',
    'goals',
    'goal_items',
    'goal_contributions',
    'recurring',
  ];

  /// جدول‌هایی که فایل‌های پشتیبان قدیمی همیشه دارند.
  static const List<String> legacyTables = [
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

  Map<String, List<Map<String, dynamic>>> _tables = _emptyTables();
  Map<String, String> _settings = {};
  bool _loaded = false;
  bool _syncing = false;
  String? _lastSyncError;
  String? _remoteUpdatedAt;
  bool _locked = false;
  final List<Completer<void>> _lockWaiters = [];

  bool get syncing => _syncing;
  String? get lastSyncError => _lastSyncError;
  bool get loaded => _loaded;

  /// تغییرها پشت سر هم انجام می‌شوند تا دو ذخیرهٔ هم‌زمان دادهٔ هم را پاک نکنند.
  Future<T> _serialized<T>(Future<T> Function() action) async {
    if (_locked) {
      final wait = Completer<void>();
      _lockWaiters.add(wait);
      await wait.future;
    } else {
      _locked = true;
    }
    try {
      return await action();
    } finally {
      if (_lockWaiters.isNotEmpty) {
        // قفل مستقیم به نفر بعدی می‌رسد؛ _locked در همین حالت می‌ماند.
        _lockWaiters.removeAt(0).complete();
      } else {
        _locked = false;
      }
    }
  }

  static Map<String, List<Map<String, dynamic>>> _emptyTables() =>
      {for (final t in dataTables) t: <Map<String, dynamic>>[]};

  Future<void> init() async {
    // داده‌ای روی گوشی نگه داشته نمی‌شود؛ بارگذاری از سرور در loadAll انجام می‌شود.
  }

  void clear() {
    _tables = _emptyTables();
    _settings = {};
    _loaded = false;
    _lastSyncError = null;
    _remoteUpdatedAt = null;
  }

  Future<AppData> loadAll() async {
    if (!_loaded) {
      await _fetchInto();
      _loaded = true;
      final isEmpty = dataTables.every((t) => _tables[t]!.isEmpty);
      if (isEmpty) {
        _seedDefaults();
        await _push();
      }
    }
    return _toAppData();
  }

  /// گرفتن دوبارهٔ داده‌ها از سرور (برای همگام‌سازی بین گوشی‌ها).
  Future<void> refresh() => _serialized(() async {
        await _fetchInto();
        _loaded = true;
      });

  Future<void> _fetchInto() async {
    final remote = await _call(() => backend.fetchData());
    _applyRemote(remote);
  }

  void _applyRemote(Map<String, dynamic> remote) {
    for (final t in dataTables) {
      final list = remote[t];
      _tables[t] = list is List
          ? list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[];
    }
    final s = remote['settings'];
    _settings = s is Map ? {for (final e in s.entries) e.key.toString(): e.value.toString()} : {};
    final updated = remote['updated_at'];
    _remoteUpdatedAt = updated is String && updated.isNotEmpty ? updated : null;
  }

  void _seedDefaults() {
    final now = DateTime.now().toIso8601String();
    _tables['accounts']!.add({
      'id': 1,
      'name': 'نقد',
      'type': 'cash',
      'initial_balance': 0,
      'color': 0xFF0E7C72,
      'icon': 'cash',
      'card_number': null,
      'note': null,
      'archived': 0,
      'created_at': now,
    });
    var order = 0;
    for (final c in seedCategories) {
      _tables['categories']!.add({
        'id': c.id,
        'name': c.name,
        'type': c.type,
        'parent_id': c.parentId,
        'icon': c.icon,
        'color': c.color,
        'archived': 0,
        'sort_order': order++,
        'created_at': now,
      });
    }
    _settings = {'theme_mode': 'system'};
  }

  AppData _toAppData() {
    List<Map<String, Object?>> sorted(String table, int Function(Map<String, dynamic> a, Map<String, dynamic> b) cmp) {
      final rows = [for (final r in _tables[table]!) Map<String, Object?>.from(r)];
      rows.sort(cmp);
      return rows;
    }

    int byId(Map<String, dynamic> a, Map<String, dynamic> b) =>
        ((a['id'] as num?) ?? 0).compareTo((b['id'] as num?) ?? 0);

    return AppData(
      accounts: sorted('accounts', (a, b) {
        final c = ((a['archived'] as num?) ?? 0).compareTo((b['archived'] as num?) ?? 0);
        return c != 0 ? c : byId(a, b);
      }).map(Account.fromMap).toList(),
      categories: sorted('categories', (a, b) {
        final c = ((a['sort_order'] as num?) ?? 0).compareTo((b['sort_order'] as num?) ?? 0);
        return c != 0 ? c : byId(a, b);
      }).map(Category.fromMap).toList(),
      txns: sorted('transactions', (a, b) {
        final c = (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString());
        return c != 0 ? c : -byId(a, b);
      }).map(Txn.fromMap).toList(),
      budgets: sorted('budgets', (a, b) {
        var c = ((b['jy'] as num?) ?? 0).compareTo((a['jy'] as num?) ?? 0);
        if (c == 0) c = ((b['jm'] as num?) ?? 0).compareTo((a['jm'] as num?) ?? 0);
        return c != 0 ? c : -byId(a, b);
      }).map(Budget.fromMap).toList(),
      debts: sorted('debts', (a, b) {
        final c = ((a['archived'] as num?) ?? 0).compareTo((b['archived'] as num?) ?? 0);
        if (c != 0) return c;
        final d = (a['due_date'] ?? '').toString().compareTo((b['due_date'] ?? '').toString());
        return d != 0 ? d : -byId(a, b);
      }).map(Debt.fromMap).toList(),
      debtPayments: sorted('debt_payments', (a, b) {
        final c = (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString());
        return c != 0 ? c : -byId(a, b);
      }).map(DebtPayment.fromMap).toList(),
      debtEntries: sorted('debt_entries', (a, b) {
        final c = (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString());
        return c != 0 ? c : -byId(a, b);
      }).map(DebtEntry.fromMap).toList(),
      goals: sorted('goals', (a, b) {
        final c = ((a['archived'] as num?) ?? 0).compareTo((b['archived'] as num?) ?? 0);
        return c != 0 ? c : -byId(a, b);
      }).map(Goal.fromMap).toList(),
      goalItems: sorted('goal_items', byId).map(GoalItem.fromMap).toList(),
      contributions: sorted('goal_contributions', (a, b) {
        final c = (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString());
        return c != 0 ? c : -byId(a, b);
      }).map(GoalContribution.fromMap).toList(),
      recurring: sorted('recurring', (a, b) {
        final c = ((b['active'] as num?) ?? 0).compareTo((a['active'] as num?) ?? 0);
        if (c != 0) return c;
        final d = (a['next_due_date'] ?? '').toString().compareTo((b['next_due_date'] ?? '').toString());
        return d != 0 ? d : -byId(a, b);
      }).map(Recurring.fromMap).toList(),
      settings: Map<String, String>.from(_settings),
    );
  }

  // -------------------------------------------------------------------------
  // همگام‌سازی با سرور
  // -------------------------------------------------------------------------

  Future<T> _call<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on ApiException catch (e) {
      throw AppException(e.message);
    }
  }

  Future<void> _push() async {
    _syncing = true;
    try {
      final updatedAt = await backend.pushData(
        {for (final t in dataTables) t: _tables[t]!},
        Map<String, String>.from(_settings),
        baseUpdatedAt: _remoteUpdatedAt,
      );
      _remoteUpdatedAt = updatedAt;
      _lastSyncError = null;
    } on ApiException catch (e) {
      _lastSyncError = e.message;
      if (e.status == 409) rethrow;
      throw AppException(e.message);
    } finally {
      _syncing = false;
    }
  }

  Map<String, List<Map<String, dynamic>>> _copyTables(Map<String, List<Map<String, dynamic>>> source) => {
        for (final t in dataTables) t: [for (final r in source[t]!) Map<String, dynamic>.from(r)],
      };

  /// تغییر را روی یک نسخهٔ موقت انجام می‌دهد، به سرور می‌فرستد و در صورت موفقیت جایگزین می‌کند.
  ///
  /// اگر سرور تشخیص دهد دستگاه دیگری داده را عوض کرده (کد ۴۰۹)، دادهٔ تازه گرفته می‌شود
  /// و همان تغییر دوباره روی دادهٔ تازه اعمال و فرستاده می‌شود تا تغییری از بین نرود.
  Future<T> _transact<T>(T Function() action) => _serialized(() async {
        final oldTables = _tables;
        final oldSettings = _settings;

        Future<T> applyOnBase(Map<String, List<Map<String, dynamic>>> baseTables, Map<String, String> baseSettings) async {
          _tables = _copyTables(baseTables);
          _settings = Map<String, String>.from(baseSettings);
          final result = action();
          await _push();
          return result;
        }

        try {
          return await applyOnBase(oldTables, oldSettings);
        } on ApiException catch (e) {
          if (e.status != 409) {
            _tables = oldTables;
            _settings = oldSettings;
            throw AppException(e.message);
          }
        } catch (_) {
          _tables = oldTables;
          _settings = oldSettings;
          rethrow;
        }

        // تعارض با دستگاه دیگر: دادهٔ تازه را می‌گیریم و تغییر را دوباره اعمال می‌کنیم.
        try {
          await _fetchInto();
          final freshTables = _tables;
          final freshSettings = _settings;
          return await applyOnBase(freshTables, freshSettings);
        } catch (err) {
          _tables = oldTables;
          _settings = oldSettings;
          if (err is ApiException) throw AppException(err.message);
          rethrow;
        }
      });

  int _nextId(String table) {
    var max = 0;
    for (final r in _tables[table]!) {
      final id = (r['id'] as num?)?.toInt() ?? 0;
      if (id > max) max = id;
    }
    return max + 1;
  }

  int _indexOf(String table, int id) =>
      _tables[table]!.indexWhere((r) => (r['id'] as num?)?.toInt() == id);

  Map<String, dynamic>? _row(String table, int id) {
    final i = _indexOf(table, id);
    return i < 0 ? null : _tables[table]![i];
  }

  void _insert(String table, Map<String, Object?> map) {
    _tables[table]!.add(Map<String, dynamic>.from(map)..remove('__id_only'));
  }

  void _update(String table, int id, Map<String, Object?> map) {
    final i = _indexOf(table, id);
    if (i < 0) return;
    final row = Map<String, dynamic>.from(map)..['id'] = id;
    _tables[table]![i] = row;
  }

  void _delete(String table, int id) {
    _tables[table]!.removeWhere((r) => (r['id'] as num?)?.toInt() == id);
  }

  // -------------------------------------------------------------------------
  // تنظیمات
  // -------------------------------------------------------------------------

  Future<void> setSetting(String key, String? value) => setSettings({key: value});

  /// چند تنظیم را با یک درخواست و به‌صورت یکجا ذخیره می‌کند (مثلاً همهٔ تنظیمات قفل).
  Future<void> setSettings(Map<String, String?> changes) async {
    await _transact(() {
      for (final e in changes.entries) {
        if (e.value == null) {
          _settings.remove(e.key);
        } else {
          _settings[e.key] = e.value!;
        }
      }
    });
  }

  // -------------------------------------------------------------------------
  // حساب‌ها
  // -------------------------------------------------------------------------

  Future<int> saveAccount(Account account) async {
    if (account.name.trim().isEmpty) throw const AppException('نام حساب را وارد کنید.');
    return _transact(() {
      final map = account.toMap(includeId: false);
      if (account.id == null) {
        final id = _nextId('accounts');
        _insert('accounts', map..['id'] = id);
        return id;
      }
      _update('accounts', account.id!, map);
      return account.id!;
    });
  }

  Future<void> deleteAccount(int id) async {
    final usedInTxn = _tables['transactions']!.any(
      (r) => (r['account_id'] as num?)?.toInt() == id || (r['to_account_id'] as num?)?.toInt() == id,
    );
    if (usedInTxn) {
      throw const AppException('این حساب در تراکنش‌ها استفاده شده است؛ برای حذف، ابتدا تراکنش‌ها را جابه‌جا یا حذف کنید.');
    }
    if (_tables['recurring']!.any((r) => (r['account_id'] as num?)?.toInt() == id)) {
      throw const AppException('این حساب در تراکنش‌های تکرارشونده استفاده شده است.');
    }
    if (_tables['debt_payments']!.any((r) => (r['account_id'] as num?)?.toInt() == id)) {
      throw const AppException('این حساب در پرداخت اقساط استفاده شده است.');
    }
    if (_tables['debts']!.any((r) => (r['account_id'] as num?)?.toInt() == id)) {
      throw const AppException('این حساب به یک بدهی یا طلب متصل است.');
    }
    await _transact(() => _delete('accounts', id));
  }

  // -------------------------------------------------------------------------
  // دسته‌بندی‌ها
  // -------------------------------------------------------------------------

  Future<int> saveCategory(Category category) async {
    if (category.name.trim().isEmpty) throw const AppException('نام دسته را وارد کنید.');
    final parentId = category.parentId;
    if (parentId != null) {
      if (parentId == category.id) {
        throw const AppException('دسته نمی‌تواند والد خودش باشد.');
      }
      final parent = _row('categories', parentId);
      if (parent == null) throw const AppException('دستهٔ والد پیدا نشد.');
      if (parent['type'] != category.type) {
        throw const AppException('دستهٔ والد باید هم‌نوع همین دسته باشد.');
      }
      if (category.id != null && _tables['categories']!.any((r) => (r['parent_id'] as num?)?.toInt() == category.id)) {
        throw const AppException('دسته‌ای که زیرمجموعه دارد نمی‌تواند زیرمجموعهٔ دستهٔ دیگری شود.');
      }
    }
    return _transact(() {
      final map = category.toMap(includeId: false);
      if (category.id == null) {
        final id = _nextId('categories');
        _insert('categories', map..['id'] = id);
        return id;
      }
      _update('categories', category.id!, map);
      return category.id!;
    });
  }

  Future<void> deleteCategory(int id) async {
    if (_tables['categories']!.any((r) => (r['parent_id'] as num?)?.toInt() == id)) {
      throw const AppException('ابتدا زیرمجموعه‌های این دسته را حذف یا جابه‌جا کنید.');
    }
    if (_tables['transactions']!.any((r) => (r['category_id'] as num?)?.toInt() == id)) {
      throw const AppException('این دسته در تراکنش‌ها استفاده شده است و قابل حذف نیست.');
    }
    if (_tables['recurring']!.any((r) => (r['category_id'] as num?)?.toInt() == id)) {
      throw const AppException('این دسته در تراکنش‌های تکرارشونده استفاده شده است.');
    }
    await _transact(() => _delete('categories', id));
  }

  // -------------------------------------------------------------------------
  // تراکنش‌ها
  // -------------------------------------------------------------------------

  Future<int> saveTransaction(Txn txn) async {
    if (txn.amount <= 0) throw const AppException('مبلغ باید بیشتر از صفر باشد.');
    if (txn.isTransfer) {
      if (txn.toAccountId == null) throw const AppException('حساب مقصد را انتخاب کنید.');
      if (txn.toAccountId == txn.accountId) throw const AppException('حساب مبدأ و مقصد نباید یکی باشند.');
    }
    return _transact(() {
      final map = txn.toMap(includeId: false);
      if (txn.isTransfer) map['category_id'] = null;
      if (txn.id == null) {
        final id = _nextId('transactions');
        _insert('transactions', map..['id'] = id);
        return id;
      }
      _update('transactions', txn.id!, map);
      return txn.id!;
    });
  }

  Future<void> deleteTransaction(int id) => _transact(() => _delete('transactions', id));

  // -------------------------------------------------------------------------
  // بودجه‌ها
  // -------------------------------------------------------------------------

  Future<int> saveBudget(Budget budget) async {
    if (budget.amount <= 0) throw const AppException('مبلغ بودجه باید بیشتر از صفر باشد.');
    final existingIndex = _tables['budgets']!.indexWhere(
      (r) =>
          (r['category_id'] as num?)?.toInt() == budget.categoryId &&
          (r['jy'] as num?)?.toInt() == budget.jy &&
          (r['jm'] as num?)?.toInt() == budget.jm &&
          (r['id'] as num?)?.toInt() != budget.id,
    );
    if (existingIndex >= 0) {
      final existingId = (_tables['budgets']![existingIndex]['id'] as num).toInt();
      return _transact(() {
        final row = Map<String, Object?>.from(_tables['budgets']![existingIndex])..['amount'] = budget.amount;
        _update('budgets', existingId, row);
        return existingId;
      });
    }
    return _transact(() {
      final map = budget.toMap(includeId: false);
      if (budget.id == null) {
        final id = _nextId('budgets');
        _insert('budgets', map..['id'] = id);
        return id;
      }
      _update('budgets', budget.id!, map);
      return budget.id!;
    });
  }

  Future<void> deleteBudget(int id) => _transact(() => _delete('budgets', id));

  Future<int> copyBudgets(int fromJy, int fromJm, int toJy, int toJm) async {
    final source = [
      for (final r in _tables['budgets']!)
        if ((r['jy'] as num?)?.toInt() == fromJy && (r['jm'] as num?)?.toInt() == fromJm) Map<String, dynamic>.from(r),
    ];
    return _transact(() {
      var count = 0;
      for (final row in source) {
        final exists = _tables['budgets']!.any(
          (r) =>
              (r['category_id'] as num?)?.toInt() == (row['category_id'] as num?)?.toInt() &&
              (r['jy'] as num?)?.toInt() == toJy &&
              (r['jm'] as num?)?.toInt() == toJm,
        );
        if (exists) continue;
        final id = _nextId('budgets');
        _insert('budgets', {
          'id': id,
          'category_id': row['category_id'],
          'amount': row['amount'],
          'jy': toJy,
          'jm': toJm,
        });
        count++;
      }
      return count;
    });
  }

  // -------------------------------------------------------------------------
  // بدهی‌ها و اقساط
  // -------------------------------------------------------------------------

  Future<int> saveDebt(Debt debt) async {
    if (debt.title.trim().isEmpty) throw const AppException('عنوان بدهی یا طلب را وارد کنید.');
    if (debt.totalAmount <= 0) throw const AppException('مبلغ کل باید بیشتر از صفر باشد.');
    return _saveDebtRow(debt);
  }

  int _saveDebtRow(Debt debt) {
    final map = debt.toMap(includeId: false);
    if (debt.id == null) {
      final id = _nextId('debts');
      _insert('debts', map..['id'] = id);
      return id;
    }
    _update('debts', debt.id!, map);
    return debt.id!;
  }

  /// ذخیرهٔ بدهی/طلب به‌همراه ثبت‌های مبلغ خرده‌خرده، همه در یک درخواست.
  /// مبلغ پایه می‌تواند صفر باشد اگر حداقل یک ثبت تاریخ‌دار وجود داشته باشد.
  Future<int> saveDebtWithEntries(Debt debt, List<DebtEntry> entries) async {
    if (debt.title.trim().isEmpty) throw const AppException('عنوان بدهی یا طلب را وارد کنید.');
    if (debt.totalAmount < 0) throw const AppException('مبلغ نمی‌تواند منفی باشد.');
    for (final e in entries) {
      if (e.amount <= 0) throw const AppException('مبلغ هر ثبت باید بیشتر از صفر باشد.');
    }
    final existingEntries = debt.id == null
        ? 0
        : _tables['debt_entries']!.where((r) => (r['debt_id'] as num?)?.toInt() == debt.id).length;
    if (debt.totalAmount == 0 && existingEntries == 0 && entries.isEmpty) {
      throw const AppException('مبلغ کل یا حداقل یک ثبت با تاریخ و مبلغ وارد کنید.');
    }
    return _transact(() {
      final debtId = _saveDebtRow(debt);
      for (final e in entries) {
        final map = e.toMap(includeId: false);
        map['debt_id'] = debtId;
        final id = _nextId('debt_entries');
        _insert('debt_entries', map..['id'] = id);
      }
      return debtId;
    });
  }

  /// ثبت یک مبلغ خرده‌خردهٔ جدید برای بدهی/طلب یا ویرایش ثبت موجود.
  Future<int> saveDebtEntry(DebtEntry entry) async {
    if (entry.amount <= 0) throw const AppException('مبلغ ثبت باید بیشتر از صفر باشد.');
    if (_row('debts', entry.debtId) == null) throw const AppException('بدهی/طلب پیدا نشد.');
    if (entry.id != null && _row('debt_entries', entry.id!) == null) {
      throw const AppException('این ثبت پیدا نشد.');
    }
    return _transact(() {
      final map = entry.toMap(includeId: false);
      if (entry.id == null) {
        final id = _nextId('debt_entries');
        _insert('debt_entries', map..['id'] = id);
        return id;
      }
      _update('debt_entries', entry.id!, map);
      return entry.id!;
    });
  }

  Future<void> deleteDebtEntry(int id) => _transact(() => _delete('debt_entries', id));

  Future<void> deleteDebt(int id) async {
    await _transact(() {
      final paymentIds = [
        for (final r in _tables['debt_payments']!)
          if ((r['debt_id'] as num?)?.toInt() == id) (r['id'] as num?)?.toInt(),
      ];
      _tables['transactions']!.removeWhere(
        (t) => t['ref_type'] == 'debt_payment' && paymentIds.contains((t['ref_id'] as num?)?.toInt()),
      );
      _tables['debt_payments']!.removeWhere((r) => (r['debt_id'] as num?)?.toInt() == id);
      _tables['debt_entries']!.removeWhere((r) => (r['debt_id'] as num?)?.toInt() == id);
      _delete('debts', id);
    });
  }

  Future<int> addDebtPayment(DebtPayment payment) async {
    if (payment.amount <= 0) throw const AppException('مبلغ قسط باید بیشتر از صفر باشد.');
    final debtRow = _row('debts', payment.debtId);
    if (debtRow == null) throw const AppException('بدهی/طلب پیدا نشد.');
    return _transact(() {
      final id = _nextId('debt_payments');
      _insert('debt_payments', payment.toMap(includeId: false)..['id'] = id);
      if (payment.accountId != null) {
        final rawDebt = Map<String, Object?>.from(debtRow);
        final debt = Debt.fromMap(rawDebt);
        final isReceivable = debt.isReceivable;
        final type = isReceivable ? 'income' : 'expense';
        final catName = isReceivable ? 'دریافت طلب' : 'بدهی و اقساط';
        int? categoryId;
        for (final c in _tables['categories']!) {
          if (c['name'] == catName && c['type'] == type) {
            categoryId = (c['id'] as num?)?.toInt();
            break;
          }
        }
        final noteExtra = payment.note == null || payment.note!.trim().isEmpty ? '' : ' — ${payment.note!.trim()}';
        final linked = Txn(
          type: type,
          amount: payment.amount,
          accountId: payment.accountId!,
          categoryId: categoryId,
          date: payment.date,
          note: '${isReceivable ? 'دریافت قسط' : 'پرداخت قسط'} «${debt.title}»$noteExtra',
          tags: const ['اقساط'],
          refType: 'debt_payment',
          refId: id,
        );
        final txnId = _nextId('transactions');
        _insert('transactions', linked.toMap(includeId: false)..['id'] = txnId);
      }
      return id;
    });
  }

  Future<void> deleteDebtPayment(int id) async {
    await _transact(() {
      _tables['transactions']!.removeWhere((t) => t['ref_type'] == 'debt_payment' && (t['ref_id'] as num?)?.toInt() == id);
      _delete('debt_payments', id);
    });
  }

  // -------------------------------------------------------------------------
  // اهداف پس‌انداز
  // -------------------------------------------------------------------------

  Future<int> saveGoal(Goal goal) async {
    if (goal.title.trim().isEmpty) throw const AppException('عنوان هدف را وارد کنید.');
    if (goal.targetAmount <= 0) throw const AppException('مبلغ هدف باید بیشتر از صفر باشد.');
    return _transact(() {
      final map = goal.toMap(includeId: false);
      if (goal.id == null) {
        final id = _nextId('goals');
        _insert('goals', map..['id'] = id);
        return id;
      }
      _update('goals', goal.id!, map);
      return goal.id!;
    });
  }

  int _saveGoalRow(Goal goal) {
    final map = goal.toMap(includeId: false);
    if (goal.id == null) {
      final id = _nextId('goals');
      _insert('goals', map..['id'] = id);
      return id;
    }
    _update('goals', goal.id!, map);
    return goal.id!;
  }

  /// ذخیرهٔ هدف به‌همراه قلم‌های تازهٔ آن، همه در یک درخواست.
  /// مبلغ پایه می‌تواند صفر باشد اگر حداقل یک قلم وجود داشته باشد.
  Future<int> saveGoalWithItems(Goal goal, List<GoalItem> items) async {
    if (goal.title.trim().isEmpty) throw const AppException('عنوان هدف را وارد کنید.');
    if (goal.targetAmount < 0) throw const AppException('مبلغ هدف نمی‌تواند منفی باشد.');
    for (final item in items) {
      if (item.quantity <= 0) throw const AppException('مقدار هر قلم باید بیشتر از صفر باشد.');
      if (item.kind != 'rial' && item.unitPrice != null && item.unitPrice! <= 0) {
        throw const AppException('قیمت هر واحد باید بیشتر از صفر باشد.');
      }
    }
    final existingItems = goal.id == null
        ? 0
        : _tables['goal_items']!.where((r) => (r['goal_id'] as num?)?.toInt() == goal.id).length;
    if (goal.targetAmount == 0 && existingItems == 0 && items.isEmpty) {
      throw const AppException('مبلغ هدف یا حداقل یک قلم (مثلاً ۱۰ گرم طلا یا ۱۰۰ دلار) وارد کنید.');
    }
    return _transact(() {
      final goalId = _saveGoalRow(goal);
      for (final item in items) {
        final map = item.toMap(includeId: false);
        map['goal_id'] = goalId;
        final id = _nextId('goal_items');
        _insert('goal_items', map..['id'] = id);
      }
      return goalId;
    });
  }

  /// افزودن قلم جدید به هدف یا ویرایش قلم موجود.
  Future<int> saveGoalItem(GoalItem item) async {
    if (item.quantity <= 0) throw const AppException('مقدار قلم باید بیشتر از صفر باشد.');
    if (item.kind != 'rial' && item.unitPrice != null && item.unitPrice! <= 0) {
      throw const AppException('قیمت هر واحد باید بیشتر از صفر باشد.');
    }
    if (_row('goals', item.goalId) == null) throw const AppException('هدف پیدا نشد.');
    if (item.id != null && _row('goal_items', item.id!) == null) {
      throw const AppException('این قلم پیدا نشد.');
    }
    return _transact(() {
      final map = item.toMap(includeId: false);
      if (item.id == null) {
        final id = _nextId('goal_items');
        _insert('goal_items', map..['id'] = id);
        return id;
      }
      _update('goal_items', item.id!, map);
      return item.id!;
    });
  }

  Future<void> deleteGoalItem(int id) => _transact(() => _delete('goal_items', id));

  Future<void> deleteGoal(int id) async {
    await _transact(() {
      _tables['goal_contributions']!.removeWhere((r) => (r['goal_id'] as num?)?.toInt() == id);
      _tables['goal_items']!.removeWhere((r) => (r['goal_id'] as num?)?.toInt() == id);
      _delete('goals', id);
    });
  }

  Future<int> addContribution(GoalContribution contribution) async {
    if (contribution.amount <= 0) throw const AppException('مبلغ پس‌انداز باید بیشتر از صفر باشد.');
    return _transact(() {
      final id = _nextId('goal_contributions');
      _insert('goal_contributions', contribution.toMap(includeId: false)..['id'] = id);
      return id;
    });
  }

  Future<void> deleteContribution(int id) => _transact(() => _delete('goal_contributions', id));

  // -------------------------------------------------------------------------
  // تراکنش‌های تکرارشونده
  // -------------------------------------------------------------------------

  Future<int> saveRecurring(Recurring recurring) async {
    if (recurring.title.trim().isEmpty) throw const AppException('عنوان را وارد کنید.');
    if (recurring.amount <= 0) throw const AppException('مبلغ باید بیشتر از صفر باشد.');
    return _transact(() {
      final map = recurring.toMap(includeId: false);
      if (recurring.id == null) {
        final id = _nextId('recurring');
        _insert('recurring', map..['id'] = id);
        return id;
      }
      _update('recurring', recurring.id!, map);
      return recurring.id!;
    });
  }

  Future<void> deleteRecurring(int id) async {
    await _transact(() {
      for (var i = 0; i < _tables['transactions']!.length; i++) {
        final row = _tables['transactions']![i];
        if ((row['recurring_id'] as num?)?.toInt() == id) {
          _tables['transactions']![i] = Map<String, dynamic>.from(row)..['recurring_id'] = null;
        }
      }
      _delete('recurring', id);
    });
  }

  /// ثبت یک قسط/حقوق سررسیدشده به‌عنوان تراکنش و جلو بردن سررسید بعدی.
  Future<int> postRecurring(Recurring recurring, DateTime date) async {
    if (recurring.id == null) throw const AppException('تراکنش تکرارشونده ذخیره نشده است.');
    final id = recurring.id!;
    return _transact(() {
      final row = _row('recurring', id);
      if (row == null) throw const AppException('تراکنش تکرارشونده پیدا نشد.');
      final noteExtra = recurring.note == null || recurring.note!.trim().isEmpty ? '' : ' — ${recurring.note!.trim()}';
      final map = Txn(
        type: recurring.type,
        amount: recurring.amount,
        accountId: recurring.accountId,
        categoryId: recurring.categoryId,
        date: date,
        note: '${recurring.title.trim()}$noteExtra',
        tags: const ['تکرارشونده'],
        recurringId: id,
        refType: 'recurring',
        refId: id,
      ).toMap(includeId: false);
      final txnId = _nextId('transactions');
      _insert('transactions', map..['id'] = txnId);
      final next = addMonthsClamped(recurring.nextDueDate, 1);
      _update('recurring', id, {
        ...row,
        'next_due_date': isoFromDate(next),
        'day_of_month': next.day,
      });
      return txnId;
    });
  }

  /// رد کردن این سررسید بدون ثبت تراکنش.
  Future<void> skipRecurring(Recurring recurring) async {
    if (recurring.id == null) return;
    final id = recurring.id!;
    final next = addMonthsClamped(recurring.nextDueDate, 1);
    await _transact(() {
      final row = _row('recurring', id);
      if (row == null) return;
      _update('recurring', id, {
        ...row,
        'next_due_date': isoFromDate(next),
        'day_of_month': next.day,
      });
    });
  }

  // -------------------------------------------------------------------------
  // پشتیبان‌گیری
  // -------------------------------------------------------------------------

  /// داده‌های خام همهٔ جدول‌ها برای پشتیبان JSON. تنظیمات امنیتی (قفل) خارج از پشتیبان‌اند.
  Future<Map<String, dynamic>> exportData() async {
    final data = <String, dynamic>{
      'format': backupFormat,
      'schema_version': schemaVersion,
      'exported_at': DateTime.now().toIso8601String(),
    };
    for (final table in dataTables) {
      final rows = [for (final r in _tables[table]!) Map<String, dynamic>.from(r)];
      rows.sort((a, b) => ((a['id'] as num?) ?? 0).compareTo((b['id'] as num?) ?? 0));
      data[table] = rows;
    }
    data['settings'] = {
      for (final e in _settings.entries)
        if (!_sensitiveSettings.contains(e.key)) e.key: e.value,
    };
    return data;
  }

  static const Map<String, Set<String>> _allowedColumns = {
    'accounts': {'id', 'name', 'type', 'initial_balance', 'color', 'icon', 'card_number', 'note', 'archived', 'created_at'},
    'categories': {'id', 'name', 'type', 'parent_id', 'icon', 'color', 'archived', 'sort_order', 'created_at'},
    'transactions': {'id', 'type', 'amount', 'account_id', 'to_account_id', 'category_id', 'date', 'note', 'tags', 'receipt_file', 'recurring_id', 'ref_type', 'ref_id', 'created_at'},
    'budgets': {'id', 'category_id', 'amount', 'jy', 'jm'},
    'debts': {'id', 'title', 'type', 'counterparty', 'total_amount', 'installment_count', 'due_date', 'account_id', 'note', 'archived', 'created_at'},
    'debt_payments': {'id', 'debt_id', 'amount', 'date', 'account_id', 'note', 'created_at'},
    'debt_entries': {'id', 'debt_id', 'amount', 'date', 'note', 'created_at'},
    'goals': {'id', 'title', 'target_amount', 'target_date', 'color', 'icon', 'note', 'archived', 'created_at'},
    'goal_items': {'id', 'goal_id', 'kind', 'quantity', 'unit_price', 'created_at'},
    'goal_contributions': {'id', 'goal_id', 'amount', 'date', 'account_id', 'note', 'created_at'},
    'recurring': {'id', 'title', 'type', 'amount', 'account_id', 'category_id', 'day_of_month', 'next_due_date', 'reminder_enabled', 'reminder_days_before', 'reminder_hour', 'active', 'note', 'created_at'},
  };

  /// اعتبارسنجی سبک فایل پشتیبان پیش از بازیابی.
  static void validateBackup(Map<String, dynamic> data) {
    if (data['format'] != backupFormat) {
      throw const AppException('این فایل، پشتیبان معتبر خرج‌بان نیست.');
    }
    final version = data['schema_version'];
    if (version is! int || version > schemaVersion) {
      throw const AppException('نسخهٔ این پشتیبان با برنامه سازگار نیست.');
    }
    for (final table in legacyTables) {
      if (data[table] is! List) {
        throw const AppException('ساختار فایل پشتیبان ناقص است.');
      }
    }
    for (final table in dataTables) {
      if (data.containsKey(table) && data[table] is! List) {
        throw const AppException('ساختار فایل پشتیبان ناقص است.');
      }
    }
  }

  static Map<String, dynamic> _cleanRow(dynamic raw, Set<String> allowed) {
    final map = Map<String, dynamic>.from(raw as Map);
    final result = <String, dynamic>{};
    for (final key in allowed) {
      if (!map.containsKey(key)) continue;
      final value = map[key];
      result[key] = value is bool ? (value ? 1 : 0) : value;
    }
    if (result['id'] is num) result['id'] = (result['id'] as num).toInt();
    return result;
  }

  /// جایگزینی کامل داده‌های فعلی (روی سرور) با داده‌های پشتیبان.
  Future<void> importData(Map<String, dynamic> data) async {
    validateBackup(data);
    final imported = Map<String, dynamic>.from(data);
    await _transact(() {
      for (final table in dataTables) {
        final rows = ((imported[table] as List?) ?? const []).whereType<Map>().map((e) => _cleanRow(e, _allowedColumns[table]!)).toList();
        if (table == 'categories') {
          // ریشه‌ها اول می‌آیند تا ترتیب درختی حفظ شود.
          rows.sort((a, b) {
            final ap = a['parent_id'] == null ? 0 : 1;
            final bp = b['parent_id'] == null ? 0 : 1;
            if (ap != bp) return ap.compareTo(bp);
            return ((a['id'] as num?) ?? 0).compareTo((b['id'] as num?) ?? 0);
          });
        }
        _tables[table] = rows;
      }
      // قفل فعلی حفظ می‌شود؛ فقط تنظیمات ظاهری/پروفایل از پشتیبان می‌آیند.
      final nextSettings = <String, String>{
        for (final e in _settings.entries)
          if (_sensitiveSettings.contains(e.key)) e.key: e.value,
      };
      final importedSettings = imported['settings'];
      if (importedSettings is Map) {
        for (final key in const ['theme_mode', 'user_name']) {
          if (importedSettings.containsKey(key)) {
            nextSettings[key] = importedSettings[key].toString();
          }
        }
      }
      _settings = nextSettings;
    });
  }

  /// ساخت پشتیبان روی سرور.
  Future<BackupInfo> createOnlineBackup() => _call(backend.createBackup);

  Future<List<BackupInfo>> listOnlineBackups() => _call(backend.listBackups);

  Future<Map<String, dynamic>> getOnlineBackup(int id) => _call(() => backend.getBackupJson(id));

  /// بازیابی از پشتیبان ذخیره‌شده روی سرور.
  Future<int> restoreOnlineBackup(int id) async {
    final count = await _call(() => backend.restoreBackup(id));
    await refresh();
    return count;
  }

  /// بازیابی از محتوای JSON (فایل یا پشتیبان انتخاب‌شده).
  Future<int> restoreFromJson(Map<String, dynamic> backup) async {
    validateBackup(backup);
    final count = await _call(() => backend.restoreBackupJson(backup));
    await refresh();
    return count;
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
