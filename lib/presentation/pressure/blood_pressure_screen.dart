import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../data/repositories/blood_pressure_repository.dart';
import '../../domain/models/blood_pressure_record.dart';
import '../../l10n/app_strings.dart';

class BloodPressureScreen extends StatefulWidget {
  const BloodPressureScreen({
    required this.repository,
    super.key,
  });

  final BloodPressureRepository repository;

  @override
  State<BloodPressureScreen> createState() => _BloodPressureScreenState();
}

class _BloodPressureScreenState extends State<BloodPressureScreen> {
  late DateTime _selectedDay;
  late Future<List<BloodPressureRecord>> _dayReadings;
  late Future<List<DailyBloodPressureAverage>> _weeklyAverages;

  @override
  void initState() {
    super.initState();
    _selectedDay = _dayOnly(DateTime.now());
    _reload();
  }

  void _reload() {
    _dayReadings = widget.repository.listForLocalDay(_selectedDay);
    _weeklyAverages = widget.repository.listAveragesForWeek(
      _weekStart(_selectedDay),
    );
  }

  void _reloadWithState() {
    if (mounted) {
      setState(_reload);
    }
  }

  Future<void> _chooseDay(DateTime day) async {
    setState(() {
      _selectedDay = _dayOnly(day);
      _reload();
    });
  }

