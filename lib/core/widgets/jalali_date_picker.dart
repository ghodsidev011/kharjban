import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../utils/jalali.dart';
import '../utils/persian.dart';

/// انتخابگر تاریخ شمسی با نمای ماهانه، انتخاب ماه/سال و پشتیبانی امروز.
Future<DateTime?> showJalaliDatePicker(
  BuildContext context, {
  DateTime? initial,
  DateTime? firstDate,
  DateTime? lastDate,
  String title = 'انتخاب تاریخ',
}) {
  return showDialog<DateTime>(
    context: context,
    builder: (_) => _JalaliDatePickerDialog(
      initial: initial ?? DateTime.now(),
      firstDate: firstDate == null ? null : dateOnly(firstDate),
      lastDate: lastDate == null ? null : dateOnly(lastDate),
      title: title,
    ),
  );
}

class _JalaliDatePickerDialog extends StatefulWidget {
  const _JalaliDatePickerDialog({
    required this.initial,
    required this.firstDate,
    required this.lastDate,
    required this.title,
  });

  final DateTime initial;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final String title;

  @override
  State<_JalaliDatePickerDialog> createState() => _JalaliDatePickerDialogState();
}

class _JalaliDatePickerDialogState extends State<_JalaliDatePickerDialog> {
  late int _year;
  late int _month;
  late DateTime _selected;
  bool _monthMode = false;

  @override
  void initState() {
    super.initState();
    _syncTo(widget.initial);
  }

  void _syncTo(DateTime date) {
    final j = JalaliDate.fromDateTime(date);
    _year = j.year;
    _month = j.month;
    _selected = dateOnly(date);
  }

  bool _enabled(DateTime d) {
    final day = dateOnly(d);
    if (widget.firstDate != null && day.isBefore(widget.firstDate!)) return false;
    if (widget.lastDate != null && day.isAfter(widget.lastDate!)) return false;
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final today = dateOnly(DateTime.now());
    final scheme = context.colors;
    final first = JalaliDate(_year, _month, 1);
    final daysInMonth = first.daysInMonth;
    final startOffset = (first.toDateTime().weekday - DateTime.saturday + 7) % 7;
    final todayJ = JalaliDate.fromDateTime(today);

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 370),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.calendar_month_rounded, color: scheme.primary, size: 21),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(widget.title, style: context.texts.titleMedium)),
                  IconButton(
                    tooltip: 'بستن',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (_monthMode) _buildMonthPicker(context) else _buildDayPicker(context, startOffset, daysInMonth, today, todayJ),
              const Divider(height: 20),
              Row(
                children: [
                  Text(
                    'امروز: ${faDate(today)}',
                    style: context.texts.bodySmall?.copyWith(color: context.secondaryText, fontSize: 11.5),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: _enabled(today) ? () => Navigator.pop(context, today) : null,
                    child: const Text('انتخاب امروز'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDayPicker(BuildContext context, int startOffset, int daysInMonth, DateTime today, JalaliDate todayJ) {
    final scheme = context.colors;
    final cells = <Widget>[];
    for (var i = 0; i < startOffset; i++) {
      cells.add(const SizedBox.shrink());
    }
    for (var day = 1; day <= daysInMonth; day++) {
      final date = JalaliDate(_year, _month, day).toDateTime();
      final enabled = _enabled(date);
      final isSelected = date == _selected;
      final isToday = _year == todayJ.year && _month == todayJ.month && day == todayJ.day;
      cells.add(
        _DayCell(
          day: day,
          enabled: enabled,
          selected: isSelected,
          today: isToday,
          onTap: enabled ? () => Navigator.pop(context, date) : null,
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            // در RTL آیکون‌های جهت‌دار آینه می‌شوند: chevron_left یعنی فلش رو به راست (قبلی).
            _RoundIconButton(
              icon: Icons.chevron_left_rounded,
              tooltip: 'ماه قبل',
              onTap: () {
                setState(() {
                  final prev = JalaliDate(_year, _month, 1).addMonths(-1);
                  _year = prev.year;
                  _month = prev.month;
                });
              },
            ),
            Expanded(
              child: Center(
                child: TextButton.icon(
                  onPressed: () => setState(() => _monthMode = true),
                  icon: const Icon(Icons.expand_more_rounded, size: 20),
                  label: Text(
                    faMonthYear(_year, _month),
                    style: context.texts.titleMedium?.copyWith(fontSize: 16),
                  ),
                ),
              ),
            ),
            _RoundIconButton(
              icon: Icons.chevron_right_rounded,
              tooltip: 'ماه بعد',
              onTap: () {
                setState(() {
                  final next = JalaliDate(_year, _month, 1).addMonths(1);
                  _year = next.year;
                  _month = next.month;
                });
              },
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final w in const ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'])
              Expanded(
                child: Center(
                  child: Text(
                    w,
                    style: context.texts.labelSmall?.copyWith(
                      color: w == 'ج' ? scheme.error.withValues(alpha: 0.8) : context.secondaryText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 2,
          childAspectRatio: 1.02,
          children: cells,
        ),
      ],
    );
  }

  Widget _buildMonthPicker(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            _RoundIconButton(
              icon: Icons.chevron_left_rounded,
              tooltip: 'سال قبل',
              onTap: () => setState(() => _year--),
            ),
            Expanded(
              child: Center(
                child: Text(
                  'سال ${Fa.digits(_year)}',
                  style: context.texts.titleMedium?.copyWith(fontSize: 16),
                ),
              ),
            ),
            _RoundIconButton(
              icon: Icons.chevron_right_rounded,
              tooltip: 'سال بعد',
              onTap: () => setState(() => _year++),
            ),
          ],
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 2.1,
          children: [
            for (var m = 1; m <= 12; m++)
              Material(
                color: m == _month ? context.colors.primary : context.chipColor,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    setState(() {
                      _month = m;
                      _monthMode = false;
                    });
                  },
                  child: Center(
                    child: Text(
                      JalaliDate.monthNames[m - 1],
                      style: context.texts.labelLarge?.copyWith(
                        fontSize: 13,
                        color: m == _month ? context.colors.onPrimary : context.colors.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({required this.day, required this.enabled, required this.selected, required this.today, this.onTap});

  final int day;
  final bool enabled;
  final bool selected;
  final bool today;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    Color? bg;
    Color fg = scheme.onSurface;
    if (selected) {
      bg = scheme.primary;
      fg = scheme.onPrimary;
    } else if (today) {
      bg = scheme.primary.withValues(alpha: 0.11);
      fg = scheme.primary;
    }
    if (!enabled) fg = context.secondaryText.withValues(alpha: 0.4);
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        color: bg ?? Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Center(
            child: Text(
              Fa.digits(day),
              style: context.texts.bodyMedium?.copyWith(
                color: fg,
                fontWeight: selected || today ? FontWeight.w700 : FontWeight.w500,
                fontSize: 13.5,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({required this.icon, required this.tooltip, required this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: context.chipColor,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(width: 36, height: 36, child: Icon(icon, size: 22)),
        ),
      ),
    );
  }
}
