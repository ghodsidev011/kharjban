import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/utils/jalali.dart';
import '../core/utils/validators.dart';
import '../data/finance_repository.dart';
import '../data/models.dart';
import '../services/api_client.dart';
import '../services/lock_service.dart';
import '../services/notification_service.dart';

/// وضعیت مرکزی برنامه: داده‌های پایگاه داده، تنظیمات و محاسبات مالی.
class AppState extends ChangeNotifier {
  AppState({
    required this.repository,
    NotificationService? notifications,
    this.notificationsEnabled = true,
  }) : _notifications = notifications ?? NotificationService.instance;

  final FinanceRepository repository;
  final NotificationService _notifications;
  final bool notificationsEnabled;

  List<Account> _accounts = const [];
  List<Category> _categories = const [];
  List<Txn> _txns = const [];
  List<Budget> _budgets = const [];
  List<Debt> _debts = const [];
  List<DebtPayment> _debtPayments = const [];
  List<DebtEntry> _debtEntries = const [];
  List<Goal> _goals = const [];
  List<GoalItem> _goalItems = const [];
  List<GoalContribution> _contributions = const [];
  List<Recurring> _recurring = const [];
  Map<String, String> _settings = const {};
  Map<int, Account> _accountIndex = const {};
  Map<int, Category> _categoryIndex = const {};
  Map<int, int>? _balanceCache;
  Map<String, List<int>>? _monthCache;

  bool _loading = true;
  String? _loadError;
  bool _loggedIn = false;
  bool _needsName = false;
  bool _freshLogin = false;
  UserInfo? _user;

  bool get loading => _loading;
  String? get loadError => _loadError;
  bool get loggedIn => _loggedIn;

  /// بعد از تأیید کد، اگر نام نمایشی ثبت نشده باشد، از کاربر پرسیده می‌شود.
  bool get needsName => _loggedIn && _needsName;
  UserInfo? get user => _user;

  /// ورود همین حالا با کد پیامکی انجام شده است؛ قفل رمز نباید دوباره پرسیده شود.
  bool get freshLogin => _freshLogin;
  void consumeFreshLogin() {
    _freshLogin = false;
  }
  String get phone => _user?.phone ?? '';
  bool get syncing => repository.syncing;

  // -------------------------------------------------------------------------
  // بارگذاری
  // -------------------------------------------------------------------------

