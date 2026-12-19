import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// پایگاه دادهٔ محلی SQLite. همهٔ اطلاعات روی همان گوشی می‌ماند.
class AppDatabase {
  AppDatabase({this.factory, this.path});

  static final AppDatabase instance = AppDatabase();

  final DatabaseFactory? factory;
  final String? path;

  Database? _db;
  Future<Database>? _opening;

  static const int schemaVersion = 1;
  static const String fileName = 'hesabdar.db';

  bool get isCustom => path != null || factory != null;

  Future<Database> get database {
    if (_db != null) return Future.value(_db);
    _opening ??= _open();
    return _opening!;
  }

  Future<Database> _open() async {
    final dbFactory = factory ?? databaseFactory;
    final dbPath = path ?? p.join(await getDatabasesPath(), fileName);
    final db = await dbFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        singleInstance: !isCustom,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          await _createSchema(db);
          await _seed(db);
        },
      ),
    );
    _db = db;
    return db;
  }

  Future<void> close() async {
    final db = _db;
    _db = null;
    _opening = null;
    if (db != null) await db.close();
  }

  Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE accounts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        initial_balance INTEGER NOT NULL DEFAULT 0,
        color INTEGER NOT NULL DEFAULT 4287532146,
        icon TEXT NOT NULL DEFAULT 'wallet',
        card_number TEXT,
        note TEXT,
        archived INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        parent_id INTEGER REFERENCES categories(id) ON DELETE RESTRICT,
        icon TEXT NOT NULL DEFAULT 'other',
        color INTEGER NOT NULL DEFAULT 4287532146,
        archived INTEGER NOT NULL DEFAULT 0,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL,
        amount INTEGER NOT NULL,
        account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE RESTRICT,
        to_account_id INTEGER REFERENCES accounts(id) ON DELETE RESTRICT,
        category_id INTEGER REFERENCES categories(id) ON DELETE SET NULL,
        date TEXT NOT NULL,
        note TEXT,
        tags TEXT NOT NULL DEFAULT '[]',
        receipt_file TEXT,
        recurring_id INTEGER,
        ref_type TEXT,
        ref_id INTEGER,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_tx_date ON transactions(date)');
    await db.execute('CREATE INDEX idx_tx_account ON transactions(account_id)');
    await db.execute('CREATE INDEX idx_tx_category ON transactions(category_id)');

    await db.execute('''
      CREATE TABLE budgets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category_id INTEGER NOT NULL REFERENCES categories(id) ON DELETE CASCADE,
        amount INTEGER NOT NULL,
        jy INTEGER NOT NULL,
        jm INTEGER NOT NULL,
        UNIQUE(category_id, jy, jm)
      )
    ''');

    await db.execute('''
      CREATE TABLE debts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        type TEXT NOT NULL,
        counterparty TEXT,
        total_amount INTEGER NOT NULL,
        installment_count INTEGER NOT NULL DEFAULT 1,
        due_date TEXT NOT NULL,
        account_id INTEGER REFERENCES accounts(id) ON DELETE SET NULL,
        note TEXT,
        archived INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE debt_payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        debt_id INTEGER NOT NULL REFERENCES debts(id) ON DELETE CASCADE,
        amount INTEGER NOT NULL,
        date TEXT NOT NULL,
        account_id INTEGER REFERENCES accounts(id) ON DELETE SET NULL,
        note TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE goals (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        target_amount INTEGER NOT NULL,
        target_date TEXT,
        color INTEGER NOT NULL DEFAULT 4287532146,
        icon TEXT NOT NULL DEFAULT 'flag',
        note TEXT,
        archived INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE goal_contributions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        goal_id INTEGER NOT NULL REFERENCES goals(id) ON DELETE CASCADE,
        amount INTEGER NOT NULL,
        date TEXT NOT NULL,
        account_id INTEGER REFERENCES accounts(id) ON DELETE SET NULL,
        note TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE recurring (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        type TEXT NOT NULL,
        amount INTEGER NOT NULL,
        account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE RESTRICT,
        category_id INTEGER REFERENCES categories(id) ON DELETE SET NULL,
        day_of_month INTEGER NOT NULL DEFAULT 1,
        next_due_date TEXT NOT NULL,
        reminder_enabled INTEGER NOT NULL DEFAULT 1,
        reminder_days_before INTEGER NOT NULL DEFAULT 1,
        reminder_hour INTEGER NOT NULL DEFAULT 9,
        active INTEGER NOT NULL DEFAULT 1,
        note TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  Future<void> _seed(Database db) async {
    await db.insert('accounts', {
      'id': 1,
      'name': 'نقد',
      'type': 'cash',
      'initial_balance': 0,
      'color': 0xFF0E7C72,
      'icon': 'cash',
      'archived': 0,
      'created_at': DateTime.now().toIso8601String(),
    });

    final now = DateTime.now().toIso8601String();
    var order = 0;
    for (final c in seedCategories) {
      await db.insert('categories', {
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

    await db.insert('settings', {'key': 'user_name', 'value': 'احسان'});
    await db.insert('settings', {'key': 'theme_mode', 'value': 'system'});
  }
}

class SeedCategory {
  const SeedCategory(this.id, this.name, this.type, this.parentId, this.icon, this.color);
  final int id;
  final String name;
  final String type;
  final int? parentId;
  final String icon;
  final int color;
}

/// دسته‌بندی‌های پیش‌فرض درختی. کاربر می‌تواند آن‌ها را ویرایش یا حذف کند.
const List<SeedCategory> seedCategories = [
  // هزینه‌ها
  SeedCategory(1, 'خوراک و نوشیدنی', 'expense', null, 'restaurant', 0xFFE4572E),
  SeedCategory(2, 'خرید مواد غذایی', 'expense', 1, 'grocery', 0xFFE4572E),
  SeedCategory(3, 'رستوران و کافه', 'expense', 1, 'cafe', 0xFFE4572E),
  SeedCategory(4, 'مسکن', 'expense', null, 'home', 0xFF2F6FED),
  SeedCategory(5, 'اجاره', 'expense', 4, 'home', 0xFF2F6FED),
  SeedCategory(6, 'قبوض آب، برق و گاز', 'expense', 4, 'bolt', 0xFF2F6FED),
  SeedCategory(7, 'شارژ و تعمیرات', 'expense', 4, 'tools', 0xFF2F6FED),
  SeedCategory(8, 'حمل‌ونقل', 'expense', null, 'car', 0xFF1E9AA8),
  SeedCategory(9, 'بنزین', 'expense', 8, 'fuel', 0xFF1E9AA8),
  SeedCategory(10, 'تاکسی و مترو', 'expense', 8, 'taxi', 0xFF1E9AA8),
  SeedCategory(11, 'بیمه و تعمیر خودرو', 'expense', 8, 'shield', 0xFF1E9AA8),
  SeedCategory(12, 'خرید', 'expense', null, 'shopping', 0xFFD64B8A),
  SeedCategory(13, 'پوشاک', 'expense', 12, 'clothes', 0xFFD64B8A),
  SeedCategory(14, 'لوازم خانه', 'expense', 12, 'chair', 0xFFD64B8A),
  SeedCategory(15, 'کالای دیجیتال', 'expense', 12, 'devices', 0xFFD64B8A),
  SeedCategory(16, 'سلامت', 'expense', null, 'health', 0xFFD9433A),
  SeedCategory(17, 'دارو و درمان', 'expense', 16, 'medicine', 0xFFD9433A),
  SeedCategory(18, 'بیمه سلامت', 'expense', 16, 'shield', 0xFFD9433A),
  SeedCategory(19, 'سرگرمی', 'expense', null, 'entertainment', 0xFF6C5CE7),
  SeedCategory(20, 'سفر', 'expense', 19, 'flight', 0xFF6C5CE7),
  SeedCategory(21, 'اشتراک‌ها', 'expense', 19, 'subscriptions', 0xFF6C5CE7),
  SeedCategory(22, 'ورزش', 'expense', 19, 'sport', 0xFF6C5CE7),
  SeedCategory(23, 'آموزش', 'expense', null, 'education', 0xFF2F6FED),
  SeedCategory(24, 'کتاب و دوره', 'expense', 23, 'book', 0xFF2F6FED),
  SeedCategory(25, 'ارتباطات', 'expense', null, 'internet', 0xFF1E9AA8),
  SeedCategory(26, 'اینترنت', 'expense', 25, 'internet', 0xFF1E9AA8),
  SeedCategory(27, 'تلفن همراه', 'expense', 25, 'phone', 0xFF1E9AA8),
  SeedCategory(28, 'هدایا و خیریه', 'expense', null, 'gift', 0xFFD64B8A),
  SeedCategory(29, 'بدهی و اقساط', 'expense', null, 'debt', 0xFF8D6E63),
  SeedCategory(30, 'سایر هزینه‌ها', 'expense', null, 'more', 0xFF78909C),

  // درآمدها
  SeedCategory(31, 'حقوق و دستمزد', 'income', null, 'salary', 0xFF159A6A),
  SeedCategory(32, 'درآمد پروژه و فریلنسری', 'income', null, 'laptop', 0xFF2F6FED),
  SeedCategory(33, 'سود و سرمایه‌گذاری', 'income', null, 'trending', 0xFFD4A017),
  SeedCategory(34, 'فروش', 'income', null, 'store', 0xFF6C5CE7),
  SeedCategory(35, 'هدیه و کمک', 'income', null, 'gift', 0xFFD64B8A),
  SeedCategory(36, 'دریافت طلب', 'income', null, 'handshake', 0xFF0E7C72),
  SeedCategory(37, 'سایر درآمدها', 'income', null, 'other', 0xFF78909C),
];
