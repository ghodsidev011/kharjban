import 'dart:convert';

import '../core/utils/jalali.dart';

// مدل‌های دادهٔ خرج‌بان. همهٔ مبالغ به «تومان» و عدد صحیح هستند.

int _int(dynamic v, [int fallback = 0]) {
  if (v == null) return fallback;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString()) ?? fallback;
}

double _double(dynamic v, [double fallback = 0]) {
  if (v == null) return fallback;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString()) ?? fallback;
}

int? _intOrNull(dynamic v) => v is num ? v.toInt() : (v == null ? null : int.tryParse(v.toString()));

String _str(dynamic v, [String fallback = '']) => v?.toString() ?? fallback;
String? _strOrNull(dynamic v) => v?.toString();

List<String> _tags(dynamic v) {
  if (v == null) return const [];
  if (v is List) return v.map((e) => e.toString()).toList();
  final s = v.toString().trim();
  if (s.isEmpty) return const [];
  try {
    final decoded = jsonDecode(s);
    if (decoded is List) return decoded.map((e) => e.toString()).toList();
  } catch (_) {
    // دادهٔ قدیمی: جداشده با ویرگول
  }
  return s.split(',').where((e) => e.trim().isNotEmpty).toList();
}

class Account {
  const Account({
    this.id,
    required this.name,
    required this.type,
    this.initialBalance = 0,
    this.color = 0xFF0E7C72,
    this.icon = 'wallet',
    this.cardNumber,
    this.note,
    this.archived = false,
    this.createdAt,
  });

  final int? id;
  final String name;

  /// cash | bank | savings
  final String type;
  final int initialBalance;
  final int color;
  final String icon;
  final String? cardNumber;
  final String? note;
  final bool archived;
  final DateTime? createdAt;

  static const typeLabels = {
    'cash': 'نقد',
    'bank': 'کارت بانکی',
    'savings': 'پس‌انداز',
  };

  String get typeLabel => typeLabels[type] ?? 'سایر';

  factory Account.fromMap(Map<String, Object?> m) => Account(
        id: _intOrNull(m['id']),
        name: _str(m['name']),
        type: _str(m['type'], 'cash'),
        initialBalance: _int(m['initial_balance']),
        color: _int(m['color'], 0xFF0E7C72),
        icon: _str(m['icon'], 'wallet'),
        cardNumber: _strOrNull(m['card_number']),
        note: _strOrNull(m['note']),
        archived: _int(m['archived']) == 1,
        createdAt: tryDateFromIso(_strOrNull(m['created_at'])),
      );

  Map<String, Object?> toMap({bool includeId = true}) => {
        if (includeId && id != null) 'id': id,
        'name': name.trim(),
        'type': type,
        'initial_balance': initialBalance,
        'color': color,
        'icon': icon,
        'card_number': _nullIfEmpty(cardNumber),
        'note': _nullIfEmpty(note),
        'archived': archived ? 1 : 0,
        'created_at': isoFromDate(createdAt ?? DateTime.now()),
      };

  Account copyWith({
    int? id,
    String? name,
    String? type,
    int? initialBalance,
    int? color,
    String? icon,
    String? cardNumber,
    String? note,
    bool? archived,
  }) =>
      Account(
        id: id ?? this.id,
        name: name ?? this.name,
        type: type ?? this.type,
        initialBalance: initialBalance ?? this.initialBalance,
        color: color ?? this.color,
        icon: icon ?? this.icon,
        cardNumber: cardNumber ?? this.cardNumber,
        note: note ?? this.note,
        archived: archived ?? this.archived,
        createdAt: createdAt,
      );
}

class Category {
  const Category({
    this.id,
    required this.name,
    required this.type,
    this.parentId,
    this.icon = 'other',
    this.color = 0xFF0E7C72,
    this.archived = false,
    this.sortOrder = 0,
    this.createdAt,
  });

  final int? id;
  final String name;

  /// expense | income
  final String type;
  final int? parentId;
  final String icon;
  final int color;
  final bool archived;
  final int sortOrder;
  final DateTime? createdAt;

  bool get isRoot => parentId == null;
  String get typeLabel => type == 'income' ? 'درآمد' : 'هزینه';