  Future<void> init() async {
    _loading = true;
    _loadError = null;
    _freshLogin = false;
    notifyListeners();
    try {
      await repository.init();
      final user = await repository.backend.me();
      if (user == null) {
        _loggedIn = false;
        _needsName = false;
        _user = null;
        repository.clear();
        _applyEmpty();
      } else {
        _user = user;
        _loggedIn = true;
        _needsName = user.name.trim().isEmpty;
        _apply(await repository.loadAll());
        if (notificationsEnabled) {
          await _notifications.init();
          await _notifications.syncAll(_recurring);
        }
      }
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        _loggedIn = false;
        _needsName = false;
        _user = null;
        repository.clear();
        _applyEmpty();
      } else {
        _loadError = e.message;
      }
    } catch (e) {
      _loadError = e.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void _applyEmpty() {
    _apply(const AppData(
      accounts: [],
      categories: [],
      txns: [],
      budgets: [],
      debts: [],
      debtPayments: [],
      debtEntries: [],
      goals: [],
      goalItems: [],
      contributions: [],
      recurring: [],
      settings: {},
    ));
  }

  // -------------------------------------------------------------------------
  // ورود با شمارهٔ موبایل و کد پیامکی
  // -------------------------------------------------------------------------

  Future<OtpRequestResult> requestOtp(String phone) async {
    try {
      return await repository.backend.requestOtp(phone);
    } on ApiException catch (e) {
      throw AppException(e.message);
    }
  }

  Future<void> verifyOtp(String phone, String code) async {
    try {
      final user = await repository.backend.verifyOtp(phone, code);
      _user = user;
      _loggedIn = true;
      _freshLogin = true;
      _needsName = user.name.trim().isEmpty;
      _loadError = null;
      repository.clear();
      _apply(await repository.loadAll());
      notifyListeners();
      if (notificationsEnabled) {
        await _notifications.init();
        await _notifications.syncAll(_recurring);
      }
    } on ApiException catch (e) {
      throw AppException(e.message);
    }
  }

  /// ثبت نام نمایشی بعد از ورود. اسم خالی یا ردشده به «کاربر» تبدیل می‌شود.
  /// ورودهای بعدی فقط با شماره و کد پیامکی است و این پرسش تکرار نمی‌شود.
  Future<void> submitName(String rawName) async {
    final raw = rawName.trim();
    if (raw.length > 40) throw const AppException('نام نباید بیشتر از ۴۰ نویسه باشد.');
    final name = raw.isEmpty ? 'کاربر' : raw;
    try {
      final updated = await repository.backend.updateName(name);
      _user = updated;
      _needsName = false;
      try {
        await repository.setSetting('user_name', name);
      } on AppException {
        // نام روی حساب ذخیره شد؛ اگر همگام‌سازی تنظیمات ممکن نشد، ورود ادامه دارد.
      }
      await reload();
      notifyListeners();
    } on ApiException catch (e) {
      throw AppException(e.message);
    }
  }

  Future<void> logout() async {
    // اول صفحهٔ ورود را فوری نشان بده تا رابط کاربری قفل نشود؛ پاک‌سازی دادهٔ
    // محلی همین حالا و باطل کردن نشست روی سرور در پس‌زمینه انجام می‌شود.
    final backend = repository.backend;
    repository.clear();
    _loggedIn = false;
    _needsName = false;
    _freshLogin = false;
    _user = null;
    _applyEmpty();
    notifyListeners();
    unawaited(() async {
      try {
        await backend.logout();
      } catch (_) {
        // خروج محلی انجام شده است؛ اگر شبکه در دسترس نبود، مهم نیست.
      }
    }());
  }

  /// همگام‌سازی: گرفتن دوبارهٔ داده‌ها از سرور (مثلاً تغییرات گوشی دیگر).
  Future<void> refreshFromServer() async {
    try {
      await repository.refresh();
      _apply(await repository.loadAll());
      notifyListeners();
    } on AppException {
      rethrow;
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await handleSessionExpired();
      }
      throw AppException(e.message);
    }
  }

  Future<void> handleSessionExpired() async {
    await repository.backend.clearSession();
    repository.clear();
    _loggedIn = false;
    _needsName = false;
    _freshLogin = false;
    _user = null;
    _applyEmpty();
    notifyListeners();
  }

  Future<void> reload() async {
    _apply(await repository.loadAll());
    notifyListeners();
  }

  /// گرفتن بی‌صداى داده‌های تازه از سرور (مثلاً وقتی برنامه از حالت خواب برمی‌گردد).
  /// اگر شبکه در دسترس نباشد، برنامه با داده‌های فعلی ادامه می‌دهد.
  Future<void> refreshSilently() async {
    if (!_loggedIn || _loading) return;
    try {
      await repository.refresh();
      _apply(await repository.loadAll());
      notifyListeners();
    } on AppException catch (e) {
      if (e.message.contains('وارد حساب')) await handleSessionExpired();
    } catch (_) {
      // بی‌صدا رد می‌شود؛ دادهٔ فعلی دست‌نخورده می‌ماند.
    }
  }

  void _apply(AppData data) {
    _accounts = data.accounts;
    _categories = data.categories;
    _txns = data.txns;
    _budgets = data.budgets;
    _debts = data.debts;
    _debtPayments = data.debtPayments;
    _debtEntries = data.debtEntries;
    _goals = data.goals;
    _goalItems = data.goalItems;
    _contributions = data.contributions;
    _recurring = data.recurring;
    _settings = data.settings;
    _accountIndex = {for (final a in _accounts) if (a.id != null) a.id!: a};
    _categoryIndex = {for (final c in _categories) if (c.id != null) c.id!: c};
    _balanceCache = null;
    _monthCache = null;
  }

  Future<T> _mutate<T>(Future<T> Function() action, {bool syncNotifications = false}) async {
    final result = await action();
    await reload();
    if (syncNotifications && notificationsEnabled) {
      await _notifications.syncAll(_recurring);
    }
    return result;
  }

