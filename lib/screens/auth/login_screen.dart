import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/persian.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_widgets.dart';
import '../../services/api_client.dart';
import '../../state/app_state.dart';

/// ورود به خرج‌بان: شمارهٔ موبایل و کد پیامکی.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phoneController = TextEditingController();
  final _codeController = TextEditingController();
  final _nameController = TextEditingController();
  final _codeFocus = FocusNode();

  int _step = 0; // 0 = شماره، 1 = کد، 2 = نام نمایشی (اختیاری)
  bool _busy = false;
  String? _error;
  String? _phone;
  OtpRequestResult? _otp;
  Timer? _timer;
  int _countdown = 0;

  @override
  void initState() {
    super.initState();
    // اگر کاربر قبلاً وارد شده ولی نامش ثبت نشده، مستقیم نام پرسیده می‌شود.
    if (context.read<AppState>().needsName) _step = 2;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _phoneController.dispose();
    _codeController.dispose();
    _nameController.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  static String normalizePhone(String input) {
    var p = Fa.toLatinDigits(input).replaceAll(RegExp(r'[\s\-()]'), '');
    if (p.startsWith('+98')) {
      p = '0${p.substring(3)}';
    } else if (p.startsWith('0098')) {
      p = '0${p.substring(4)}';
    } else if (p.startsWith('98') && p.length == 12) {
      p = '0${p.substring(2)}';
    } else if (p.startsWith('9') && p.length == 10) {
      p = '0$p';
    }
    return p;
  }

  void _startCountdown(int seconds) {
    _timer?.cancel();
    setState(() => _countdown = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_countdown <= 1) {
        t.cancel();
        setState(() => _countdown = 0);
      } else {
        setState(() => _countdown--);
      }
    });
  }

  Future<void> _sendCode({bool resend = false}) async {
    if (_busy) return;
    final phone = normalizePhone(_phoneController.text);
    if (!RegExp(r'^09\d{9}$').hasMatch(phone)) {
      setState(() => _error = 'شمارهٔ موبایل معتبر نیست. نمونه: ۰۹۱۲۳۴۵۶۷۸۹');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await context.read<AppState>().requestOtp(phone);
      if (!mounted) return;
      setState(() {
        _phone = phone;
        _otp = result;
        _step = 1;
        _codeController.clear();
        _error = null;
      });
      _startCountdown(result.resendIn);
      if (result.alreadySent) {
        showAppSnack(context, 'کد قبلی هنوز معتبر است. همان کد را وارد کنید.');
      } else if (resend) {
        showAppSnack(context, 'کد تأیید دوباره فرستاده شد.');
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _codeFocus.requestFocus();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e is AppException ? e.message : 'ارسال کد ممکن نشد. اتصال اینترنت را بررسی کنید و دوباره تلاش کنید.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    if (_busy) return;
    final code = Fa.toLatinDigits(_codeController.text).trim();
    if (!RegExp(r'^\d{4,8}$').hasMatch(code)) {
      setState(() => _error = 'کد تأیید را درست وارد کنید.');
      return;
    }
    if (_phone == null) {
      setState(() => _step = 0);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<AppState>().verifyOtp(_phone!, code);
      if (!mounted) return;
      // اگر نام نمایشی ثبت نشده باشد، مرحلهٔ نام نشان داده می‌شود؛ وگرنه AppGate
      // خودش صفحهٔ اصلی را نشان می‌دهد.
      if (context.read<AppState>().needsName) {
        setState(() => _step = 2);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e is AppException ? e.message : 'ورود ممکن نشد. اتصال اینترنت را بررسی کنید و دوباره تلاش کنید.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitName({bool skip = false}) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<AppState>().submitName(skip ? '' : _nameController.text);
      // پس از موفقیت، AppGate خودش صفحهٔ اصلی را نشان می‌دهد.
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e is AppException ? e.message : 'ذخیرهٔ نام ممکن نشد. دوباره تلاش کنید.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final otp = _otp;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0A5B54), Color(0xFF12897D), Color(0xFF0E6E66)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                    ),
                    child: const Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 42),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'خرج‌بان',
                    style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 30, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'مدیریت مالی شخصی آنلاین',
                    style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 13.5, color: Colors.white.withValues(alpha: 0.85)),
                  ),
                  const SizedBox(height: 22),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: context.colors.surface,
                      borderRadius: BorderRadius.circular(26),
                    ),
                    child: _step == 0
                        ? _buildPhoneStep(context)
                        : (_step == 1 ? _buildCodeStep(context, otp) : _buildNameStep(context)),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'ورود فقط با شمارهٔ موبایل و کد پیامکی انجام می‌شود. نام نمایشی اختیاری است.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 11.5, color: Colors.white.withValues(alpha: 0.8)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPhoneStep(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('ورود به حساب', style: context.texts.titleMedium?.copyWith(fontSize: 17)),
        const SizedBox(height: 6),
        Text(
          'شمارهٔ موبایل خود را وارد کنید تا کد تأیید برایتان پیامک شود.',
          style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 12, height: 1.7),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _phoneController,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.done,
          autofocus: true,
          inputFormatters: [LengthLimitingTextInputFormatter(13)],
          onSubmitted: (_) => _sendCode(),
          decoration: const InputDecoration(
            hintText: '۰۹۱۲۳۴۵۶۷۸۹',
            labelText: 'شمارهٔ موبایل',
            prefixIcon: Icon(Icons.phone_android_rounded),
            counterText: '',
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: context.texts.bodySmall?.copyWith(color: AppColors.danger, fontSize: 12, height: 1.6)),
        ],
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _busy ? null : () => _sendCode(),
          icon: _busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2))
              : const Icon(Icons.sms_outlined),
          label: const Text('دریافت کد تأیید'),
        ),
      ],
    );
  }

  Widget _buildCodeStep(BuildContext context, OtpRequestResult? otp) {
    final waiting = _countdown > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('کد تأیید را وارد کنید', style: context.texts.titleMedium?.copyWith(fontSize: 16.5)),
                  const SizedBox(height: 4),
                  Text(
                    'کد پیامک‌شده به ${Fa.digits(_phone ?? '')}',
                    style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 12),
                  ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: _busy ? null : () {
                _timer?.cancel();
                setState(() {
                  _step = 0;
                  _codeController.clear();
                  _error = null;
                });
              },
              icon: const Icon(Icons.edit_outlined, size: 17),
              label: const Text('تغییر شماره'),
            ),
          ],
        ),
        if (otp != null && otp.testMode && otp.devCode != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              'حالت تست فعال است (تا زمانی که پنل پیامکی تنظیم شود). کد تأیید: ${Fa.digits(otp.devCode!)}',
              style: context.texts.bodySmall?.copyWith(fontSize: 12, height: 1.7),
            ),
          ),
        ],
        const SizedBox(height: 14),
        TextField(
          controller: _codeController,
          focusNode: _codeFocus,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          inputFormatters: [LengthLimitingTextInputFormatter(8)],
          onSubmitted: (_) => _verify(),
          textAlign: TextAlign.center,
          style: context.texts.titleLarge?.copyWith(fontSize: 24, letterSpacing: 8),
          decoration: const InputDecoration(
            hintText: '------',
            counterText: '',
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: context.texts.bodySmall?.copyWith(color: AppColors.danger, fontSize: 12, height: 1.6)),
        ],
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _busy ? null : _verify,
          icon: _busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2))
              : const Icon(Icons.login_rounded),
          label: const Text('ورود به خرج‌بان'),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _busy || waiting ? null : () => _sendCode(resend: true),
          child: Text(
            waiting ? 'ارسال دوبارهٔ کد تا ${Fa.digits(_countdown)} ثانیه دیگر' : 'ارسال دوبارهٔ کد',
          ),
        ),
      ],
    );
  }

  Widget _buildNameStep(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('اسم شما چیست؟', style: context.texts.titleMedium?.copyWith(fontSize: 17)),
        const SizedBox(height: 6),
        Text(
          'این نام فقط برای نمایش در برنامه است و اختیاری است. اگر وارد نکنید یا رد کنید، «کاربر» در نظر گرفته می‌شود.',
          style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 12, height: 1.7),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _nameController,
          textInputAction: TextInputAction.done,
          autofocus: true,
          maxLength: 40,
          onSubmitted: (_) => _submitName(),
          decoration: const InputDecoration(
            hintText: 'مثلاً مریم',
            labelText: 'نام نمایشی (اختیاری)',
            prefixIcon: Icon(Icons.badge_outlined),
            counterText: '',
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: context.texts.bodySmall?.copyWith(color: AppColors.danger, fontSize: 12, height: 1.6)),
        ],
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _busy ? null : () => _submitName(),
          icon: _busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2))
              : const Icon(Icons.login_rounded),
          label: const Text('ورود به خرج‌بان'),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _busy ? null : () => _submitName(skip: true),
          child: const Text('رد کردن و ورود با نام «کاربر»'),
        ),
      ],
    );
  }
}