  factory Category.fromMap(Map<String, Object?> m) => Category(
        id: _intOrNull(m['id']),
        name: _str(m['name']),
        type: _str(m['type'], 'expense'),
        parentId: _intOrNull(m['parent_id']),
        icon: _str(m['icon'], 'other'),
        color: _int(m['color'], 0xFF0E7C72),
        archived: _int(m['archived']) == 1,
        sortOrder: _int(m['sort_order']),
        createdAt: tryDateFromIso(_strOrNull(m['created_at'])),
      );

  Map<String, Object?> toMap({bool includeId = true}) => {
        if (includeId && id != null) 'id': id,
        'name': name.trim(),
        'type': type,
        'parent_id': parentId,
        'icon': icon,
        'color': color,
        'archived': archived ? 1 : 0,
        'sort_order': sortOrder,
        'created_at': isoFromDate(createdAt ?? DateTime.now()),
      };

  Category copyWith({
    int? id,
    String? name,
    String? type,
    int? parentId,
    bool clearParent = false,
    String? icon,
    int? color,
    bool? archived,
    int? sortOrder,
  }) =>
      Category(
        id: id ?? this.id,
        name: name ?? this.name,
        type: type ?? this.type,
        parentId: clearParent ? null : (parentId ?? this.parentId),
        icon: icon ?? this.icon,
        color: color ?? this.color,
        archived: archived ?? this.archived,
        sortOrder: sortOrder ?? this.sortOrder,
        createdAt: createdAt,
      );
}

class Txn {
  const Txn({
    this.id,
    required this.type,
    required this.amount,
    required this.accountId,
    this.toAccountId,
    this.categoryId,
    required this.date,
    this.note,
    this.tags = const [],
    this.receiptFile,
    this.recurringId,
    this.refType,
    this.refId,
    this.createdAt,
  });

  final int? id;

  /// income | expense | transfer
  final String type;
  final int amount;
  final int accountId;
  final int? toAccountId;
  final int? categoryId;
  final DateTime date;
  final String? note;
  final List<String> tags;
  final String? receiptFile;
  final int? recurringId;
  final String? refType;
  final int? refId;
  final DateTime? createdAt;

  bool get isIncome => type == 'income';
  bool get isExpense => type == 'expense';
  bool get isTransfer => type == 'transfer';

  static const typeLabels = {
    'income': 'درآمد',
    'expense': 'هزینه',
    'transfer': 'انتقال',
  };

  String get typeLabel => typeLabels[type] ?? type;

  factory Txn.fromMap(Map<String, Object?> m) => Txn(
        id: _intOrNull(m['id']),
        type: _str(m['type'], 'expense'),
        amount: _int(m['amount']),
        accountId: _int(m['account_id']),
        toAccountId: _intOrNull(m['to_account_id']),
        categoryId: _intOrNull(m['category_id']),
        date: dateFromIso(_strOrNull(m['date'])),
        note: _strOrNull(m['note']),
        tags: _tags(m['tags']),
        receiptFile: _strOrNull(m['receipt_file']),
        recurringId: _intOrNull(m['recurring_id']),
        refType: _strOrNull(m['ref_type']),
        refId: _intOrNull(m['ref_id']),
        createdAt: DateTime.tryParse(_str(m['created_at'])),
      );

  Map<String, Object?> toMap({bool includeId = true}) => {
        if (includeId && id != null) 'id': id,
        'type': type,
        'amount': amount,
        'account_id': accountId,
        'to_account_id': toAccountId,
        'category_id': categoryId,
        'date': isoFromDate(date),
        'note': _nullIfEmpty(note),
        'tags': jsonEncode(tags),
        'receipt_file': _nullIfEmpty(receiptFile),
        'recurring_id': recurringId,
        'ref_type': refType,
        'ref_id': refId,
        'created_at': (createdAt ?? DateTime.now()).toIso8601String(),
      };

  Txn copyWith({
    int? id,
    String? type,
    int? amount,
    int? accountId,
    int? toAccountId,
    bool clearToAccount = false,
    int? categoryId,
    bool clearCategory = false,
    DateTime? date,
    String? note,
    List<String>? tags,
    String? receiptFile,
    bool clearReceipt = false,
    int? recurringId,
    String? refType,
    int? refId,
    DateTime? createdAt,
  }) =>
      Txn(
        id: id ?? this.id,
        type: type ?? this.type,
        amount: amount ?? this.amount,
        accountId: accountId ?? this.accountId,
        toAccountId: clearToAccount ? null : (toAccountId ?? this.toAccountId),
        categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
        date: date ?? this.date,
        note: note ?? this.note,
        tags: tags ?? this.tags,
        receiptFile: clearReceipt ? null : (receiptFile ?? this.receiptFile),
        recurringId: recurringId ?? this.recurringId,
        refType: refType ?? this.refType,
        refId: refId ?? this.refId,
        createdAt: createdAt ?? this.createdAt,
      );
}

