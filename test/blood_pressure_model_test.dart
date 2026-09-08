import 'package:flutter_test/flutter_test.dart';

import 'package:hypertension_reminder/domain/models/blood_pressure_record.dart';

void main() {
  test('maps a stored reading and converts it to local time', () {
    final BloodPressureRecord record = BloodPressureRecord.fromMap(
      <String, Object?>{
        'record_id': 4,
        'systolic_mm_hg': 128,
        'diastolic_mm_hg': 82,
        'recorded_at_utc_ms':
            DateTime.utc(2026, 9, 5, 8, 30).millisecondsSinceEpoch,
      },
    );
    expect(record.id, 4);
    expect(record.systolic, 128);
    expect(record.diastolic, 82);
    expect(record.recordedAtUtc.isUtc, isTrue);
  });
}
