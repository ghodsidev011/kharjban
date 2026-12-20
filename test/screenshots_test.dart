import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kharjban/app.dart';
import 'package:kharjban/state/app_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'support/demo_data.dart';
import 'support/test_helpers.dart';

/// تولید اسکرین‌شات‌های صفحات اصلی با دادهٔ نمونه.
/// اجرا: flutter test test/screenshots_test.dart
/// خروجی در پوشهٔ screenshots/ ذخیره می‌شود.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final boundaryKey = GlobalKey();
  late TestEnv env;

  setUpAll(() async {
    await loadAppFonts();
    env = await TestEnv.create();
    await DemoData.seed(env.state);
    await env.state.setThemeMode('light');
  });

  tearDownAll(() async {
    await env.dispose();
  });

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    tester.view.padding = const FakeViewPadding(top: 141, bottom: 102);
    tester.view.viewPadding = const FakeViewPadding(top: 141, bottom: 102);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetPadding();
      tester.view.resetViewPadding();
    });
    await tester.pumpWidget(RepaintBoundary(
      key: boundaryKey,
      child: ChangeNotifierProvider<AppState>.value(
        value: env.state,
        child: const KharjbanApp(),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> capture(WidgetTester tester, String name) async {
    final boundary = boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    dynamic bytes;
    // در تست‌ها سایه‌ها به‌طور پیش‌فرض با کادر مشکی رسم می‌شوند؛ فقط هنگام گرفتن تصویر
    // واقعی می‌شوند و بلافاصله به حالت اول برمی‌گردند تا بررسی‌های پایان تست پاس شوند.
    try {
      debugDisableShadows = false;
      boundary.markNeedsPaint();
      await tester.pump(const Duration(milliseconds: 100));
      // toImage باید خارج از FakeAsync اجرا شود تا تست در پایان معلق نماند.
      bytes = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 3.0);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        return data;
      });
    } finally {
      debugDisableShadows = true;
    }
    final dir = Directory('screenshots')..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List(), flush: true);
    final pending = tester.takeException();
    expect(pending, isNull, reason: 'خطای نمایش در اسکرین‌شات $name');
  }

  Future<void> tapTab(WidgetTester tester, String label) async {
    final finder = find.descendant(of: find.byType(NavigationBar), matching: find.text(label));
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// بستن صفحهٔ روی پشته (مستقل از شکل دکمهٔ بازگشت).
  Future<void> popPage(WidgetTester tester) async {
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
  }

  testWidgets('۰۱ خانه روشن', (tester) async {
    await pumpApp(tester);
    await capture(tester, '01_home_light');
  });

  testWidgets('۰۲ ویرایشگر تراکنش', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('ثبت تراکنش'));
    await tester.pump();
    // فیلد مبلغ فوکوس دارد و مکان‌نما چشمک می‌زند؛ پس pumpAndSettle استفاده نمی‌شود.
    await tester.pump(const Duration(milliseconds: 700));
    await capture(tester, '02_transaction_editor');
    await popPage(tester);
  });

  testWidgets('۰۳ تراکنش‌ها', (tester) async {
    await pumpApp(tester);
    await tapTab(tester, 'تراکنش‌ها');
    await capture(tester, '03_transactions');
  });

  testWidgets('۰۴ گزارش‌ها', (tester) async {
    await pumpApp(tester);
    await tapTab(tester, 'گزارش‌ها');
    await capture(tester, '04_reports');
  });

  testWidgets('۰۵ گزارش‌ها - روند و ترازنامه', (tester) async {
    await pumpApp(tester);
    await tapTab(tester, 'گزارش‌ها');
    await tester.dragFrom(const Offset(195, 560), const Offset(0, -760));
    await tester.pumpAndSettle();
    await capture(tester, '05_reports_trend');
  });

  testWidgets('۰۶ بودجه', (tester) async {
    await pumpApp(tester);
    await tapTab(tester, 'بودجه');
    await capture(tester, '06_budgets');
  });

  testWidgets('۰۷ بیشتر', (tester) async {
    await pumpApp(tester);
    await tapTab(tester, 'بیشتر');
    await capture(tester, '07_more');
  });

  testWidgets('۰۸ اهداف پس‌انداز', (tester) async {
    await pumpApp(tester);
    await tapTab(tester, 'بیشتر');
    await tester.ensureVisible(find.text('اهداف پس‌انداز'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('اهداف پس‌انداز'));
    await tester.pumpAndSettle();
    await capture(tester, '08_goals');
    await popPage(tester);
  });

  testWidgets('۰۹ بدهی‌ها و طلب‌ها', (tester) async {
    await pumpApp(tester);
    await tapTab(tester, 'بیشتر');
    await tester.ensureVisible(find.text('بدهی‌ها و طلب‌ها'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('بدهی‌ها و طلب‌ها'));
    await tester.pumpAndSettle();
    await capture(tester, '09_debts');
    await popPage(tester);
  });

  testWidgets('۱۲ حساب‌ها و کارت‌ها', (tester) async {
    await pumpApp(tester);
    await tapTab(tester, 'بیشتر');
    await tester.ensureVisible(find.text('حساب‌ها و کیف پول‌ها'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حساب‌ها و کیف پول‌ها'));
    await tester.pumpAndSettle();
    await capture(tester, '12_accounts');
    await popPage(tester);
  });

  testWidgets('۱۰ خانه تاریک', (tester) async {
    await env.state.setThemeMode('dark');
    await pumpApp(tester);
    await capture(tester, '10_home_dark');
    await env.state.setThemeMode('light');
  });

  testWidgets('۱۱ اسپلش با نام جدید', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    tester.view.padding = const FakeViewPadding(top: 141, bottom: 102);
    tester.view.viewPadding = const FakeViewPadding(top: 141, bottom: 102);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetPadding();
      tester.view.resetViewPadding();
    });
    // وضعیت بارگذاری‌نشده تا صفحهٔ اسپلش با نام «خرج‌بان» نمایش داده شود.
    final loadingState = AppState(repository: env.repository, notificationsEnabled: false);
    await tester.pumpWidget(RepaintBoundary(
      key: boundaryKey,
      child: ChangeNotifierProvider<AppState>.value(
        value: loadingState,
        child: const KharjbanApp(),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await capture(tester, '11_splash');
    // توقف انیمیشن چرخ بارگذاری پیش از پایان تست
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
