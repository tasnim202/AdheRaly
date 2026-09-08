ALTER TABLE patient_profiles
ADD COLUMN blood_type TEXT CHECK (
  blood_type IS NULL
  OR blood_type IN ('A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-')
);