  // -------------------------------------------------------------------------
  // دسترسی به داده‌ها
  // -------------------------------------------------------------------------

  List<Account> get accounts => _accounts;
  List<Account> get activeAccounts => _accounts.where((a) => !a.archived).toList();
  List<Category> get categories => _categories;
  List<Txn> get transactions => _txns;
  List<Budget> get budgets => _budgets;
  List<Debt> get debts => _debts;
  List<DebtPayment> get debtPayments => _debtPayments;
  List<DebtEntry> get debtEntries => _debtEntries;
  List<Goal> get goals => _goals;
  List<GoalContribution> get contributions => _contributions;
  List<Recurring> get recurringList => _recurring;
  List<Recurring> get activeRecurring => _recurring.where((r) => r.active).toList();
  Map<String, String> get settings => _settings;

  Account? accountById(int? id) => id == null ? null : _accountIndex[id];
  Category? categoryById(int? id) => id == null ? null : _categoryIndex[id];
  Txn? txnById(int id) {
    for (final t in _txns) {
      if (t.id == id) return t;
    }
    return null;
  }

  Debt? debtById(int id) {
    for (final d in _debts) {
      if (d.id == id) return d;
    }
    return null;
  }

  Goal? goalById(int id) {
    for (final g in _goals) {
      if (g.id == id) return g;
    }
    return null;
  }

  List<Category> categoriesOfType(String type, {bool rootsOnly = false}) => _categories
      .where((c) => c.type == type && !c.archived && (!rootsOnly || c.parentId == null))
      .toList();

  List<Category> childrenOf(int parentId) =>
      _categories.where((c) => c.parentId == parentId && !c.archived).toList();

  bool categoryHasChildren(int id) => _categories.any((c) => c.parentId == id);

  List<int> categorySubtreeIds(int id) {
    final ids = <int>[id];
    var frontier = <int>[id];
    while (frontier.isNotEmpty) {
      final next = <int>[];
      for (final c in _categories) {
        if (c.parentId != null && frontier.contains(c.parentId) && c.id != null && !ids.contains(c.id)) {
          ids.add(c.id!);
          next.add(c.id!);
        }
      }
      frontier = next;
    }
    return ids;
  }

  String categoryPath(Category? c) {
    if (c == null) return 'بدون دسته';
    final parent = categoryById(c.parentId);
    return parent == null ? c.name : '${parent.name} / ${c.name}';
  }

  String accountName(int? id) => accountById(id)?.name ?? 'حساب حذف‌شده';

  // -------------------------------------------------------------------------
  // محاسبات مالی
  // -------------------------------------------------------------------------

  /// جمع موجودی همهٔ حساب‌ها و جمع درآمد/هزینهٔ هر ماه را یک بار حساب می‌کند
  /// تا در هر بار ساختن صفحه دوباره روی همهٔ تراکنش‌ها حلقه زده نشود.
  void _ensureBalanceCache() {
    if (_balanceCache != null) return;
    final map = <int, int>{};
    for (final a in _accounts) {
      if (a.id != null) map[a.id!] = a.initialBalance;
    }
    for (final t in _txns) {
      if (t.isIncome) {
        map[t.accountId] = (map[t.accountId] ?? 0) + t.amount;
      } else {
        // هزینه یا انتقال از مبدأ
        map[t.accountId] = (map[t.accountId] ?? 0) - t.amount;
      }
      if (t.isTransfer && t.toAccountId != null) {
        map[t.toAccountId!] = (map[t.toAccountId!] ?? 0) + t.amount;
      }
    }
    _balanceCache = map;
  }

  void _ensureMonthCache() {
    if (_monthCache != null) return;
    final map = <String, List<int>>{};
    for (final t in _txns) {
      if (!t.isIncome && !t.isExpense) continue;
      final j = JalaliDate.fromDateTime(t.date);
      final key = '${j.year}-${j.month}';
      final slot = map.putIfAbsent(key, () => [0, 0]);
      if (t.isIncome) {
        slot[0] += t.amount;
      } else {
        slot[1] += t.amount;
      }
    }
    _monthCache = map;
  }

