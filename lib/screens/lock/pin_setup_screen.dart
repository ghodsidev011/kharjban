import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/persian.dart';
import '../../state/app_state.dart';
import 'lock_screen.dart';

enum _PinStep { current, enter, confirm }

/// تعیین یا تغییر رمز ورود. در پایان خودش رمز را در AppState ذخیره می‌کند.
class PinSetupScreen extends StatefulWidget {
  const PinSetupScreen({super.key, required this.requireCurrent});

  /// اگر true باشد، ابتدا رمز فعلی پرسیده می‌شود (برای تغییر رمز).
  final bool requireCurrent;

  @override
  State<PinSetupScreen> createState() => _PinSetupScreenState();
}

class _PinSetupScreenState extends State<PinSetupScreen> {
  late _PinStep _step;
  String _entered = '';
  String _firstPin = '';
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _step = widget.requireCurrent ? _PinStep.current : _PinStep.enter;
  }

  void _onDigit(String d) {
    if (_saving) return;
    if (_entered.length >= 6) return;
    setState(() {
      _entered += d;
      _error = null;
    });
  }

  void _backspace() {
    if (_entered.isEmpty) return;
    setState(() {
      _entered = _entered.substring(0, _entered.length - 1);
      _error = null;
    });
  }

  Future<void> _continue() async {
    final state = context.read<AppState>();
    switch (_step) {
      case _PinStep.current:
        if (!state.verifyPin(_entered)) {
          setState(() {
            _entered = '';
            _error = 'رمز فعلی اشتباه است.';
          });
          return;
        }
        setState(() {
          _step = _PinStep.enter;
          _entered = '';
          _error = null;
        });
      case _PinStep.enter:
        if (_entered.length < 4) {
          setState(() => _error = 'رمز باید حداقل ۴ رقم باشد.');
          return;
        }
        setState(() {
          _firstPin = _entered;
          _entered = '';
          _error = null;
          _step = _PinStep.confirm;
        });
      case _PinStep.confirm:
        if (_entered != _firstPin) {
          setState(() {
            _entered = '';
            _error = 'تکرار رمز یکسان نیست. دوباره وارد کنید.';
          });
          return;
        }
        setState(() => _saving = true);
        try {
          if (widget.requireCurrent) {
            await state.changePin(_firstPin);
          } else {
            await state.enableLock(_firstPin);
          }
          if (!mounted) return;
          Navigator.pop(context, true);
        } catch (e) {
          if (!mounted) return;
          setState(() {
            _saving = false;
            _error = 'ذخیرهٔ رمز ممکن نشد. دوباره تلاش کنید.';
          });
        }
    }
  }

  String get _title {
    if (_saving) return 'در حال ذخیره…';
    switch (_step) {
      case _PinStep.current:
        return 'رمز فعلی را وارد کنید';
      case _PinStep.enter:
        return 'رمز جدید را وارد کنید';
      case _PinStep.confirm:
        return 'رمز جدید را دوباره وارد کنید';
    }
  }

  String get _hint {
    switch (_step) {
      case _PinStep.current:
        return 'برای تغییر رمز، ابتدا رمز فعلی را وارد کنید.';
      case _PinStep.enter:
        return 'رمز ۴ تا ۶ رقمی انتخاب کنید. این رمز روی گوشی ذخیره می‌شود و قابل بازیابی نیست.';
      case _PinStep.confirm:
        return 'برای اطمینان، همان رمز را یک بار دیگر وارد کنید.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final int dotCount;
    if (_step == _PinStep.confirm) {
      dotCount = _entered.isEmpty ? _firstPin.length : (_entered.length > _firstPin.length ? _entered.length : _firstPin.length);
    } else {
      dotCount = _entered.isEmpty ? 4 : (_entered.length < 4 ? 4 : _entered.length);
    }
    return Scaffold(
      appBar: AppBar(title: Text(widget.requireCurrent ? 'تغییر رمز ورود' : 'تعیین رمز ورود')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: context.colors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Icon(Icons.password_rounded, color: context.colors.primary, size: 34),
                  ),
                  const SizedBox(height: 18),
                  Text(_title, style: context.texts.titleLarge?.copyWith(fontSize: 20), textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  Text(
                    _hint,
                    textAlign: TextAlign.center,
                    style: context.texts.bodySmall?.copyWith(color: context.secondaryText, height: 1.7),
                  ),
                  const SizedBox(height: 24),
                  PinDots(length: dotCount, filled: _entered.length > dotCount ? dotCount : _entered.length, error: _error != null),
                  SizedBox(
                    height: 34,
                    child: Center(
                      child: Text(
                        _error ?? '',
                        style: context.texts.bodySmall?.copyWith(color: AppColors.danger, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  PinKeypad(
                    enabled: !_saving,
                    onDigit: _onDigit,
                    onBackspace: _backspace,
                    leading: IconButton.filled(
                      tooltip: 'ادامه',
                      onPressed: _entered.isEmpty || _saving ? null : _continue,
                      icon: _saving
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
                          : const Icon(Icons.check_rounded),
                      style: IconButton.styleFrom(minimumSize: const Size(60, 60)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'اگر رمز را فراموش کنید، راهی برای بازیابی آن نیست و باید داده‌های برنامه پاک شود.',
                    textAlign: TextAlign.center,
                    style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5, height: 1.6),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'طول رمز فعلی: ${Fa.digits(_entered.length)} رقم',
                    style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
