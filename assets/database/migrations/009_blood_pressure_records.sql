-- Patient-entered blood pressure readings. Values are stored locally in mmHg.

CREATE TABLE IF NOT EXISTS blood_pressure_records (
  record_id INTEGER PRIMARY KEY AUTOINCREMENT,
  systolic_mm_hg INTEGER NOT NULL CHECK (systolic_mm_hg BETWEEN 1 AND 300),
  diastolic_mm_hg INTEGER NOT NULL CHECK (diastolic_mm_hg BETWEEN 1 AND 300),
  recorded_at_utc_ms INTEGER NOT NULL,
  created_at_utc_ms INTEGER NOT NULL,
  updated_at_utc_ms INTEGER NOT NULL,
  CHECK (systolic_mm_hg > diastolic_mm_hg)
);

-- statement-breakpoint

CREATE INDEX IF NOT EXISTS ix_blood_pressure_recorded_at
ON blood_pressure_records(recorded_at_utc_ms DESC);