  /// موجودی حساب با احتساب همهٔ تراکنش‌ها. [excludeTxnId] برای ویرایش تراکنش.
  int accountBalance(int id, {int? excludeTxnId}) {
    if (excludeTxnId == null) {
      _ensureBalanceCache();
      return _balanceCache![id] ?? 0;
    }
    final account = accountById(id);
    var balance = account?.initialBalance ?? 0;
    for (final t in _txns) {
      if (t.id != null && t.id == excludeTxnId) continue;
      if (t.accountId == id) {
        if (t.isIncome) {
          balance += t.amount;
        } else {
          // هزینه یا انتقال از مبدأ
          balance -= t.amount;
        }
      } else if (t.isTransfer && t.toAccountId == id) {
        balance += t.amount;
      }
    }
    return balance;
  }

  int get totalBalance => activeAccounts.fold(0, (sum, a) => sum + accountBalance(a.id!));

  int incomeInMonth(int jy, int jm) {
    _ensureMonthCache();
    return _monthCache!['$jy-$jm']?[0] ?? 0;
  }

  int expenseInMonth(int jy, int jm) {
    _ensureMonthCache();
    return _monthCache!['$jy-$jm']?[1] ?? 0;
  }

  int txnNetInMonth(int jy, int jm) => incomeInMonth(jy, jm) - expenseInMonth(jy, jm);

  bool _inJalaliMonth(DateTime date, int jy, int jm) {
    final j = JalaliDate.fromDateTime(date);
    return j.year == jy && j.month == jm;
  }

  int spentForCategory(int categoryId, int jy, int jm) {
    final ids = categorySubtreeIds(categoryId).toSet();
    var total = 0;
    for (final t in _txns) {
      if (t.isExpense && t.categoryId != null && ids.contains(t.categoryId) && _inJalaliMonth(t.date, jy, jm)) {
        total += t.amount;
      }
    }
    return total;
  }

  List<Budget> budgetsForMonth(int jy, int jm) =>
      _budgets.where((b) => b.jy == jy && b.jm == jm).toList();

  int budgetSpent(Budget budget) => spentForCategory(budget.categoryId, budget.jy, budget.jm);

  double budgetRatio(Budget budget) => budget.amount <= 0 ? 0 : budgetSpent(budget) / budget.amount;

  /// جمع هزینه‌های بدون دسته در یک ماه.
  int uncategorizedExpenseInMonth(int jy, int jm) {
    var total = 0;
    for (final t in _txns) {
      if (t.isExpense && t.categoryId == null && _inJalaliMonth(t.date, jy, jm)) total += t.amount;
    }
    return total;
  }

  int debtPaid(int debtId) {
    var total = 0;
    for (final p in _debtPayments) {
      if (p.debtId == debtId) total += p.amount;
    }
    return total;
  }

  List<DebtEntry> entriesForDebt(int debtId) =>
      _debtEntries.where((e) => e.debtId == debtId).toList();

  int entriesTotalForDebt(int debtId) {
    var total = 0;
    for (final e in _debtEntries) {
      if (e.debtId == debtId) total += e.amount;
    }
    return total;
  }

  /// مبلغ کل بدهی/طلب = مبلغ پایه (یا مبلغ ثبت‌شده در نسخه‌های قبلی) + جمع ثبت‌های خرده‌خرده.
  int debtTotal(Debt debt) => debt.totalAmount + entriesTotalForDebt(debt.id ?? 0);

  int debtRemaining(Debt debt) => math.max(0, debtTotal(debt) - debtPaid(debt.id ?? 0));

  double debtProgress(Debt debt) {
    final total = debtTotal(debt);
    return total <= 0 ? 0 : (debtPaid(debt.id ?? 0) / total).clamp(0.0, 1.0);
  }

  List<DebtPayment> paymentsForDebt(int debtId) => _debtPayments.where((p) => p.debtId == debtId).toList();

  int get totalReceivableOutstanding => _debts
      .where((d) => d.isReceivable && !d.archived)
      .fold(0, (sum, d) => sum + debtRemaining(d));

  int get totalPayableOutstanding =>
      _debts.where((d) => !d.isReceivable && !d.archived).fold(0, (sum, d) => sum + debtRemaining(d));

