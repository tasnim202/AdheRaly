class BloodPressureRecord {
  const BloodPressureRecord({
    required this.id,
    required this.systolic,
    required this.diastolic,
    required this.recordedAtUtc,
  });

  final int id;
  final int systolic;
  final int diastolic;
  final DateTime recordedAtUtc;

  DateTime get recordedAtLocal => recordedAtUtc.toLocal();

  factory BloodPressureRecord.fromMap(Map<String, Object?> map) {
    return BloodPressureRecord(
      id: map['record_id']! as int,
      systolic: map['systolic_mm_hg']! as int,
      diastolic: map['diastolic_mm_hg']! as int,
      recordedAtUtc: DateTime.fromMillisecondsSinceEpoch(
        map['recorded_at_utc_ms']! as int,
        isUtc: true,
      ),
    );
  }
}

class DailyBloodPressureAverage {
  const DailyBloodPressureAverage({
    required this.date,
    required this.averageSystolic,
    required this.averageDiastolic,
    required this.readingCount,
  });

  final DateTime date;
  final double averageSystolic;
  final double averageDiastolic;
  final int readingCount;
}
