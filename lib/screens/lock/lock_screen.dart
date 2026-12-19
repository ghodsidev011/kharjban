import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/persian.dart';
import '../../services/lock_service.dart';
import '../../state/app_state.dart';

/// صفحهٔ قفل ورود با صفحه‌کلید عددی و اثر انگشت.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.onUnlocked});

  final VoidCallback onUnlocked;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String _entered = '';
  String? _error;
  int _attempts = 0;
  int _cooldown = 0;
  Timer? _timer;
  bool _checkingBiometric = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startCooldown() {
    setState(() => _cooldown = 30);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _cooldown--);
      if (_cooldown <= 0) {
        t.cancel();
        _attempts = 0;
      }
    });
  }

  void _onDigit(String digit) {
    if (_cooldown > 0) return;
    final state = context.read<AppState>();
    final length = state.pinLength;
    if (_entered.length >= length) return;
    setState(() {
      _entered += digit;
      _error = null;
    });
    if (_entered.length == length) {
      _verify();
    }
  }

  void _verify() {
    final state = context.read<AppState>();
    if (state.verifyPin(_entered)) {
      widget.onUnlocked();
      return;
    }
    _attempts++;
    setState(() {
      _entered = '';
      _error = 'رمز اشتباه است. دوباره تلاش کنید.';
    });
    if (_attempts >= 5) _startCooldown();
  }

  void _backspace() {
    if (_entered.isEmpty) return;
    setState(() {
      _entered = _entered.substring(0, _entered.length - 1);
      _error = null;
    });
  }

  Future<void> _biometric() async {
    if (_checkingBiometric || _cooldown > 0) return;
    setState(() => _checkingBiometric = true);
    final ok = await BiometricService.authenticate('برای ورود به حساب‌دار هویت خود را تأیید کنید');
    if (!mounted) return;
    setState(() => _checkingBiometric = false);
    if (ok) widget.onUnlocked();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final length = state.pinLength;
    final canBio = state.biometricEnabled;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: context.isDark
                ? const [Color(0xFF0B2A27), Color(0xFF0B1211)]
                : const [Color(0xFFDDF2EE), Color(0xFFF4F6F3)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 78,
                      height: 78,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFF0A5B54), Color(0xFF17A092)]),
                        borderRadius: BorderRadius.circular(26),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.brand.withValues(alpha: 0.28),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.lock_rounded, color: Colors.white, size: 36),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'خوش برگشتی، ${state.userName}',
                      style: context.texts.titleLarge?.copyWith(fontSize: 21),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'برای ورود، رمز ${Fa.digits(length)} رقمی را وارد کنید.',
                      style: context.texts.bodySmall?.copyWith(color: context.secondaryText),
                    ),
                    const SizedBox(height: 26),
                    PinDots(length: length, filled: _entered.length, error: _error != null),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 22,
                      child: Text(
                        _cooldown > 0
                            ? 'تلاش‌های زیاد! ${Fa.digits(_cooldown)} ثانیه صبر کنید.'
                            : (_error ?? ''),
                        textAlign: TextAlign.center,
                        style: context.texts.bodySmall?.copyWith(
                          color: _cooldown > 0 ? AppColors.warning : AppColors.danger,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    PinKeypad(
                      enabled: _cooldown == 0,
                      onDigit: _onDigit,
                      onBackspace: _backspace,
                      leading: canBio
                          ? IconButton.filledTonal(
                              tooltip: 'ورود با اثر انگشت',
                              onPressed: _checkingBiometric ? null : _biometric,
                              icon: _checkingBiometric
                                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))
                                  : const Icon(Icons.fingerprint_rounded, size: 28),
                              style: IconButton.styleFrom(minimumSize: const Size(62, 62)),
                            )
                          : null,
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.shield_outlined, size: 15, color: context.secondaryText),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'اطلاعات شما فقط روی همین گوشی ذخیره می‌شود.',
                            style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// نقطه‌های رمز.
class PinDots extends StatelessWidget {
  const PinDots({super.key, required this.length, required this.filled, this.error = false});

  final int length;
  final int filled;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final active = error ? AppColors.danger : context.colors.primary;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < length; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            margin: const EdgeInsets.symmetric(horizontal: 8),
            width: i < filled ? 15 : 13,
            height: i < filled ? 15 : 13,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < filled ? active : Colors.transparent,
              border: Border.all(color: active.withValues(alpha: i < filled ? 1 : 0.45), width: 1.8),
            ),
          ),
      ],
    );
  }
}

/// صفحه‌کلید عددی فارسی با چیدمان استاندارد (۱ در چپ).
class PinKeypad extends StatelessWidget {
  const PinKeypad({
    super.key,
    required this.onDigit,
    required this.onBackspace,
    this.leading,
    this.enabled = true,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final Widget? leading;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    Widget key(String d) => _KeyButton(
          label: Fa.digits(d),
          onTap: enabled ? () => onDigit(d) : null,
        );

    Widget row(List<Widget> children) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: children,
          ),
        );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        row([key('3'), key('2'), key('1')]),
        row([key('6'), key('5'), key('4')]),
        row([key('9'), key('8'), key('7')]),
        row([
          SizedBox(
            width: 62,
            height: 62,
            child: Center(child: leading ?? const SizedBox.shrink()),
          ),
          key('0'),
          SizedBox(
            width: 62,
            height: 62,
            child: IconButton(
              tooltip: 'پاک کردن',
              onPressed: enabled ? onBackspace : null,
              icon: const Icon(Icons.backspace_outlined, size: 24),
            ),
          ),
        ]),
      ],
    );
  }
}

class _KeyButton extends StatelessWidget {
  const _KeyButton({required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.cardColor,
      shape: const CircleBorder(side: BorderSide(color: Color(0x14000000))),
      elevation: 0,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 68,
          height: 68,
          child: Center(
            child: Text(
              label,
              style: context.texts.headlineSmall?.copyWith(fontSize: 25, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ),
    );
  }
}
