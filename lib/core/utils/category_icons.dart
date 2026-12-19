import 'package:material_ui/material_ui.dart';

/// آیکون‌های قابل انتخاب برای حساب‌ها، دسته‌ها و اهداف.
const Map<String, IconData> kAppIcons = {
  // حساب‌ها
  'wallet': Icons.account_balance_wallet_rounded,
  'cash': Icons.payments_rounded,
  'bank': Icons.account_balance_rounded,
  'card': Icons.credit_card_rounded,
  'savings': Icons.savings_rounded,
  'coins': Icons.monetization_on_rounded,

  // دسته‌ها
  'restaurant': Icons.restaurant_rounded,
  'grocery': Icons.local_grocery_store_rounded,
  'cafe': Icons.local_cafe_rounded,
  'home': Icons.home_rounded,
  'bolt': Icons.bolt_rounded,
  'water': Icons.water_drop_rounded,
  'tools': Icons.build_rounded,
  'car': Icons.directions_car_rounded,
  'fuel': Icons.local_gas_station_rounded,
  'taxi': Icons.local_taxi_rounded,
  'shield': Icons.shield_rounded,
  'shopping': Icons.shopping_bag_rounded,
  'clothes': Icons.checkroom_rounded,
  'chair': Icons.chair_rounded,
  'devices': Icons.devices_rounded,
  'health': Icons.medical_services_rounded,
  'medicine': Icons.medication_rounded,
  'entertainment': Icons.sports_esports_rounded,
  'flight': Icons.flight_rounded,
  'subscriptions': Icons.subscriptions_rounded,
  'sport': Icons.fitness_center_rounded,
  'education': Icons.school_rounded,
  'book': Icons.menu_book_rounded,
  'internet': Icons.wifi_rounded,
  'phone': Icons.phone_android_rounded,
  'gift': Icons.card_giftcard_rounded,
  'charity': Icons.volunteer_activism_rounded,
  'debt': Icons.receipt_long_rounded,
  'other': Icons.category_rounded,
  'more': Icons.more_horiz_rounded,

  // درآمد
  'salary': Icons.work_rounded,
  'laptop': Icons.laptop_mac_rounded,
  'trending': Icons.trending_up_rounded,
  'store': Icons.storefront_rounded,
  'handshake': Icons.volunteer_activism_rounded,

  // اهداف
  'flag': Icons.flag_rounded,
  'beach': Icons.beach_access_rounded,
  'celebration': Icons.celebration_rounded,
  'bike': Icons.directions_bike_rounded,
  'pets': Icons.pets_rounded,
  'child': Icons.child_care_rounded,
  'ring': Icons.diamond_rounded,
  'house': Icons.cottage_rounded,
  'emergency': Icons.health_and_safety_rounded,
  'travel': Icons.luggage_rounded,
};

IconData appIcon(String? key) => kAppIcons[key] ?? Icons.category_rounded;

const List<String> kAccountIcons = ['wallet', 'cash', 'bank', 'card', 'savings', 'coins'];
const List<String> kCategoryIcons = [
  'restaurant', 'grocery', 'cafe', 'home', 'bolt', 'water', 'tools', //
  'car', 'fuel', 'taxi', 'shield', 'shopping', 'clothes', 'chair', 'devices',
  'health', 'medicine', 'entertainment', 'flight', 'subscriptions', 'sport',
  'education', 'book', 'internet', 'phone', 'gift', 'charity', 'debt',
  'other', 'more', 'salary', 'laptop', 'trending', 'store', 'handshake',
  'flag', 'beach', 'celebration', 'bike', 'pets', 'child', 'ring', 'house',
  'emergency', 'travel',
];
const List<String> kGoalIcons = [
  'flag', 'savings', 'house', 'car', 'travel', 'beach', 'celebration', //
  'bike', 'laptop', 'phone', 'ring', 'education', 'health', 'emergency',
  'gift', 'child', 'pets', 'coins',
];

/// رنگ‌های آمادهٔ اپ (ARGB).
const List<int> kPaletteColors = [
  0xFF0E7C72, // سبزآبی برند
  0xFF2F6FED, // آبی
  0xFF6C5CE7, // بنفش
  0xFFD64B8A, // صورتی
  0xFFE4572E, // نارنجی قرمز
  0xFFF2A33A, // نارنجی
  0xFFD4A017, // طلایی
  0xFF3E9B4F, // سبز
  0xFF1E9AA8, // فیروزه‌ای
  0xFF8D6E63, // قهوه‌ای
  0xFF5C6BC0, // نیلی
  0xFF78909C, // خاکستری آبی
];

Color colorFromInt(int? value, {Color fallback = const Color(0xFF0E7C72)}) =>
    value == null ? fallback : Color(value);
