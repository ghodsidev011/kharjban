import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'screens/auth/login_screen.dart';
import 'screens/lock/lock_screen.dart';
import 'screens/shell/main_shell.dart';
import 'state/app_state.dart';

class KharjbanApp extends StatelessWidget {
  const KharjbanApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeMode = context.select<AppState, ThemeMode>((s) => s.themeMode);
    return MaterialApp(
      title: 'خرج‌بان',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      locale: const Locale('fa', 'IR'),
      supportedLocales: const [Locale('fa', 'IR')],
      // شامل تقویم و متن‌های فارسی Material، Cupertino و Widgets
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: const AppGate(),
    );
  }
}

/// دروازهٔ ورود: اسپلش، خطای بارگذاری، قفل PIN و پوستهٔ اصلی.
class AppGate extends StatefulWidget {
  const AppGate({super.key});

  @override
  State<AppGate> createState() => _AppGateState();
}

class _AppGateState extends State<AppGate> with WidgetsBindingObserver {
  bool _locked = false;
  bool _wasBackgrounded = false;
  bool _wasLoggedIn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _locked = context.read<AppState>().lockEnabled;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _wasBackgrounded = true;
    if (state == AppLifecycleState.resumed && _wasBackgrounded) {
      _wasBackgrounded = false;
      final app = context.read<AppState>();
      if (app.lockEnabled && !_locked) {
        setState(() => _locked = true);
      }
      // تغییرهای گوشی دیگر را وقتی برنامه دوباره باز می‌شود بگیر.
      if (!app.lockEnabled) unawaited(app.refreshSilently());
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    if (state.loggedIn && !_wasLoggedIn) {
      // قفل رمز فقط وقتی پرسیده می‌شود که نشست قبلی با باز شدن برنامه بازیابی
      // شده باشد. ورود تازه با کد پیامکی نیاز به رمز ۴ رقمی ندارد.
      _wasLoggedIn = true;
      _locked = state.lockEnabled && !state.freshLogin;
      state.consumeFreshLogin();
    } else if (!state.loggedIn && _wasLoggedIn) {
      _wasLoggedIn = false;
      _locked = false;
    }
    if (state.loading) return const _SplashScreen();
    if (state.loadError != null) {
      return _LoadErrorScreen(message: state.loadError!, onRetry: () => state.init());
    }
    if (!state.loggedIn || state.needsName) return const LoginScreen();
    if (_locked && state.lockEnabled) {
      return LockScreen(onUnlocked: () => setState(() => _locked = false));
    }
    return const MainShell();
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0A5B54), Color(0xFF12897D), Color(0xFF0E6E66)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                ),
                child: const Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 44),
              ),
              const SizedBox(height: 18),
              const Text(
                'خرج‌بان',
                style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 30, fontWeight: FontWeight.w800, color: Colors.white),
              ),
              const SizedBox(height: 6),
              Text(
                'مدیریت مالی شخصی',
                style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 14, color: Colors.white.withValues(alpha: 0.8)),
              ),
              const SizedBox(height: 28),
              const SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(strokeWidth: 2.6, color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoadErrorScreen extends StatelessWidget {
  const _LoadErrorScreen({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline_rounded, size: 56, color: AppColors.danger),
                const SizedBox(height: 14),
                Text('بارگذاری اطلاعات ممکن نشد', style: context.texts.titleMedium),
                const SizedBox(height: 8),
                Text(
                  'لطفاً دوباره تلاش کنید. اگر مشکل ادامه داشت، برنامه را ببندید و باز کنید.',
                  textAlign: TextAlign.center,
                  style: context.texts.bodySmall?.copyWith(color: context.secondaryText),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('تلاش دوباره'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
