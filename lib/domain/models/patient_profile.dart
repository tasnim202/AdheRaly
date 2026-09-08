enum PatientGender {
  female,
  male;

  static PatientGender? fromDatabase(String? value) {
    if (value == null) {
      return null;
    }
    return PatientGender.values.byName(value);
  }
}

enum PatientBloodType {
  aPositive('A+'),
  aNegative('A-'),
  bPositive('B+'),
  bNegative('B-'),
  abPositive('AB+'),
  abNegative('AB-'),
  oPositive('O+'),
  oNegative('O-');

  const PatientBloodType(this.label);

  final String label;

  static PatientBloodType? fromDatabase(String? value) {
    if (value == null) {
      return null;
    }
    for (final PatientBloodType bloodType in PatientBloodType.values) {
      if (bloodType.label == value) {
        return bloodType;
      }
    }
    return null;
  }
}

class PatientProfile {
  const PatientProfile({
    required this.displayName,
    required this.dateOfBirth,
    this.gender,
    this.bloodType,
  });

  final String displayName;
  final DateTime dateOfBirth;
  final PatientGender? gender;
  final PatientBloodType? bloodType;

  factory PatientProfile.fromAge({
    required String displayName,
    required int age,
    PatientBloodType? bloodType,
  }) {
    final DateTime today = DateTime.now();
    return PatientProfile(
      displayName: displayName,
      dateOfBirth: DateTime(today.year - age, today.month, today.day),
      bloodType: bloodType,
    );
  }

  int ageOn(DateTime date) {
    int age = date.year - dateOfBirth.year;
    final bool beforeBirthday = date.month < dateOfBirth.month ||
        (date.month == dateOfBirth.month && date.day < dateOfBirth.day);
    if (beforeBirthday) {
      age--;
    }
    return age;
  }

  factory PatientProfile.fromMap(Map<String, Object?> map) {
    return PatientProfile(
      displayName: map['display_name']! as String,
      dateOfBirth: DateTime.parse(map['date_of_birth']! as String),
      gender: PatientGender.fromDatabase(map['gender'] as String?),
      bloodType: PatientBloodType.fromDatabase(map['blood_type'] as String?),
    );
  }
}
