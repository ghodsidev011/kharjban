import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../utils/category_icons.dart';
import '../utils/jalali.dart';

/// پیام کوتاه پایین صفحه.
void showAppSnack(BuildContext context, String message, {bool error = false}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      backgroundColor: error ? AppColors.danger : null,
      content: Row(
        children: [
          Icon(
            error ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded,
            color: error ? Colors.white : (context.isDark ? const Color(0xFF132220) : Colors.white),
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: context.texts.bodyMedium?.copyWith(
                color: error ? Colors.white : (context.isDark ? const Color(0xFF132220) : Colors.white),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'تأیید',
  String cancelLabel = 'انصراف',
  bool destructive = false,
  IconData? icon,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: icon == null
          ? null
          : Icon(icon, color: destructive ? AppColors.danger : ctx.colors.primary, size: 32),
      title: Text(title, textAlign: TextAlign.center),
      content: Text(message, textAlign: TextAlign.center),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(cancelLabel)),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(backgroundColor: AppColors.danger, foregroundColor: Colors.white)
              : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// سرتیتر بخش‌ها با دکمهٔ «مشاهده همه».
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.actionLabel, this.onAction, this.icon});

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 19, color: context.colors.primary),
            const SizedBox(width: 7),
          ],
          Expanded(
            child: Text(title, style: context.texts.titleMedium?.copyWith(fontSize: 16.5)),
          ),
          if (actionLabel != null && onAction != null)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: onAction,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      actionLabel!,
                      style: context.texts.labelMedium?.copyWith(color: context.colors.primary),
                    ),
                    const SizedBox(width: 2),
                    // در RTL این آیکون به‌صورت فلش رو به چپ (سمت ادامهٔ مسیر) نمایش داده می‌شود.
                    Icon(Icons.chevron_right_rounded, size: 18, color: context.colors.primary),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class CategoryAvatar extends StatelessWidget {
  const CategoryAvatar({
    super.key,
    required this.icon,
    required this.color,
    this.size = 46,
    this.iconSize,
  });

  final String icon;
  final int color;
  final double size;
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    final c = Color(color);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.withValues(alpha: context.isDark ? 0.22 : 0.13),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      alignment: Alignment.center,
      child: Icon(appIcon(icon), color: c, size: iconSize ?? size * 0.5),
    );
  }
}

class AppPill extends StatelessWidget {
  const AppPill({super.key, required this.label, required this.color, this.icon});

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 4)],
          Text(
            label,
            style: context.texts.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w700, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

/// حالت خالی زیبا با آیکون، توضیح و دکمهٔ اقدام.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.compact = false,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 24, vertical: compact ? 22 : 36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: compact ? 64 : 84,
            height: compact ? 64 : 84,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [
                  context.colors.primary.withValues(alpha: 0.16),
                  context.colors.secondary.withValues(alpha: 0.12),
                ],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
            ),
            child: Icon(icon, size: compact ? 30 : 38, color: context.colors.primary),
          ),
          SizedBox(height: compact ? 14 : 18),
          Text(title, style: context.texts.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(
            message,
            style: context.texts.bodySmall?.copyWith(color: context.secondaryText, height: 1.7),
            textAlign: TextAlign.center,
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.add_rounded, size: 20),
              label: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

/// نوار پیشرفت با انیمیشن نرم.
class AnimatedProgressBar extends StatelessWidget {
  const AnimatedProgressBar({
    super.key,
    required this.value,
    required this.color,
    this.height = 8,
    this.background,
  });

  final double value;
  final Color color;
  final double height;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: v),
        duration: const Duration(milliseconds: 650),
        curve: Curves.easeOutCubic,
        builder: (context, animated, _) => LinearProgressIndicator(
          value: animated,
          minHeight: height,
          color: color,
          backgroundColor: background ?? color.withValues(alpha: 0.13),
        ),
      ),
    );
  }
}

/// ناوبری ماه شمسی با دکمه‌های قبلی/بعدی.
class MonthNavigator extends StatelessWidget {
  const MonthNavigator({
    super.key,
    required this.jy,
    required this.jm,
    required this.onChanged,
    this.compact = false,
    this.light = false,
  });

