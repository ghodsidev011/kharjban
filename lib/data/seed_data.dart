/// دسته‌بندی‌های پیش‌فرض درختی. کاربر می‌تواند آن‌ها را ویرایش یا حذف کند.
class SeedCategory {
  const SeedCategory(this.id, this.name, this.type, this.parentId, this.icon, this.color);
  final int id;
  final String name;
  final String type;
  final int? parentId;
  final String icon;
  final int color;
}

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