  int goalSaved(int goalId) {
    var total = 0;
    for (final c in _contributions) {
      if (c.goalId == goalId) total += c.amount;
    }
    return total;
  }

  List<GoalItem> itemsForGoal(int goalId) =>
      _goalItems.where((i) => i.goalId == goalId).toList();

  int goalItemsTotal(int goalId) {
    var total = 0;
    for (final i in _goalItems) {
      if (i.goalId == goalId) total += i.valueToman;
    }
    return total;
  }

  /// مبلغ کل هدف = مبلغ پایه (یا مبلغ ثبت‌شده در نسخه‌های قبلی) + ارزش همهٔ قلم‌ها.
  int goalTarget(Goal goal) => goal.targetAmount + goalItemsTotal(goal.id ?? 0);

  double goalProgress(Goal goal) {
    final target = goalTarget(goal);
    if (target <= 0) return 0;
    return (goalSaved(goal.id ?? 0) / target).clamp(0.0, 1.0);
  }

  List<GoalContribution> contributionsForGoal(int goalId) =>
      _contributions.where((c) => c.goalId == goalId).toList();

  /// خالص دارایی: موجودی حساب‌ها + طلب‌های وصول‌نشده − بدهی‌های پرداخت‌نشده.
  int get netWorth => totalBalance + totalReceivableOutstanding - totalPayableOutstanding;

  // -------------------------------------------------------------------------
  // تنظیمات و قفل
  // -------------------------------------------------------------------------

  String get userName {
    final fromSettings = _settings['user_name']?.trim();
    if (fromSettings != null && fromSettings.isNotEmpty) return fromSettings;
    final fromAccount = _user?.name.trim();
    if (fromAccount != null && fromAccount.isNotEmpty) return fromAccount;
    return 'کاربر';
  }