class Budget {
  const Budget({
    this.id,
    required this.categoryId,
    required this.amount,
    required this.jy,
    required this.jm,
  });

  final int? id;
  final int categoryId;
  final int amount;
  final int jy;
  final int jm;

  factory Budget.fromMap(Map<String, Object?> m) => Budget(
        id: _intOrNull(m['id']),
        categoryId: _int(m['category_id']),
        amount: _int(m['amount']),
        jy: _int(m['jy']),
        jm: _int(m['jm']),
      );

  Map<String, Object?> toMap({bool includeId = true}) => {
        if (includeId && id != null) 'id': id,
        'category_id': categoryId,
        'amount': amount,
        'jy': jy,
        'jm': jm,
      };

  Budget copyWith({int? id, int? categoryId, int? amount, int? jy, int? jm}) => Budget(
        id: id ?? this.id,
        categoryId: categoryId ?? this.categoryId,
        amount: amount ?? this.amount,
        jy: jy ?? this.jy,
        jm: jm ?? this.jm,
      );
}

class Debt {
  const Debt({
    this.id,
    required this.title,
    required this.type,
    this.counterparty,
    required this.totalAmount,
    this.installmentCount = 1,
    required this.dueDate,
    this.accountId,
    this.note,
    this.archived = false,
    this.createdAt,
  });

  final int? id;
  final String title;

  /// receivable (طلب) | payable (بدهی)
  final String type;
  final String? counterparty;
  final int totalAmount;
  final int installmentCount;
  final DateTime dueDate;
  final int? accountId;
  final String? note;
  final bool archived;
  final DateTime? createdAt;

  bool get isReceivable => type == 'receivable';
  String get typeLabel => isReceivable ? 'طلب' : 'بدهی';

  factory Debt.fromMap(Map<String, Object?> m) => Debt(
        id: _intOrNull(m['id']),
        title: _str(m['title']),
        type: _str(m['type'], 'payable'),
        counterparty: _strOrNull(m['counterparty']),
        totalAmount: _int(m['total_amount']),
        installmentCount: _int(m['installment_count'], 1).clamp(1, 1000),
        dueDate: dateFromIso(_strOrNull(m['due_date'])),
        accountId: _intOrNull(m['account_id']),
        note: _strOrNull(m['note']),
        archived: _int(m['archived']) == 1,
        createdAt: DateTime.tryParse(_str(m['created_at'])),
      );

  Map<String, Object?> toMap({bool includeId = true}) => {
        if (includeId && id != null) 'id': id,
        'title': title.trim(),
        'type': type,
        'counterparty': _nullIfEmpty(counterparty),
        'total_amount': totalAmount,
        'installment_count': installmentCount,
        'due_date': isoFromDate(dueDate),
        'account_id': accountId,
        'note': _nullIfEmpty(note),
        'archived': archived ? 1 : 0,
        'created_at': (createdAt ?? DateTime.now()).toIso8601String(),
      };

  Debt copyWith({
    int? id,
    String? title,
    String? type,
    String? counterparty,
    int? totalAmount,
    int? installmentCount,
    DateTime? dueDate,
    int? accountId,
    bool clearAccount = false,
    String? note,
    bool? archived,
  }) =>
      Debt(
        id: id ?? this.id,
        title: title ?? this.title,
        type: type ?? this.type,
        counterparty: counterparty ?? this.counterparty,
        totalAmount: totalAmount ?? this.totalAmount,
        installmentCount: installmentCount ?? this.installmentCount,
        dueDate: dueDate ?? this.dueDate,
        accountId: clearAccount ? null : (accountId ?? this.accountId),
        note: note ?? this.note,
        archived: archived ?? this.archived,
        createdAt: createdAt,
      );
}

class DebtPayment {
  const DebtPayment({
    this.id,
    required this.debtId,
    required this.amount,
    required this.date,
    this.accountId,
    this.note,
    this.createdAt,
  });

  final int? id;
  final int debtId;
  final int amount;
  final DateTime date;
  final int? accountId;
  final String? note;
  final DateTime? createdAt;