  final int jy;
  final int jm;
  final void Function(int jy, int jm) onChanged;
  final bool compact;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final fg = light ? Colors.white : context.colors.onSurface;
    final bg = light ? Colors.white.withValues(alpha: 0.14) : context.chipColor;
    void step(int delta) {
      final next = JalaliDate(jy, jm, 1).addMonths(delta);
      onChanged(next.year, next.month);
    }

    final buttonSize = compact ? 34.0 : 40.0;
    return Row(
      mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
      children: [
        // آیکون‌های جهت‌دار در RTL آینه می‌شوند؛ برای همین «ماه قبل» با فلش رو به راست
        // و «ماه بعد» با فلش رو به چپ دیده می‌شود.
        _NavButton(
          icon: Icons.chevron_left_rounded,
          tooltip: 'ماه قبل',
          size: buttonSize,
          background: bg,
          foreground: fg,
          onTap: () => step(-1),
        ),
        Expanded(
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(begin: const Offset(0, 0.15), end: Offset.zero).animate(animation),
                  child: child,
                ),
              ),
              child: Text(
                faMonthYear(jy, jm),
                key: ValueKey('$jy-$jm'),
                style: context.texts.titleMedium?.copyWith(
                  color: fg,
                  fontSize: compact ? 15 : 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
        _NavButton(
          icon: Icons.chevron_right_rounded,
          tooltip: 'ماه بعد',
          size: buttonSize,
          background: bg,
          foreground: fg,
          onTap: () => step(1),
        ),
      ],
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.icon,
    required this.tooltip,
    required this.size,
    required this.background,
    required this.foreground,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final double size;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, color: foreground, size: 24),
          ),
        ),
      ),
    );
  }
}

/// ردیف اطلاعات (برچسب و مقدار) برای صفحه‌های جزئیات.
class InfoRow extends StatelessWidget {
  const InfoRow({super.key, required this.icon, required this.label, required this.value, this.valueColor});

  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: context.secondaryText),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: Text(label, style: context.texts.bodyMedium?.copyWith(color: context.secondaryText)),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.left,
              style: context.texts.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: valueColor),
            ),
          ),
        ],
      ),
    );
  }
}

/// عنوان کوچک بالای فیلدها.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key, this.optional = false});

  final String text;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7, right: 2),
      child: Row(
        children: [
          Text(text, style: context.texts.labelLarge?.copyWith(fontSize: 13.5)),
          if (optional)
            Text(
              ' (اختیاری)',
              style: context.texts.labelSmall?.copyWith(color: context.secondaryText),
            ),
        ],
      ),
    );
  }
}

/// انتخابگر عمومی (Dropdown) با ظاهر هماهنگ با فیلدهای متنی.
class AppSelect<T> extends StatelessWidget {
  const AppSelect({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.label,
    this.hint = 'انتخاب کنید',
    this.helper,
    this.prefixIcon,
  });

  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;
  final String? label;
  final String hint;
  final String? helper;
  final IconData? prefixIcon;

  @override
  Widget build(BuildContext context) {
    final hasValue = items.any((item) => item.value == value);
    final field = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: context.isDark ? const Color(0xFF1A2825) : const Color(0xFFF3F6F4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.softBorder.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          if (prefixIcon != null) ...[
            Icon(prefixIcon, size: 20, color: context.secondaryText),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<T>(
                value: hasValue ? value : null,
                isExpanded: true,
                hint: Text(hint, style: context.texts.bodyMedium?.copyWith(color: context.secondaryText)),
                items: items,
                onChanged: onChanged,
                borderRadius: BorderRadius.circular(16),
                dropdownColor: context.cardColor,
                menuMaxHeight: 380,
                icon: Icon(Icons.expand_more_rounded, color: context.secondaryText),
                style: context.texts.bodyMedium?.copyWith(color: context.colors.onSurface),
              ),
            ),
          ),
        ],
      ),
    );
    if (label == null) return field;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(label!),
        field,
        if (helper != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, right: 4),
            child: Text(helper!, style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5)),
          ),
      ],
    );
  }
}