  ThemeMode get themeMode {
    switch (_settings['theme_mode']) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  String get themeModeValue => _settings['theme_mode'] ?? 'system';

  Future<void> setThemeMode(String mode) => _mutate(() => repository.setSetting('theme_mode', mode));

  Future<void> setUserName(String name) async {
    final clean = name.trim();
    if (clean.isEmpty) throw const AppException('نام نمی‌تواند خالی باشد.');
    if (clean.length > 30) throw const AppException('نام نباید بیشتر از ۳۰ نویسه باشد.');
    try {
      _user = await repository.backend.updateName(clean);
    } on ApiException catch (e) {
      throw AppException(e.message);
    }
    await _mutate(() => repository.setSetting('user_name', clean));
  }

  bool get lockEnabled => _settings['lock_enabled'] == '1';
  bool get biometricEnabled => _settings['biometric_enabled'] == '1' && lockEnabled;
  int get pinLength => (int.tryParse(_settings['pin_length'] ?? '') ?? 4).clamp(4, 6);

  Future<void> enableLock(String pin) async {
    final error = Validators.pin(pin);
    if (error != null) throw AppException(error);
    final salt = PinHasher.generateSalt();
    final hash = PinHasher.hash(pin, salt);
    await _mutate(() => repository.setSettings({
          'pin_salt': salt,
          'pin_hash': hash,
          'pin_length': pin.length.toString(),
          'lock_enabled': '1',
        }));
  }

  Future<void> changePin(String newPin) async {
    final error = Validators.pin(newPin);
    if (error != null) throw AppException(error);
    final salt = PinHasher.generateSalt();
    final hash = PinHasher.hash(newPin, salt);
    await _mutate(() => repository.setSettings({
          'pin_salt': salt,
          'pin_hash': hash,
          'pin_length': newPin.length.toString(),
        }));
  }

  bool verifyPin(String pin) {
    final salt = _settings['pin_salt'];
    final hash = _settings['pin_hash'];
    if (salt == null || hash == null) return false;
    return PinHasher.verify(pin, salt, hash);
  }

  Future<void> disableLock() async {
    await _mutate(() => repository.setSettings({
          'lock_enabled': null,
          'pin_hash': null,
          'pin_salt': null,
          'pin_length': null,
          'biometric_enabled': null,
        }));
  }

  Future<void> setBiometric(bool enabled) async {
    await _mutate(() => repository.setSetting('biometric_enabled', enabled ? '1' : null));
  }

  // -------------------------------------------------------------------------
  // عملیات داده
  // -------------------------------------------------------------------------

  Future<int> saveAccount(Account account) => _mutate(() => repository.saveAccount(account));
  Future<void> deleteAccount(int id) => _mutate(() => repository.deleteAccount(id));

  Future<int> saveCategory(Category category) => _mutate(() => repository.saveCategory(category));
  Future<void> deleteCategory(int id) => _mutate(() => repository.deleteCategory(id));

  Future<int> saveTransaction(Txn txn) => _mutate(() => repository.saveTransaction(txn));
  Future<void> deleteTransaction(int id) => _mutate(() => repository.deleteTransaction(id));

  Future<int> saveBudget(Budget budget) => _mutate(() => repository.saveBudget(budget));
  Future<void> deleteBudget(int id) => _mutate(() => repository.deleteBudget(id));
  Future<int> copyBudgets(int fromJy, int fromJm, int toJy, int toJm) =>
      _mutate(() => repository.copyBudgets(fromJy, fromJm, toJy, toJm));

  Future<int> saveDebt(Debt debt) => _mutate(() => repository.saveDebt(debt));
  Future<int> saveDebtWithEntries(Debt debt, List<DebtEntry> entries) =>
      _mutate(() => repository.saveDebtWithEntries(debt, entries));
  Future<void> deleteDebt(int id) => _mutate(() => repository.deleteDebt(id));
  Future<int> addDebtPayment(DebtPayment payment) => _mutate(() => repository.addDebtPayment(payment));
  Future<void> deleteDebtPayment(int id) => _mutate(() => repository.deleteDebtPayment(id));
  Future<int> saveDebtEntry(DebtEntry entry) => _mutate(() => repository.saveDebtEntry(entry));
  Future<void> deleteDebtEntry(int id) => _mutate(() => repository.deleteDebtEntry(id));

  Future<int> saveGoal(Goal goal) => _mutate(() => repository.saveGoal(goal));
  Future<int> saveGoalWithItems(Goal goal, List<GoalItem> items) =>
      _mutate(() => repository.saveGoalWithItems(goal, items));
  Future<int> saveGoalItem(GoalItem item) => _mutate(() => repository.saveGoalItem(item));
  Future<void> deleteGoalItem(int id) => _mutate(() => repository.deleteGoalItem(id));
  Future<void> deleteGoal(int id) => _mutate(() => repository.deleteGoal(id));
  Future<int> addContribution(GoalContribution contribution) =>
      _mutate(() => repository.addContribution(contribution));
  Future<void> deleteContribution(int id) => _mutate(() => repository.deleteContribution(id));

  Future<int> saveRecurring(Recurring recurring) =>
      _mutate(() => repository.saveRecurring(recurring), syncNotifications: true);
  Future<void> deleteRecurring(int id) =>
      _mutate(() => repository.deleteRecurring(id), syncNotifications: true);
  Future<int> postRecurring(Recurring recurring, DateTime date) =>
      _mutate(() => repository.postRecurring(recurring, date), syncNotifications: true);
  Future<void> skipRecurring(Recurring recurring) =>
      _mutate(() => repository.skipRecurring(recurring), syncNotifications: true);

  Future<void> reloadAll() => reload();

  // -------------------------------------------------------------------------
  // پشتیبان آنلاین
  // -------------------------------------------------------------------------

  Future<BackupInfo> createOnlineBackup() async {
    try {
      return await repository.createOnlineBackup();
    } on AppException {
      rethrow;
    } on ApiException catch (e) {
      throw AppException(e.message);
    }
  }

  Future<List<BackupInfo>> listOnlineBackups() async {
    try {
      return await repository.listOnlineBackups();
    } on AppException {
      rethrow;
    } on ApiException catch (e) {
      throw AppException(e.message);
    }
  }

  Future<int> restoreOnlineBackup(int id) async {
    final count = await repository.restoreOnlineBackup(id);
    await reload();
    return count;
  }

  Future<int> restoreFromJson(Map<String, dynamic> backup) async {
    final count = await repository.restoreFromJson(backup);
    await reload();
    return count;
  }
}