  factory DebtPayment.fromMap(Map<String, Object?> m) => DebtPayment(
        id: _intOrNull(m['id']),
        debtId: _int(m['debt_id']),
        amount: _int(m['amount']),
        date: dateFromIso(_strOrNull(m['date'])),
        accountId: _intOrNull(m['account_id']),
        note: _strOrNull(m['note']),
        createdAt: DateTime.tryParse(_str(m['created_at'])),
      );

  Map<String, Object?> toMap({bool includeId = true}) => {
        if (includeId && id != null) 'id': id,
        'debt_id': debtId,
        'amount': amount,
        'date': isoFromDate(date),
        'account_id': accountId,
        'note': _nullIfEmpty(note),
        'created_at': (createdAt ?? DateTime.now()).toIso8601String(),
      };
}

/// یک ثبت مبلغ خرده‌خرده برای بدهی/طلب (مثلاً «در تاریخ فلان ۵۰۰ هزار تومان»).
/// مبلغ کل هر بدهی/طلب برابر است با مبلغ پایه (totalAmount) به‌اضافهٔ جمع این ثبت‌ها.
class DebtEntry {
  const DebtEntry({
    this.id,
    required this.debtId,
    required this.amount,
    required this.date,
    this.note,
    this.createdAt,
  });

  final int? id;
  final int debtId;
  final int amount;
  final DateTime date;
  final String? note;
  final DateTime? createdAt;

  factory DebtEntry.fromMap(Map<String, Object?> m) => DebtEntry(
        id: _intOrNull(m['id']),
        debtId: _int(m['debt_id']),
        amount: _int(m['amount']),
        date: dateFromIso(_strOrNull(m['date'])),
        note: _strOrNull(m['note']),
        createdAt: DateTime.tryParse(_str(m['created_at'])),
      );

  Map<String, Object?> toMap({bool includeId = true}) => {
        if (includeId && id != null) 'id': id,
        'debt_id': debtId,
        'amount': amount,
        'date': isoFromDate(date),
        'note': _nullIfEmpty(note),
        'created_at': (createdAt ?? DateTime.now()).toIso8601String(),
      };

  DebtEntry copyWith({
    int? id,
    int? debtId,
    int? amount,
    DateTime? date,
    String? note,
    bool clearNote = false,
  }) =>
      DebtEntry(
        id: id ?? this.id,
        debtId: debtId ?? this.debtId,
        amount: amount ?? this.amount,
        date: date ?? this.date,
        note: clearNote ? null : (note ?? this.note),
        createdAt: createdAt,
      );
}

class Goal {
  const Goal({
    this.id,
    required this.title,
    required this.targetAmount,
    this.targetDate,
    this.color = 0xFF0E7C72,
    this.icon = 'flag',
    this.note,
    this.archived = false,
    this.createdAt,
  });

  final int? id;
  final String title;
  final int targetAmount;
  final DateTime? targetDate;
  final int color;
  final String icon;
  final String? note;
  final bool archived;
  final DateTime? createdAt;

  factory Goal.fromMap(Map<String, Object?> m) => Goal(
        id: _intOrNull(m['id']),
        title: _str(m['title']),
        targetAmount: _int(m['target_amount']),
        targetDate: tryDateFromIso(_strOrNull(m['target_date'])),
        color: _int(m['color'], 0xFF0E7C72),
        icon: _str(m['icon'], 'flag'),
        note: _strOrNull(m['note']),
        archived: _int(m['archived']) == 1,
        createdAt: DateTime.tryParse(_str(m['created_at'])),
      );

  Map<String, Object?> toMap({bool includeId = true}) => {
        if (includeId && id != null) 'id': id,
        'title': title.trim(),
        'target_amount': targetAmount,
        'target_date': targetDate == null ? null : isoFromDate(targetDate!),
        'color': color,
        'icon': icon,
        'note': _nullIfEmpty(note),
        'archived': archived ? 1 : 0,
        'created_at': (createdAt ?? DateTime.now()).toIso8601String(),
      };

  Goal copyWith({
    int? id,
    String? title,
    int? targetAmount,
    DateTime? targetDate,
    bool clearTargetDate = false,
    int? color,
    String? icon,
    String? note,
    bool? archived,
  }) =>
      Goal(
        id: id ?? this.id,
        title: title ?? this.title,
        targetAmount: targetAmount ?? this.targetAmount,
        targetDate: clearTargetDate ? null : (targetDate ?? this.targetDate),
        color: color ?? this.color,
        icon: icon ?? this.icon,
        note: note ?? this.note,
        archived: archived ?? this.archived,
        createdAt: createdAt,
      );
}

