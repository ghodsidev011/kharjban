import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kharjban/app.dart';
import 'package:kharjban/data/finance_repository.dart';
import 'package:kharjban/data/models.dart';
import 'package:kharjban/state/app_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'support/test_helpers.dart';

/// سرور آزمایشی که پاسخ خروجش تا آزاد شدن درگاه معلق می‌ماند.
class _SlowLogoutBackend extends MemoryBackend {
  final Completer<void> _gate = Completer<void>();

  void release() {
    if (!_gate.isCompleted) _gate.complete();
  }

  @override
  Future<void> logout() async {
    await _gate.future;
    await super.logout();
  }
}

/// تست ورود آنلاین با شمارهٔ موبایل و کد پیامکی و پشتیبان آنلاین.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late TestEnv env;

  setUpAll(loadAppFonts);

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
      child: const KharjbanApp(),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('ورود با شمارهٔ موبایل و کد پیامکی', (tester) async {
    env = await TestEnv.create(loggedIn: false);
    await pumpApp(tester);

    expect(find.text('ورود به حساب'), findsOneWidget);
    expect(env.state.loggedIn, isFalse);

    // شمارهٔ نامعتبر رد می‌شود.
    await tester.enterText(find.byType(TextField).first, '12345');
    await tester.tap(find.text('دریافت کد تأیید'));
    await tester.pump();
    expect(find.textContaining('شمارهٔ موبایل معتبر نیست'), findsOneWidget);
    expect(env.backend.lastOtpPhone, isNull);

    // شمارهٔ درست با ارقام فارسی.
    await tester.enterText(find.byType(TextField).first, '۰۹۱۲۳۴۵۶۷۸۹');
    await tester.tap(find.text('دریافت کد تأیید'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(env.backend.lastOtpPhone, '09123456789');
    expect(find.text('کد تأیید را وارد کنید'), findsOneWidget);
    expect(find.textContaining('حالت تست'), findsOneWidget);

    // کد اشتباه.
    await tester.enterText(find.byType(TextField).first, '000000');
    await tester.tap(find.text('ورود به خرج‌بان'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('کد اشتباه'), findsOneWidget);
    expect(env.state.loggedIn, isFalse);

    // کد درست: بعد از تأیید کد، نام نمایشی (اختیاری) پرسیده می‌شود.
    await tester.enterText(find.byType(TextField).first, '123456');
    await tester.tap(find.text('ورود به خرج‌بان'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expect(env.state.loggedIn, isTrue);
    expect(env.state.phone, '09123456789');
    expect(env.state.needsName, isTrue);
    expect(find.text('اسم شما چیست؟'), findsOneWidget);
    expect(find.text('ثبت تراکنش'), findsNothing);

    // رد کردن نام: نام پیش‌فرض «کاربر» و ورود به برنامه.
    await tester.tap(find.text('رد کردن و ورود با نام «کاربر»'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expect(env.state.needsName, isFalse);
    expect(env.state.userName, 'کاربر');
    expect(env.backend.user?.name, 'کاربر');
    // داده‌های پیش‌فرض از سرور بارگذاری شده‌اند.
    expect(env.state.accounts.map((a) => a.name), contains('نقد'));
    expect(env.state.categories.length, 37);
    expect(find.text('ثبت تراکنش'), findsWidgets);

    // خروج از حساب، دوباره صفحهٔ ورود را نشان می‌دهد.
    await env.state.logout();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('ورود به حساب'), findsOneWidget);

    // ورود دوباره فقط با شماره و کد؛ این بار نام وارد می‌شود.
    await tester.enterText(find.byType(TextField).first, '۰۹۱۲۳۴۵۶۷۸۹');
    await tester.tap(find.text('دریافت کد تأیید'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(TextField).first, '123456');
    await tester.tap(find.text('ورود به خرج‌بان'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('اسم شما چیست؟'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'مریم');
    await tester.tap(find.text('ورود به خرج‌بان'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(env.state.needsName, isFalse);
    expect(env.backend.user?.name, 'مریم');
    expect(env.state.userName, 'مریم');
    expect(find.text('ثبت تراکنش'), findsWidgets);
  });

  testWidgets('همگام‌سازی با سرور و پشتیبان آنلاین', (tester) async {
    env = await TestEnv.create();
    await env.state.saveAccount(const Account(name: 'بانک', type: 'bank', initialBalance: 1000000));
    await env.state.saveTransaction(Txn(
      type: 'expense',
      amount: 250000,
      accountId: 1,
      date: DateTime(2026, 12, 20),
      note: 'خرید تست',
    ));
    expect(env.state.transactions.length, 1);
    expect(env.backend.pushCount, greaterThan(0));

    // پشتیبان آنلاین ساخته می‌شود.
    final info = await env.state.createOnlineBackup();
    expect(info.transactions, 1);
    final backups = await env.state.listOnlineBackups();
    expect(backups.length, 1);

    // تغییر داده و سپس بازیابی از پشتیبان آنلاین.
    await env.state.deleteTransaction(env.state.transactions.single.id!);
    await env.state.deleteAccount(2);
    expect(env.state.transactions, isEmpty);
    expect(env.state.accounts.length, 1);

    final restored = await env.state.restoreOnlineBackup(info.id);
    expect(restored, 1);
    expect(env.state.transactions.length, 1);
    expect(env.state.transactions.single.note, 'خرید تست');
    expect(env.state.accounts.length, 2);

    // همگام‌سازی از سرور: تغییر مستقیم روی سرور (گوشی دیگر) در اپ دیده می‌شود.
    final remote = env.backend.rawData;
    (remote['transactions'] as List).add({
      'id': 99,
      'type': 'income',
      'amount': 777000,
      'account_id': 1,
      'to_account_id': null,
      'category_id': null,
      'date': '2026-12-21',
      'note': 'از گوشی دیگر',
      'tags': '[]',
      'receipt_file': null,
      'recurring_id': null,
      'ref_type': null,
      'ref_id': null,
      'created_at': '2026-12-21T10:00:00.000Z',
    });
    await env.state.refreshFromServer();
    expect(env.state.transactions.length, 2);
    expect(env.state.transactions.any((t) => t.note == 'از گوشی دیگر'), isTrue);
  });

  test('خروج از حساب فوری است و منتظر پاسخ سرور نمی‌ماند', () async {
    final backend = _SlowLogoutBackend();
    final state = AppState(repository: FinanceRepository(backend), notificationsEnabled: false);
    await state.init();
    expect(state.loggedIn, isTrue);

    final watch = Stopwatch()..start();
    await state.logout();
    watch.stop();

    expect(state.loggedIn, isFalse);
    expect(state.accounts, isEmpty);
    expect(watch.elapsedMilliseconds, lessThan(500));
    backend.release();
    await Future<void>.delayed(Duration.zero);
  });

  testWidgets('بعد از خروج و ورود دوباره با کد پیامکی، رمز ۴ رقمی پرسیده نمی‌شود', (tester) async {
    env = await TestEnv.create();
    await env.state.enableLock('1234');
    await pumpApp(tester);

    // با باز شدن برنامه روی نشست قبلی، قفل رمز پرسیده می‌شود.
    expect(find.textContaining('رمز ۴ رقمی'), findsOneWidget);

    // خروج از حساب بدون پرسیدن رمز.
    await env.state.logout();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('ورود به حساب'), findsOneWidget);

    // ورود دوباره فقط با شماره و کد پیامکی.
    await tester.enterText(find.byType(TextField).first, '۰۹۱۲۳۴۵۶۷۸۹');
    await tester.tap(find.text('دریافت کد تأیید'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(TextField).first, '123456');
    await tester.tap(find.text('ورود به خرج‌بان'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    // نام نمایشی اختیاری است؛ اگر پرسیده شد رد می‌کنیم.
    if (find.text('اسم شما چیست؟').evaluate().isNotEmpty) {
      await tester.tap(find.text('رد کردن و ورود با نام «کاربر»'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
    }

    expect(env.state.loggedIn, isTrue);
    expect(env.state.lockEnabled, isTrue);
    expect(find.textContaining('رمز ۴ رقمی'), findsNothing);
    expect(find.text('ثبت تراکنش'), findsWidgets);
  });
}