  Future<void> _openEditor([BloodPressureRecord? record]) async {
    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return _BloodPressureEditorDialog(
          repository: widget.repository,
          record: record,
        );
      },
    );
    if (saved == true && mounted) {
      _reloadWithState();
    }
  }

  Future<void> _delete(BloodPressureRecord record) async {
    final AppStrings strings = context.strings;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(strings.text('deletePressureReadingTitle')),
          content: Text(strings.text('deletePressureReadingBody')),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(strings.text('cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(strings.text('delete')),
            ),
          ],
        );
      },
    );
    if (confirmed != true) {
      return;
    }
    try {
      await widget.repository.delete(record.id);
      _reloadWithState();
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(strings.text('pressureReadingDeleteFailed'))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return Scaffold(
      appBar: AppBar(title: Text(strings.text('bloodPressure'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: <Widget>[
            Card(
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      Icons.monitor_heart_outlined,
                      color: Theme.of(context).colorScheme.primary,
                      size: 28,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        strings.text('bloodPressureIntro'),
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => _openEditor(),
              icon: const Icon(Icons.add),
              label: Text(strings.text('addPressureReading')),
            ),
            const SizedBox(height: 24),
            Text(
              strings.text('dailyPressureChart'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            _DayPicker(
              day: _selectedDay,
              onPrevious: () => _chooseDay(
                _selectedDay.subtract(const Duration(days: 1)),
              ),
              onNext: _selectedDay.isBefore(_dayOnly(DateTime.now()))
                  ? () => _chooseDay(
                        _selectedDay.add(const Duration(days: 1)),
                      )
                  : null,
            ),
            const SizedBox(height: 10),
            FutureBuilder<List<BloodPressureRecord>>(
              future: _dayReadings,
              builder: (
                BuildContext context,
                AsyncSnapshot<List<BloodPressureRecord>> snapshot,
              ) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const SizedBox(
                    height: 180,
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasError) {
                  return _PressureError(onRetry: _reloadWithState);
                }
                final List<BloodPressureRecord> readings =
                    snapshot.data ?? <BloodPressureRecord>[];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (readings.isEmpty)
                      _EmptyPressureCard(
                        text: strings.text('noPressureReadingsForDay'),
                      )
                    else ...<Widget>[
                      _PressureChartCard(
                        values: readings
                            .map(
                              (BloodPressureRecord reading) => _ChartValue(
                                label: _formatTime(reading.recordedAtLocal),
                                systolic: reading.systolic.toDouble(),
                                diastolic: reading.diastolic.toDouble(),
                              ),
                            )
                            .toList(growable: false),
                        semanticLabel: strings.text('dailyPressureChart'),
                      ),
                      const SizedBox(height: 12),
                      ...readings.map(
                        (BloodPressureRecord reading) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _ReadingTile(
                            reading: reading,
                            onEdit: () => _openEditor(reading),
                            onDelete: () => _delete(reading),
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: 24),
            Text(
              strings.text('weeklyPressureChart'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            FutureBuilder<List<DailyBloodPressureAverage>>(
              future: _weeklyAverages,
              builder: (
                BuildContext context,
                AsyncSnapshot<List<DailyBloodPressureAverage>> snapshot,
              ) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const SizedBox(
                    height: 180,
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasError) {
                  return _PressureError(onRetry: _reloadWithState);
                }
                final List<DailyBloodPressureAverage> averages =
                    snapshot.data ?? <DailyBloodPressureAverage>[];
                if (averages.isEmpty) {
                  return _EmptyPressureCard(
                    text: strings.text('noWeeklyPressureReadings'),
                  );
                }
                return _PressureChartCard(
                  values: averages
                      .map(
                        (DailyBloodPressureAverage average) => _ChartValue(
                          label: _formatWeekday(context, average.date),
                          systolic: average.averageSystolic,
                          diastolic: average.averageDiastolic,
                        ),
                      )
                      .toList(growable: false),
                  semanticLabel: strings.text('weeklyPressureChart'),
                );
              },
            ),
            const SizedBox(height: 10),
            Text(
              strings.text('pressureStoredLocally'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  static DateTime _dayOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static DateTime _weekStart(DateTime value) {
    final DateTime day = _dayOnly(value);
    return day.subtract(Duration(days: day.weekday % DateTime.daysPerWeek));
  }

  String _formatTime(DateTime value) {
    final String hour = value.hour.toString().padLeft(2, '0');
    final String minute = value.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  String _formatWeekday(BuildContext context, DateTime value) {
    final bool arabic = Localizations.localeOf(context).languageCode == 'ar';
    const List<String> arabicDays = <String>[
      'أحد',
      'اثن',
      'ثلا',
      'أرب',
      'خمي',
      'جمع',
      'سبت',
    ];
    const List<String> englishDays = <String>[
      'Sun',
      'Mon',
      'Tue',
      'Wed',
      'Thu',
      'Fri',
      'Sat',
    ];
    return (arabic ? arabicDays : englishDays)[value.weekday % 7];
  }
}

class _DayPicker extends StatelessWidget {
  const _DayPicker({
    required this.day,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime day;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final String date =
        '${day.day.toString().padLeft(2, '0')}/${day.month.toString().padLeft(2, '0')}/${day.year}';
    return Card(
      elevation: 0,
      child: Row(
        children: <Widget>[
          IconButton(
            onPressed: onPrevious,
            tooltip: context.strings.text('previousDay'),
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: Text(
              date,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          IconButton(
            onPressed: onNext,
            tooltip: context.strings.text('nextDay'),
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }
}

class _ReadingTile extends StatelessWidget {
  const _ReadingTile({
    required this.reading,
    required this.onEdit,
    required this.onDelete,
  });

  final BloodPressureRecord reading;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final String time =
        '${reading.recordedAtLocal.hour.toString().padLeft(2, '0')}:${reading.recordedAtLocal.minute.toString().padLeft(2, '0')}';
    return Card(
      elevation: 0,
      child: ListTile(
        leading: const Icon(Icons.monitor_heart_outlined),
        title: Text('${reading.systolic}/${reading.diastolic} mmHg'),
        subtitle:
            Text('$time • ${context.strings.text('bloodPressureReading')}'),
        trailing: PopupMenuButton<String>(
          onSelected: (String value) {
            if (value == 'edit') {
              onEdit();
            } else {
              onDelete();
            }
          },
          itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
            PopupMenuItem<String>(
              value: 'edit',
              child: Text(context.strings.text('edit')),
            ),
            PopupMenuItem<String>(
              value: 'delete',
              child: Text(context.strings.text('delete')),
            ),
          ],
        ),
      ),
    );
  }
}

class _PressureChartCard extends StatelessWidget {
  const _PressureChartCard({
    required this.values,
    required this.semanticLabel,
  });

  final List<_ChartValue> values;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final AppStatusColors status = context.statusColors;
    final Color systolicColor = status.danger;
    final Color diastolicColor = Theme.of(context).colorScheme.primary;
    return Semantics(
      label: semanticLabel,
      child: Card(
        elevation: 0,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
          child: Column(
            children: <Widget>[
              SizedBox(
                height: 230,
                width: double.infinity,
                child: CustomPaint(
                  painter: _PressureChartPainter(
                    values: values,
                    systolicColor: systolicColor,
                    diastolicColor: diastolicColor,
                    gridColor: Theme.of(context).colorScheme.outlineVariant,
                    labelColor: Theme.of(context).colorScheme.onSurfaceVariant,
                    textDirection: Directionality.of(context),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  _LegendDot(color: systolicColor, label: 'SYS'),
                  const SizedBox(width: 18),
                  _LegendDot(color: diastolicColor, label: 'DIA'),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label, style: Theme.of(context).textTheme.labelMedium),
      ],
    );
  }
}

class _ChartValue {
  const _ChartValue({
    required this.label,
    required this.systolic,
    required this.diastolic,
  });

  final String label;
  final double systolic;
  final double diastolic;
}

class _PressureChartPainter extends CustomPainter {
  _PressureChartPainter({
    required this.values,
    required this.systolicColor,
    required this.diastolicColor,
    required this.gridColor,
    required this.labelColor,
    required this.textDirection,
  });

  final List<_ChartValue> values;
  final Color systolicColor;
  final Color diastolicColor;
  final Color gridColor;
  final Color labelColor;
  final TextDirection textDirection;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) {
      return;
    }
    const double left = 34;
    const double right = 12;
    const double top = 12;
    const double bottom = 30;
    final double chartWidth = math.max(1, size.width - left - right);
    final double chartHeight = math.max(1, size.height - top - bottom);
    final List<double> all = <double>[
      ...values.map((_ChartValue value) => value.systolic),
      ...values.map((_ChartValue value) => value.diastolic),
    ];
    final double minimum =
        (all.reduce((double a, double b) => math.min(a, b)) - 10)
            .clamp(0, 300)
            .toDouble();
    final double maximum =
        (all.reduce((double a, double b) => math.max(a, b)) + 10)
            .clamp(1, 300)
            .toDouble();
    final double range = math.max(1, maximum - minimum);
    final Paint gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    final Paint systolicPaint = Paint()
      ..color = systolicColor
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final Paint diastolicPaint = Paint()
      ..color = diastolicColor
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (int index = 0; index <= 4; index++) {
      final double y = top + chartHeight * index / 4;
      canvas.drawLine(
          Offset(left, y), Offset(size.width - right, y), gridPaint);
      final double value = maximum - range * index / 4;
      _drawText(
        canvas,
        value.round().toString(),
        Offset(0, y - 8),
        width: left - 5,
        align: TextAlign.right,
        fontSize: 10,
      );
    }

    final Path systolicPath = Path();
    final Path diastolicPath = Path();
    for (int index = 0; index < values.length; index++) {
      final double x = values.length == 1
          ? left + chartWidth / 2
          : left + chartWidth * index / (values.length - 1);
      final double systolicY = _yFor(
        values[index].systolic,
        minimum,
        range,
        top,
        chartHeight,
      );
      final double diastolicY = _yFor(
        values[index].diastolic,
        minimum,
        range,
        top,
        chartHeight,
      );
      if (index == 0) {
        systolicPath.moveTo(x, systolicY);
        diastolicPath.moveTo(x, diastolicY);
      } else {
        systolicPath.lineTo(x, systolicY);
        diastolicPath.lineTo(x, diastolicY);
      }
      canvas.drawCircle(
          Offset(x, systolicY), 4, Paint()..color = systolicColor);
      canvas.drawCircle(
        Offset(x, diastolicY),
        4,
        Paint()..color = diastolicColor,
      );
      if (values.length <= 7 || index.isEven || index == values.length - 1) {
        _drawText(
          canvas,
          values[index].label,
          Offset(x - 26, size.height - bottom + 8),
          width: 52,
          align: TextAlign.center,
          fontSize: 10,
        );
      }
    }
    canvas.drawPath(systolicPath, systolicPaint);
    canvas.drawPath(diastolicPath, diastolicPaint);
  }

  double _yFor(
    double value,
    double minimum,
    double range,
    double top,
    double height,
  ) {
    return top + height * (1 - (value - minimum) / range);
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset offset, {
    required double width,
    required TextAlign align,
    required double fontSize,
  }) {
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: labelColor, fontSize: fontSize),
      ),
      textAlign: align,
      textDirection: textDirection,
      maxLines: 1,
    )..layout(maxWidth: width);
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _PressureChartPainter oldDelegate) => true;
}

class _EmptyPressureCard extends StatelessWidget {
  const _EmptyPressureCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(text, textAlign: TextAlign.center),
      ),
    );
  }
}

class _PressureError extends StatelessWidget {
  const _PressureError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: <Widget>[
            Text(context.strings.text('pressureLoadError')),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: onRetry,
              child: Text(context.strings.text('reload')),
            ),
          ],
        ),
      ),
    );
  }
}

class _BloodPressureEditorDialog extends StatefulWidget {
  const _BloodPressureEditorDialog({
    required this.repository,
    this.record,
  });

  final BloodPressureRepository repository;
  final BloodPressureRecord? record;

  @override
  State<_BloodPressureEditorDialog> createState() =>
      _BloodPressureEditorDialogState();
}

class _BloodPressureEditorDialogState
    extends State<_BloodPressureEditorDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _systolicController;
  late final TextEditingController _diastolicController;
  late DateTime _recordedAt;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final BloodPressureRecord? record = widget.record;
    _systolicController = TextEditingController(
      text: record?.systolic.toString() ?? '',
    );
    _diastolicController = TextEditingController(
      text: record?.diastolic.toString() ?? '',
    );
    _recordedAt = record?.recordedAtLocal ?? DateTime.now();
  }

  @override
  void dispose() {
    _systolicController.dispose();
    _diastolicController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    return AlertDialog(
      title: Text(
        strings.text(
          widget.record == null ? 'addPressureReading' : 'editPressureReading',
        ),
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextFormField(
                controller: _systolicController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: strings.text('systolicPressure'),
                  suffixText: 'mmHg',
                ),
                validator: (String? value) => _validateValue(value, strings),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _diastolicController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: strings.text('diastolicPressure'),
                  suffixText: 'mmHg',
                ),
                validator: (String? value) => _validateValue(value, strings),
              ),
              const SizedBox(height: 16),
              _DateTimeButton(
                icon: Icons.calendar_today_outlined,
                label: strings.text('readingDate'),
                value:
                    '${_recordedAt.day.toString().padLeft(2, '0')}/${_recordedAt.month.toString().padLeft(2, '0')}/${_recordedAt.year}',
                onTap: _pickDate,
              ),
              const SizedBox(height: 8),
              _DateTimeButton(
                icon: Icons.schedule_outlined,
                label: strings.text('readingTime'),
                value:
                    '${_recordedAt.hour.toString().padLeft(2, '0')}:${_recordedAt.minute.toString().padLeft(2, '0')}',
                onTap: _pickTime,
              ),
              if (_error != null) ...<Widget>[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: Text(strings.text('cancel')),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(
            _saving ? strings.text('saving') : strings.text('saveReading'),
          ),
        ),
      ],
    );
  }

  String? _validateValue(String? value, AppStrings strings) {
    final int? parsed = int.tryParse(value?.trim() ?? '');
    return parsed == null || parsed < 1 || parsed > 300
        ? strings.text('pressureValueInvalid')
        : null;
  }

  Future<void> _pickDate() async {
    final DateTime now = DateTime.now();
    final DateTime? date = await showDatePicker(
      context: context,
      initialDate: _recordedAt,
      firstDate: DateTime(now.year - 10),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (date != null && mounted) {
      setState(() {
        _recordedAt = DateTime(
          date.year,
          date.month,
          date.day,
          _recordedAt.hour,
          _recordedAt.minute,
        );
      });
    }
  }

  Future<void> _pickTime() async {
    final TimeOfDay? time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_recordedAt),
    );
    if (time != null && mounted) {
      setState(() {
        _recordedAt = DateTime(
          _recordedAt.year,
          _recordedAt.month,
          _recordedAt.day,
          time.hour,
          time.minute,
        );
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final int systolic = int.parse(_systolicController.text.trim());
    final int diastolic = int.parse(_diastolicController.text.trim());
    if (systolic <= diastolic) {
      setState(() => _error = context.strings.text('pressureOrderInvalid'));
      return;
    }
    if (_recordedAt.isAfter(DateTime.now().add(const Duration(minutes: 1)))) {
      setState(() => _error = context.strings.text('pressureFutureInvalid'));
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final BloodPressureRecord? record = widget.record;
      if (record == null) {
        await widget.repository.create(
          systolic: systolic,
          diastolic: diastolic,
          recordedAtLocal: _recordedAt,
        );
      } else {
        await widget.repository.update(
          id: record.id,
          systolic: systolic,
          diastolic: diastolic,
          recordedAtLocal: _recordedAt,
        );
      }
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on Object {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = context.strings.text('pressureReadingSaveFailed');
        });
      }
    }
  }
}

class _DateTimeButton extends StatelessWidget {
  const _DateTimeButton({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon),
      label: Expanded(
        child: Text('$label: $value', textAlign: TextAlign.start),
      ),
    );
  }
}