class GoalContribution {
  const GoalContribution({
    this.id,
    required this.goalId,
    required this.amount,
    required this.date,
    this.accountId,
    this.note,
    this.createdAt,
  });

  final int? id;
  final int goalId;
  final int amount;
  final DateTime date;
  final int? accountId;
  final String? note;
  final DateTime? createdAt;

  factory GoalContribution.fromMap(Map<String, Object?> m) => GoalContribution(
        id: _intOrNull(m['id']),
        goalId: _int(m['goal_id']),
        amount: _int(m['amount']),
        date: dateFromIso(_strOrNull(m['date'])),
        accountId: _intOrNull(m['account_id']),
        note: _strOrNull(m['note']),
        createdAt: DateTime.tryParse(_str(m['created_at'])),
      );

  Map<String, Object?> toMap({bool includeId = true}) => {
        if (includeId && id != null) 'id': id,
        'goal_id': goalId,
        'amount': amount,
        'date': isoFromDate(date),
        'account_id': accountId,
        'note': _nullIfEmpty(note),
        'created_at': (createdAt ?? DateTime.now()).toIso8601String(),
      };
}

/// یک قلم از اجزای مبلغ هدف پس‌انداز: ریال/تومان، دلار، لیر، یورو یا طلا (گرم).
/// [quantity] مقدار (تعداد یا گرم) و [unitPrice] قیمت هر واحد به تومان است؛ قیمت برای ریال لازم نیست
/// و برای بقیه می‌تواند خالی باشد. ارزش هر قلم = مقدار × قیمت واحد (برای ریال: خود مقدار).
class GoalItem {
  const GoalItem({
    this.id,
    required this.goalId,
    required this.kind,
    required this.quantity,
    this.unitPrice,
    this.createdAt,
  });

  final int? id;
  final int goalId;
  final String kind;
  final double quantity;
  final int? unitPrice;
  final DateTime? createdAt;

  static const List<String> kinds = ['rial', 'usd', 'try', 'eur', 'gold'];

  static String labelFor(String kind) {
    switch (kind) {
      case 'usd':
        return 'دلار';
      case 'try':
        return 'لیر';
      case 'eur':
        return 'یورو';
      case 'gold':
        return 'طلا';
      case 'rial':
      default:
        return 'تومان (ریال)';
    }
  }

  /// واحد مقدار برای نمایش و ورود عدد.
  static String unitFor(String kind) {
    switch (kind) {
      case 'usd':
        return 'دلار';
      case 'try':
        return 'لیر';
      case 'eur':
        return 'یورو';
      case 'gold':
        return 'گرم';
      case 'rial':
      default:
        return 'تومان';
    }
  }

  static String priceLabelFor(String kind) {
    switch (kind) {
      case 'usd':
        return 'قیمت هر دلار (تومان)';
      case 'try':
        return 'قیمت هر لیر (تومان)';
      case 'eur':
        return 'قیمت هر یورو (تومان)';
      case 'gold':
        return 'قیمت هر گرم طلا (تومان)';
      case 'rial':
      default:
        return 'قیمت هر واحد (تومان)';
    }
  }

  String get kindLabel => labelFor(kind);
  String get unitLabel => unitFor(kind);
  bool get isRial => kind == 'rial';

  /// ارزش این قلم به تومان. برای ریال خود مقدار است؛ برای بقیه مقدار × قیمت واحد.
  /// اگر قیمت واحد ثبت نشده باشد، ارزش آن صفر حساب می‌شود و فقط مقدارش نگه داشته می‌شود.
  int get valueToman {
    if (isRial) return quantity.round();
    final price = unitPrice;
    if (price == null || price <= 0) return 0;
    return (quantity * price).round();
  }

  factory GoalItem.fromMap(Map<String, Object?> m) => GoalItem(
        id: _intOrNull(m['id']),
        goalId: _int(m['goal_id']),
        kind: kinds.contains(_str(m['kind'], 'rial')) ? _str(m['kind'], 'rial') : 'rial',
        quantity: _double(m['quantity']),
        unitPrice: _intOrNull(m['unit_price']),
        createdAt: DateTime.tryParse(_str(m['created_at'])),
      );

