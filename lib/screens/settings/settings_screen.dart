import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/jalali.dart';
import '../../core/utils/persian.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_widgets.dart';
import '../../services/api_client.dart';
import '../../services/backup_service.dart';
import '../../services/lock_service.dart';
import '../../state/app_state.dart';
import '../lock/pin_setup_screen.dart';

/// تنظیمات: نام نمایشی، ظاهر، قفل ورود، پشتیبان‌گیری/بازیابی و درباره.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String? _busy;

  Future<void> _editName(AppState state) async {
    final controller = TextEditingController(
      text: state.userName == 'کاربر' ? '' : state.userName,
    );
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.person_outline_rounded, color: ctx.colors.primary, size: 30),
        title: const Text('نام نمایشی'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 30,
          textInputAction: TextInputAction.done,
          onSubmitted: (v) => Navigator.pop(ctx, v),
          decoration: const InputDecoration(
            hintText: 'مثلاً مریم',
            prefixIcon: Icon(Icons.badge_outlined),
            counterText: '',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text), child: const Text('ذخیره')),
        ],
      ),
    );
    if (result == null || !mounted) return;
    try {
      await state.setUserName(result);
      if (mounted) showAppSnack(context, 'نام نمایشی ذخیره شد.');
    } catch (e) {
      if (mounted) {
        showAppSnack(context, 'ذخیره نشد: ${e is AppException ? e.message : 'دوباره تلاش کنید.'}', error: true);
      }
    }
  }

  Future<bool> _askCurrentPin(AppState state) async {
    final controller = TextEditingController();
    String? error;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          icon: Icon(Icons.lock_outline_rounded, color: ctx.colors.primary, size: 30),
          title: const Text('تأیید رمز فعلی'),
          content: TextField(
            controller: controller,
            autofocus: true,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onSubmitted: (_) {
              if (state.verifyPin(Fa.toLatinDigits(controller.text))) {
                Navigator.pop(ctx, true);
              } else {
                setDialogState(() => error = 'رمز اشتباه است.');
              }
            },
            decoration: InputDecoration(
              hintText: 'رمز ۴ تا ۶ رقمی',
              prefixIcon: const Icon(Icons.password_rounded),
              counterText: '',
              errorText: error,
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
            FilledButton(
              onPressed: () {
                if (state.verifyPin(Fa.toLatinDigits(controller.text))) {
                  Navigator.pop(ctx, true);
                } else {
                  setDialogState(() => error = 'رمز اشتباه است.');
                }
              },
              child: const Text('تأیید'),
            ),
          ],
        ),
      ),
    );
    return ok ?? false;
  }

  Future<void> _toggleLock(AppState state, bool value) async {
    if (value) {
      final result = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => const PinSetupScreen(requireCurrent: false)),
      );
      if (result == true && mounted) {
        showAppSnack(context, 'قفل ورود فعال شد. دفعهٔ بعد که برنامه را باز کنید رمز پرسیده می‌شود.');
      }
      return;
    }
    final verified = await _askCurrentPin(state);
    if (!verified || !mounted) return;
    try {
      await state.disableLock();
      if (mounted) showAppSnack(context, 'قفل ورود غیرفعال شد.');
    } catch (e) {
      if (mounted) {
        showAppSnack(context, 'ذخیره نشد: ${e is AppException ? e.message : 'دوباره تلاش کنید.'}', error: true);
      }
    }
  }

  Future<void> _setTheme(AppState state, String mode) async {
    try {
      await state.setThemeMode(mode);
    } catch (e) {
      if (mounted) {
        showAppSnack(context, 'ذخیره نشد: ${e is AppException ? e.message : 'دوباره تلاش کنید.'}', error: true);
      }
    }
  }

  Future<void> _toggleBiometric(AppState state, bool value) async {
    if (!value) {
      try {
        await state.setBiometric(false);
      } catch (e) {
        if (mounted) {
          showAppSnack(context, 'ذخیره نشد: ${e is AppException ? e.message : 'دوباره تلاش کنید.'}', error: true);
        }
        return;
      }
      if (mounted) showAppSnack(context, 'ورود با اثر انگشت غیرفعال شد.');
      return;
    }
    final available = await BiometricService.isAvailable();
    if (!mounted) return;
    if (!available) {
      showAppSnack(context, 'این گوشی از اثر انگشت یا چهرهٔ ثبت‌شده پشتیبانی نمی‌کند.', error: true);
      return;
    }
    final ok = await BiometricService.authenticate('برای فعال‌کردن ورود با اثر انگشت هویت خود را تأیید کنید');
    if (!mounted) return;
    if (!ok) {
      showAppSnack(context, 'تأیید هویت انجام نشد؛ تنظیمات تغییری نکرد.', error: true);
      return;
    }
    try {
      await state.setBiometric(true);
      if (mounted) showAppSnack(context, 'ورود با اثر انگشت فعال شد.');
    } catch (e) {
      if (mounted) {
        showAppSnack(context, 'ذخیره نشد: ${e is AppException ? e.message : 'دوباره تلاش کنید.'}', error: true);
      }
    }
  }

  Future<void> _exportJson(AppState state) async {
    if (_busy != null) return;
    setState(() => _busy = 'json');
    try {
      final service = BackupService(state.repository);
      final file = await service.createJsonBackup();
      await service.shareFile(file, text: 'پشتیبان کامل خرج‌بان');
      if (mounted) showAppSnack(context, 'فایل پشتیبان کامل ساخته شد.');
    } catch (e) {
      if (mounted) {
        showAppSnack(context, 'ساخت فایل پشتیبان ممکن نشد: ${e is AppException ? e.message : 'دوباره تلاش کنید.'}', error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _syncNow(AppState state) async {
    if (_busy != null) return;
    setState(() => _busy = 'sync');
    try {
      await state.refreshFromServer();
      if (mounted) showAppSnack(context, 'همگام‌سازی با سرور انجام شد.');
    } catch (e) {
      if (mounted) showAppSnack(context, e is AppException ? e.message : 'همگام‌سازی ممکن نشد.', error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _createOnlineBackup(AppState state) async {
    if (_busy != null) return;
    setState(() => _busy = 'obackup');
    try {
      final info = await state.createOnlineBackup();
      if (mounted) {
        showAppSnack(context, 'پشتیبان آنلاین ساخته شد؛ ${Fa.digits(info.transactions)} تراکنش.');
      }
    } catch (e) {
      if (mounted) {
        showAppSnack(context, e is AppException ? e.message : 'ساخت پشتیبان آنلاین ممکن نشد.', error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _restoreOnline(AppState state) async {
    if (_busy != null) return;
    setState(() => _busy = 'olist');
    late final List<BackupInfo> backups;
    try {
      backups = await state.listOnlineBackups();
    } catch (e) {
      if (mounted) {
        showAppSnack(context, e is AppException ? e.message : 'دریافت فهرست پشتیبان‌ها ممکن نشد.', error: true);
        setState(() => _busy = null);
      }
      return;
    }
    if (!mounted) return;
    setState(() => _busy = null);
    if (backups.isEmpty) {
      showAppSnack(context, 'هنوز پشتیبان آنلاینی ساخته نشده است.', error: true);
      return;
    }
    final selected = await showDialog<BackupInfo>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.cloud_download_outlined, color: ctx.colors.primary, size: 30),
        title: const Text('بازیابی از پشتیبان آنلاین'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: backups.length,
            separatorBuilder: (_, _) => Divider(height: 1, color: context.softBorder.withValues(alpha: 0.5)),
            itemBuilder: (ctx, i) {
              final b = backups[i];
              final date = DateTime.tryParse(b.createdAt)?.toLocal();
              final label = date == null
                  ? b.createdAt
                  : '${Fa.digits(faDateNumeric(dateOnly(date)))} — ${Fa.digits('${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}')}';
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.history_rounded),
                title: Text(label, style: ctx.texts.titleSmall?.copyWith(fontSize: 13.5)),
                subtitle: Text('${Fa.digits(b.transactions)} تراکنش', style: ctx.texts.bodySmall?.copyWith(fontSize: 11.5, color: ctx.secondaryText)),
                onTap: () => Navigator.pop(ctx, b),
              );
            },
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
        ],
      ),
    );
    if (selected == null || !mounted) return;
    final ok = await showConfirmDialog(
      context,
      title: 'بازیابی از این پشتیبان؟',
      message: 'همهٔ داده‌های فعلی با محتوای این پشتیبان جایگزین می‌شوند. این کار قابل بازگشت نیست.',
      confirmLabel: 'بازیابی',
      destructive: true,
      icon: Icons.restore_rounded,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = 'orestore');
    try {
      final count = await state.restoreOnlineBackup(selected.id);
      if (mounted) showAppSnack(context, 'بازیابی انجام شد؛ ${Fa.digits(count)} تراکنش بازگردانی شد.');
    } catch (e) {
      if (mounted) {
        showAppSnack(context, e is AppException ? e.message : 'بازیابی پشتیبان آنلاین ممکن نشد.', error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _logout(AppState state) async {
    final ok = await showConfirmDialog(
      context,
      title: 'خروج از حساب؟',
      message: 'برای استفادهٔ دوباره باید با شمارهٔ موبایل و کد پیامکی وارد شوید. داده‌های شما روی سرور محفوظ می‌ماند.',
      confirmLabel: 'خروج',
      destructive: true,
      icon: Icons.logout_rounded,
    );
    if (!ok || !mounted) return;
    await state.logout();
  }

  Future<void> _exportCsv(AppState state) async {
    if (_busy != null) return;
    setState(() => _busy = 'csv');
    try {
      final service = BackupService(state.repository);
      final file = await service.createCsvExport();
      await service.shareFile(file, text: 'خروجی تراکنش‌های خرج‌بان (CSV)');
      if (mounted) showAppSnack(context, 'فایل CSV تراکنش‌ها ساخته شد.');
    } catch (e) {
      if (mounted) {
        showAppSnack(context, 'ساخت خروجی CSV ممکن نشد: ${e is AppException ? e.message : 'دوباره تلاش کنید.'}', error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _restore(AppState state) async {
    if (_busy != null) return;
    final ok = await showConfirmDialog(
      context,
      title: 'بازیابی از پشتیبان؟',
      message: 'همهٔ حساب‌ها، تراکنش‌ها، دسته‌ها، بودجه‌ها، بدهی‌ها، اهداف و موارد تکرارشوندهٔ فعلی با محتوای فایل پشتیبان جایگزین می‌شوند. این کار قابل بازگشت نیست.',
      confirmLabel: 'انتخاب فایل و بازیابی',
      destructive: true,
      icon: Icons.restore_rounded,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = 'restore');
    try {
      final count = await BackupService(state.repository).pickAndRestore();
      if (count == null) {
        if (mounted) setState(() => _busy = null);
        return;
      }
      await state.reloadAll();
      if (mounted) {
        showAppSnack(context, 'بازیابی انجام شد؛ ${Fa.digits(count)} تراکنش بازگردانی شد.');
      }
    } catch (e) {
      if (mounted) {
        final message = e is AppException ? e.message : 'بازیابی پشتیبان ممکن نشد.';
        showAppSnack(context, message, error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final initial = state.userName.trim().isEmpty ? 'ح' : state.userName.trim().characters.first;

    return Scaffold(
      appBar: AppBar(title: const Text('تنظیمات'), centerTitle: true),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          children: [
            // پروفایل
            Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: () => _editName(state),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        width: 50,
                        height: 50,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0xFF0A5B54), Color(0xFF17A092)]),
                          borderRadius: BorderRadius.circular(17),
                        ),
                        child: Text(
                          initial,
                          style: context.texts.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(state.userName, style: context.texts.titleMedium?.copyWith(fontSize: 15.5)),
                            const SizedBox(height: 2),
                            Text(
                              'نام نمایشی • برای تغییر لمس کنید',
                              style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                            ),
                            if (state.phone.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                '${Fa.digits(state.phone)} • ذخیرهٔ آنلاین',
                                style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Icon(Icons.edit_outlined, size: 19, color: context.secondaryText),
                    ],
                  ),
                ),
              ),
            ),
            const SectionHeader(title: 'ظاهر برنامه', icon: Icons.palette_outlined),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'system', label: Text('هماهنگ با گوشی'), icon: Icon(Icons.brightness_auto_rounded, size: 17)),
                        ButtonSegment(value: 'light', label: Text('روشن'), icon: Icon(Icons.light_mode_outlined, size: 17)),
                        ButtonSegment(value: 'dark', label: Text('تاریک'), icon: Icon(Icons.dark_mode_outlined, size: 17)),
                      ],
                      selected: {state.themeModeValue},
                      onSelectionChanged: (v) => _setTheme(state, v.first),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'تم روشن و تاریک با رنگ‌های آرام و کارت‌های نرم طراحی شده‌اند.',
                      style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ),

            // امنیت
            const SectionHeader(title: 'امنیت و قفل ورود', icon: Icons.shield_outlined),
            Card(
              child: Column(
                children: [
                  SwitchListTile(
                    secondary: _tileIcon(context, Icons.lock_outline_rounded, AppColors.brand),
                    title: Text('قفل ورود با رمز', style: context.texts.titleSmall?.copyWith(fontSize: 14)),
                    subtitle: Text(
                      state.lockEnabled
                          ? 'فعال است؛ رمز ${Fa.digits(state.pinLength)} رقمی'
                          : 'با فعال‌کردن، هر بار باز کردن برنامه رمز می‌پرسد.',
                      style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5, height: 1.5),
                    ),
                    value: state.lockEnabled,
                    onChanged: (v) => _toggleLock(state, v),
                  ),
                  if (state.lockEnabled) ...[
                    Divider(height: 1, indent: 64, color: context.softBorder.withValues(alpha: 0.55)),
                    ListTile(
                      leading: _tileIcon(context, Icons.password_rounded, const Color(0xFF6C5CE7)),
                      title: Text('تغییر رمز ورود', style: context.texts.titleSmall?.copyWith(fontSize: 14)),
                      subtitle: Text(
                        'برای تغییر رمز، ابتدا رمز فعلی پرسیده می‌شود.',
                        style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                      ),
                      trailing: Icon(Icons.chevron_right_rounded, color: context.secondaryText),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const PinSetupScreen(requireCurrent: true)),
                      ),
                    ),
                    Divider(height: 1, indent: 64, color: context.softBorder.withValues(alpha: 0.55)),
                    SwitchListTile(
                      secondary: _tileIcon(context, Icons.fingerprint_rounded, const Color(0xFF1E9AA8)),
                      title: Text('ورود با اثر انگشت یا چهره', style: context.texts.titleSmall?.copyWith(fontSize: 14)),
                      subtitle: Text(
                        'در صفحهٔ قفل می‌توانید به‌جای رمز از اثر انگشت استفاده کنید.',
                        style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5, height: 1.5),
                      ),
                      value: state.biometricEnabled,
                      onChanged: (v) => _toggleBiometric(state, v),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded, size: 15, color: context.secondaryText),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'رمز ورود فقط به‌صورت هش‌شده نگهداری می‌شود. اگر رمز را فراموش کنید، راهی برای بازیابی نیست.',
                      style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11, height: 1.6),
                    ),
                  ),
                ],
              ),
            ),

            // حساب کاربری و همگام‌سازی
            const SectionHeader(title: 'حساب کاربری و همگام‌سازی', icon: Icons.cloud_outlined),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: _tileIcon(context, Icons.phone_android_rounded, AppColors.brand),
                    title: Text(Fa.digits(state.phone), style: context.texts.titleSmall?.copyWith(fontSize: 14), textDirection: TextDirection.ltr),
                    subtitle: Text(
                      'ورود با این شماره و کد پیامکی • داده‌ها روی سرور همگام‌اند',
                      style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                    ),
                  ),
                  Divider(height: 1, indent: 64, color: context.softBorder.withValues(alpha: 0.55)),
                  ListTile(
                    leading: _tileIcon(context, Icons.sync_rounded, const Color(0xFF2F6FED)),
                    title: Text('همگام‌سازی با سرور', style: context.texts.titleSmall?.copyWith(fontSize: 14)),
                    subtitle: Text(
                      'دریافت تازه‌ترین داده‌ها از سرور (مثلاً تغییرات گوشی دیگر)',
                      style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                    ),
                    trailing: _busy == 'sync'
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))
                        : Icon(Icons.sync_rounded, size: 20, color: context.secondaryText),
                    onTap: _busy == null ? () => _syncNow(state) : null,
                  ),
                  Divider(height: 1, indent: 64, color: context.softBorder.withValues(alpha: 0.55)),
                  ListTile(
                    leading: _tileIcon(context, Icons.logout_rounded, AppColors.danger),
                    title: Text('خروج از حساب', style: context.texts.titleSmall?.copyWith(fontSize: 14, color: AppColors.danger)),
                    subtitle: Text(
                      'داده‌ها روی سرور محفوظ می‌ماند و بعداً دوباره وارد می‌شوید.',
                      style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                    ),
                    onTap: _busy == null ? () => _logout(state) : null,
                  ),
                ],
              ),
            ),

            // پشتیبان‌گیری
            const SectionHeader(title: 'پشتیبان‌گیری و خروجی', icon: Icons.backup_outlined),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: _tileIcon(context, Icons.cloud_upload_outlined, const Color(0xFF2F6FED)),
                    title: Text('پشتیبان آنلاین (ذخیره روی سرور)', style: context.texts.titleSmall?.copyWith(fontSize: 14)),
                    subtitle: Text(
                      'یک نسخهٔ کامل از داده‌های فعلی در سرور نگه می‌دارد',
                      style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                    ),
                    trailing: _busy == 'obackup'
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))
                        : Icon(Icons.cloud_done_outlined, size: 20, color: context.secondaryText),
                    onTap: _busy == null ? () => _createOnlineBackup(state) : null,
                  ),
                  Divider(height: 1, indent: 64, color: context.softBorder.withValues(alpha: 0.55)),
                  ListTile(
                    leading: _tileIcon(context, Icons.cloud_download_outlined, AppColors.warning),
                    title: Text('بازیابی از پشتیبان آنلاین', style: context.texts.titleSmall?.copyWith(fontSize: 14)),
                    subtitle: Text(
                      'داده‌ها را به یکی از پشتیبان‌های ذخیره‌شده روی سرور برمی‌گرداند',
                      style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                    ),
                    trailing: _busy == 'olist' || _busy == 'orestore'
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))
                        : Icon(Icons.history_rounded, size: 20, color: context.secondaryText),
                    onTap: _busy == null ? () => _restoreOnline(state) : null,
                  ),
                  Divider(height: 1, indent: 64, color: context.softBorder.withValues(alpha: 0.55)),
                  ListTile(
                    leading: _tileIcon(context, Icons.backup_outlined, AppColors.income),
                    title: Text('پشتیبان کامل (JSON)', style: context.texts.titleSmall?.copyWith(fontSize: 14)),
                    subtitle: Text(
                      'همهٔ داده‌ها همراه عکس رسیدها در یک فایل',
                      style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                    ),
                    trailing: _busy == 'json'
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))
                        : Icon(Icons.ios_share_rounded, size: 20, color: context.secondaryText),
                    onTap: _busy == null ? () => _exportJson(state) : null,
                  ),
                  Divider(height: 1, indent: 64, color: context.softBorder.withValues(alpha: 0.55)),
                  ListTile(
                    leading: _tileIcon(context, Icons.table_view_outlined, const Color(0xFF2F6FED)),
                    title: Text('خروجی اکسل تراکنش‌ها (CSV)', style: context.texts.titleSmall?.copyWith(fontSize: 14)),
                    subtitle: Text(
                      'مناسب باز کردن در اکسل یا گوگل شیت',
                      style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                    ),
                    trailing: _busy == 'csv'
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))
                        : Icon(Icons.ios_share_rounded, size: 20, color: context.secondaryText),
                    onTap: _busy == null ? () => _exportCsv(state) : null,
                  ),
                  Divider(height: 1, indent: 64, color: context.softBorder.withValues(alpha: 0.55)),
                  ListTile(
                    leading: _tileIcon(context, Icons.restore_rounded, AppColors.warning),
                    title: Text('بازیابی از فایل پشتیبان', style: context.texts.titleSmall?.copyWith(fontSize: 14)),
                    subtitle: Text(
                      'داده‌های فعلی با فایل JSON انتخاب‌شده جایگزین می‌شوند.',
                      style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                    ),
                    trailing: _busy == 'restore'
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))
                        : Icon(Icons.folder_open_rounded, size: 20, color: context.secondaryText),
                    onTap: _busy == null ? () => _restore(state) : null,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lock_outline_rounded, size: 15, color: context.secondaryText),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'فایل پشتیبان شامل حساب‌ها، تراکنش‌ها، دسته‌ها، بودجه‌ها، بدهی‌ها، اهداف، موارد تکرارشونده و عکس رسیدها است. رمز ورود در پشتیبان قرار نمی‌گیرد و پس از بازیابی، تنظیم قفل فعلی حفظ می‌شود. بازیابی، داده‌های روی سرور را جایگزین می‌کند.',
                      style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11, height: 1.7),
                    ),
                  ),
                ],
              ),
            ),

            // درباره
            const SectionHeader(title: 'درباره', icon: Icons.info_outline_rounded),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: _tileIcon(context, Icons.account_balance_wallet_rounded, AppColors.brand),
                    title: Text('خرج‌بان', style: context.texts.titleSmall?.copyWith(fontSize: 14)),
                    subtitle: Text(
                      'نسخهٔ ۲٫۱٫۵ • مدیریت مالی شخصی آنلاین',
                      style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                    ),
                  ),
                  Divider(height: 1, indent: 64, color: context.softBorder.withValues(alpha: 0.55)),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.verified_user_outlined, size: 17, color: context.colors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'داده‌های شما روی سرور امن خرج‌بان و در دیتابیس آن نگهداری می‌شود و بین گوشی‌ها همگام است. ورود فقط با شمارهٔ موبایل و کد پیامکی انجام می‌شود.',
                            style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5, height: 1.7),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tileIcon(BuildContext context, IconData icon, Color color) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(13)),
      child: Icon(icon, color: color, size: 21),
    );
  }
}
