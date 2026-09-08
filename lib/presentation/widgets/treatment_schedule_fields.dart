import 'package:flutter/material.dart';

import '../../l10n/app_strings.dart';

typedef TreatmentDateRangeChanged = void Function(
  DateTime startDate,
  DateTime endDate,
);

class TreatmentDateRangeEditor extends StatefulWidget {
  const TreatmentDateRangeEditor({
    required this.initialStartDate,
    required this.initialEndDate,
    required this.onChanged,
    this.enabled = true,
    super.key,
  });

  final DateTime initialStartDate;
  final DateTime initialEndDate;
  final TreatmentDateRangeChanged onChanged;
  final bool enabled;

  @override
  State<TreatmentDateRangeEditor> createState() =>
      _TreatmentDateRangeEditorState();
}

class _TreatmentDateRangeEditorState extends State<TreatmentDateRangeEditor> {
  late DateTime _startDate;
  late DateTime _endDate;

  @override
  void initState() {
    super.initState();
    _startDate = widget.initialStartDate;
    _endDate = widget.initialEndDate;
  }

  Future<void> _pickDate({required bool isStart}) async {
    if (!widget.enabled) {
      return;
    }
    final DateTime? selected = await showDatePicker(
      context: context,
      initialDate: isStart ? _startDate : _endDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: isStart
          ? context.strings.text('pickStartDate')
          : context.strings.text('pickEndDate'),
    );
    if (selected == null || !mounted) {
      return;
    }
    setState(() {
      if (isStart) {
        _startDate = selected;
        if (_endDate.isBefore(_startDate)) {
          _endDate = _startDate;
        }
      } else {
        _endDate = selected;
      }
    });
    widget.onChanged(_startDate, _endDate);
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          strings.text('treatmentDuration'),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 10),
        TreatmentDateField(
          label: strings.text('start'),
          value: _startDate,
          enabled: widget.enabled,
          onTap: () => _pickDate(isStart: true),
        ),
        const SizedBox(height: 12),
        TreatmentDateField(
          label: strings.text('end'),
          value: _endDate,
          enabled: widget.enabled,
          onTap: () => _pickDate(isStart: false),
        ),
      ],
    );
  }
}

class TreatmentDateField extends StatelessWidget {
  const TreatmentDateField({
    required this.label,
    required this.value,
    required this.onTap,
    this.enabled = true,
    super.key,
  });

  final String label;
  final DateTime value;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(
          enabled: enabled,
          labelText: label,
          prefixIcon: const Icon(Icons.calendar_today_outlined),
        ),
        child: Text(_formatDate(value)),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final String month = date.month.toString().padLeft(2, '0');
    final String day = date.day.toString().padLeft(2, '0');
    return '${date.year}/$month/$day';
  }
}

class ReminderTimesEditor extends StatefulWidget {
  const ReminderTimesEditor({
    required this.initialMinutes,
    required this.onChanged,
    this.maximumTimes = 12,
    this.enabled = true,
    super.key,
  });

  final List<int> initialMinutes;
  final ValueChanged<List<int>> onChanged;
  final int maximumTimes;
  final bool enabled;

  @override
  State<ReminderTimesEditor> createState() => _ReminderTimesEditorState();
}

class _ReminderTimesEditorState extends State<ReminderTimesEditor> {
  late final List<int> _minutes;

  @override
  void initState() {
    super.initState();
    _minutes = widget.initialMinutes.toSet().toList()..sort();
  }

  Future<void> _addTime() async {
    if (!widget.enabled || _minutes.length >= widget.maximumTimes) {
      return;
    }
    final TimeOfDay? selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
      helpText: context.strings.text('pickReminderTime'),
    );
    if (selected == null || !mounted) {
      return;
    }
    final int minute = selected.hour * 60 + selected.minute;
    if (_minutes.contains(minute)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.strings.text('duplicateTime'))),
      );
      return;
    }
    setState(() {
      _minutes.add(minute);
      _minutes.sort();
    });
    widget.onChanged(List<int>.unmodifiable(_minutes));
  }

  void _removeTime(int minute) {
    if (!widget.enabled || _minutes.length == 1) {
      return;
    }
    setState(() => _minutes.remove(minute));
    widget.onChanged(List<int>.unmodifiable(_minutes));
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final bool reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          strings.text('reminderTimes'),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: widget.enabled && _minutes.length < widget.maximumTimes
              ? _addTime
              : null,
          icon: const Icon(Icons.add_alarm_outlined),
          label: Text(strings.text('addTime')),
        ),
        const SizedBox(height: 8),
        AnimatedSize(
          duration:
              reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _minutes.map((int minute) {
              return InputChip(
                key: ValueKey<int>(minute),
                label: Text(_formatTime(context, minute)),
                avatar: const Icon(Icons.alarm, size: 18),
                onDeleted: widget.enabled && _minutes.length > 1
                    ? () => _removeTime(minute)
                    : null,
              );
            }).toList(growable: false),
          ),
        ),
      ],
    );
  }

  String _formatTime(BuildContext context, int minute) {
    return TimeOfDay(hour: minute ~/ 60, minute: minute % 60).format(context);
  }
}
