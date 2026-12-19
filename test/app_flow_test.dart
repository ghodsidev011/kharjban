import 'package:flutter_test/flutter_test.dart';
import 'package:hesabdar/app.dart';
import 'package:hesabdar/core/utils/jalali.dart';
import 'package:hesabdar/state/app_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'support/test_helpers.dart';

/// تست جریان کاربر: ثبت هزینه از صفحهٔ اصلی، اعتبارسنجی مبلغ و موجودی، و نمایش در فهرست.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late TestEnv env;

  setUpAll(loadAppFonts);

  setUp(() async {
    env = await TestEnv.create();
  });

  tearDown(() async {
    await env.dispose();
  });

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: env.state,
      child: const HesabdarApp(),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> openEditor(WidgetTester tester) async {
    await tester.tap(find.text('ثبت تراکنش'));
    await tester.pump();
    // فیلد مبلغ فوکوس دارد؛ به‌جای pumpAndSettle چند فریم جلو می‌بریم.
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> popPage(WidgetTester tester) async {
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
  }

  testWidgets('ثبت هزینه از صفحهٔ اصلی و نمایش آن در فهرست تراکنش‌ها', (tester) async {
    // موجودی اولیهٔ حساب نقد تا امکان ثبت هزینه وجود داشته باشد.
    await env.state.saveAccount(env.state.accountById(1)!.copyWith(initialBalance: 500000));
    await pumpApp(tester);

    // حالت خالی اولیه؛ کارت خالی در پایین صفحهٔ خانه است، پس ابتدا اسکرول می‌کنیم.
    expect(env.state.transactions, isEmpty);
    expect(find.text('هزینه بدون دسته'), findsNothing);
    await tester.dragFrom(const Offset(195, 620), const Offset(0, -760));
    await tester.pumpAndSettle();
    expect(find.text('هنوز تراکنشی ثبت نشده است'), findsOneWidget);

    await openEditor(tester);

    // ذخیره بدون مبلغ باید خطای اعتبارسنجی بدهد
    await tester.tap(find.widgetWithText(FilledButton, 'ثبت تراکنش'));
    await tester.pump();
    expect(find.text('مبلغ را وارد کنید (بیشتر از صفر).'), findsOneWidget);
    expect(env.state.transactions, isEmpty);

    // وارد کردن مبلغ با ارقام فارسی
    await tester.enterText(find.byType(TextFormField).first, '۵۰۰۰۰');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'ثبت تراکنش'));
    await tester.pumpAndSettle();

    // بازگشت به خانه و نمایش تراکنش در بخش «تراکنش‌های اخیر» (پایین صفحه)
    expect(find.text('ثبت تراکنش'), findsWidgets); // دکمهٔ شناور خانه
    await tester.dragFrom(const Offset(195, 620), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.text('هزینه بدون دسته'), findsOneWidget);
    expect(find.text('− ۵۰٬۰۰۰'), findsOneWidget);
    expect(find.text('هنوز تراکنشی ثبت نشده است'), findsNothing);
    expect(env.state.transactions.length, 1);
    expect(env.state.transactions.single.amount, 50000);
    final today = JalaliDate.today();
    expect(env.state.expenseInMonth(today.year, today.month), 50000);
    expect(env.state.accountBalance(1), 450000);

    // تب تراکنش‌ها
    final txnTab = find.descendant(of: find.byType(NavigationBar), matching: find.text('تراکنش‌ها'));
    await tester.tap(txnTab);
    await tester.pumpAndSettle();
    expect(find.text('هزینه بدون دسته'), findsOneWidget);
    expect(find.text('− ۵۰٬۰۰۰'), findsOneWidget);
  });

  testWidgets('هزینهٔ بیشتر از موجودی حساب رد می‌شود', (tester) async {
    await pumpApp(tester);
    await openEditor(tester);

    await tester.enterText(find.byType(TextFormField).first, '۱۰۰۰۰');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'ثبت تراکنش'));
    await tester.pumpAndSettle();

    // موجودی حساب «نقد» صفر است؛ تراکنش ثبت نمی‌شود و پیام مناسب نمایش داده می‌شود.
    expect(find.textContaining('موجودی «نقد» کافی نیست'), findsOneWidget);
    expect(env.state.transactions, isEmpty);
    expect(find.text('ثبت تراکنش'), findsWidgets); // هنوز در ویرایشگر هستیم

    await popPage(tester);
    expect(env.state.transactions, isEmpty);
    expect(find.text('هزینه بدون دسته'), findsNothing);
  });
}