  Map<String, Object?> toMap({bool includeId = true}) => {
        if (includeId && id != null) 'id': id,
        'goal_id': goalId,
        'kind': kinds.contains(kind) ? kind : 'rial',
        'quantity': quantity,
        'unit_price': isRial ? null : unitPrice,
        'created_at': (createdAt ?? DateTime.now()).toIso8601String(),
      };

  GoalItem copyWith({
    int? id,
    int? goalId,
    String? kind,
    double? quantity,
    int? unitPrice,
    bool clearUnitPrice = false,
  }) =>
      GoalItem(
        id: id ?? this.id,
        goalId: goalId ?? this.goalId,
        kind: kind ?? this.kind,
        quantity: quantity ?? this.quantity,
        unitPrice: clearUnitPrice ? null : (unitPrice ?? this.unitPrice),
        createdAt: createdAt,
      );
}

class Recurring {
  const Recurring({
    this.id,
    required this.title,
    required this.type,
    required this.amount,
    required this.accountId,
    this.categoryId,
    this.dayOfMonth = 1,
    required this.nextDueDate,
    this.reminderEnabled = true,
    this.reminderDaysBefore = 1,
    this.reminderHour = 9,
    this.active = true,
    this.note,
    this.createdAt,
  });

  final int? id;
  final String title;

  /// income | expense
  final String type;
  final int amount;
  final int accountId;
  final int? categoryId;
  final int dayOfMonth;
  final DateTime nextDueDate;
  final bool reminderEnabled;
  final int reminderDaysBefore;
  final int reminderHour;
  final bool active;
  final String? note;
  final DateTime? createdAt;

  bool get isIncome => type == 'income';
  String get typeLabel => isIncome ? 'درآمد' : 'هزینه';

  factory Recurring.fromMap(Map<String, Object?> m) => Recurring(
        id: _intOrNull(m['id']),
        title: _str(m['title']),
        type: _str(m['type'], 'expense'),
        amount: _int(m['amount']),
        accountId: _int(m['account_id']),
        categoryId: _intOrNull(m['category_id']),
        dayOfMonth: _int(m['day_of_month'], 1).clamp(1, 31),
        nextDueDate: dateFromIso(_strOrNull(m['next_due_date'])),
        reminderEnabled: _int(m['reminder_enabled'], 1) == 1,
        reminderDaysBefore: _int(m['reminder_days_before'], 1).clamp(0, 14),
        reminderHour: _int(m['reminder_hour'], 9).clamp(0, 23),
        active: _int(m['active'], 1) == 1,
        note: _strOrNull(m['note']),
        createdAt: DateTime.tryParse(_str(m['created_at'])),
      );

  Map<String, Object?> toMap({bool includeId = true}) => {
        if (includeId && id != null) 'id': id,
        'title': title.trim(),
        'type': type,
        'amount': amount,
        'account_id': accountId,
        'category_id': categoryId,
        'day_of_month': dayOfMonth,
        'next_due_date': isoFromDate(nextDueDate),
        'reminder_enabled': reminderEnabled ? 1 : 0,
        'reminder_days_before': reminderDaysBefore,
        'reminder_hour': reminderHour,
        'active': active ? 1 : 0,
        'note': _nullIfEmpty(note),
        'created_at': (createdAt ?? DateTime.now()).toIso8601String(),
      };

  Recurring copyWith({
    int? id,
    String? title,
    String? type,
    int? amount,
    int? accountId,
    int? categoryId,
    bool clearCategory = false,
    int? dayOfMonth,
    DateTime? nextDueDate,
    bool? reminderEnabled,
    int? reminderDaysBefore,
    int? reminderHour,
    bool? active,
    String? note,
  }) =>
      Recurring(
        id: id ?? this.id,
        title: title ?? this.title,
        type: type ?? this.type,
        amount: amount ?? this.amount,
        accountId: accountId ?? this.accountId,
        categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
        dayOfMonth: dayOfMonth ?? this.dayOfMonth,
        nextDueDate: nextDueDate ?? this.nextDueDate,
        reminderEnabled: reminderEnabled ?? this.reminderEnabled,
        reminderDaysBefore: reminderDaysBefore ?? this.reminderDaysBefore,
        reminderHour: reminderHour ?? this.reminderHour,
        active: active ?? this.active,
        note: note ?? this.note,
        createdAt: createdAt,
      );
}

String? _nullIfEmpty(String? value) {
  final v = value?.trim();
  return (v == null || v.isEmpty) ? null : v;
}
