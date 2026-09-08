-- AdheRa database schema, version 1.
-- Dates use YYYY-MM-DD. Instants use UTC Unix milliseconds.

CREATE TABLE patient_profiles (
  profile_id INTEGER PRIMARY KEY CHECK (profile_id = 1),
  display_name TEXT NOT NULL CHECK (length(trim(display_name)) BETWEEN 1 AND 100),
  date_of_birth TEXT NOT NULL CHECK (length(date_of_birth) = 10),
  gender TEXT CHECK (gender IS NULL OR gender IN ('female', 'male')),
  created_at_utc_ms INTEGER NOT NULL,
  updated_at_utc_ms INTEGER NOT NULL
);

-- statement-breakpoint

CREATE TABLE medicine_groups (
  group_id TEXT PRIMARY KEY CHECK (length(trim(group_id)) > 0),
  name_ar TEXT NOT NULL CHECK (length(trim(name_ar)) > 0),
  name_en TEXT NOT NULL CHECK (length(trim(name_en)) > 0),
  sort_order INTEGER NOT NULL CHECK (sort_order >= 0),
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
  updated_at_utc_ms INTEGER NOT NULL
);

-- statement-breakpoint

CREATE TABLE medicines (
  medicine_id TEXT PRIMARY KEY CHECK (length(trim(medicine_id)) > 0),
  entry_type TEXT NOT NULL DEFAULT 'catalog' CHECK (
    entry_type IN ('catalog', 'user')
  ),
  scientific_name_ar TEXT NOT NULL CHECK (length(trim(scientific_name_ar)) > 0),
  scientific_name_en TEXT NOT NULL CHECK (length(trim(scientific_name_en)) > 0),
  trade_name_ar TEXT NOT NULL CHECK (length(trim(trade_name_ar)) > 0),
  trade_name_en TEXT NOT NULL CHECK (length(trim(trade_name_en)) > 0),
  strength TEXT,
  dosage_form_ar TEXT NOT NULL CHECK (length(trim(dosage_form_ar)) > 0),
  dosage_form_en TEXT NOT NULL CHECK (length(trim(dosage_form_en)) > 0),
  description_ar TEXT NOT NULL CHECK (length(trim(description_ar)) > 0),
  description_en TEXT NOT NULL CHECK (length(trim(description_en)) > 0),
  image_file TEXT NOT NULL CHECK (length(trim(image_file)) > 0),
  source_name TEXT NOT NULL CHECK (length(trim(source_name)) > 0),
  source_url TEXT NOT NULL CHECK (length(trim(source_url)) > 0),
  review_status TEXT NOT NULL CHECK (review_status IN ('draft', 'approved')),
  reviewed_by TEXT,
  reviewed_at TEXT,
  image_permission_ref TEXT NOT NULL CHECK (length(trim(image_permission_ref)) > 0),
  search_name_ar TEXT NOT NULL,
  search_name_en TEXT NOT NULL,
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
  updated_at_utc_ms INTEGER NOT NULL,
  CHECK (
    review_status = 'draft'
    OR (
      reviewed_by IS NOT NULL
      AND length(trim(reviewed_by)) > 0
      AND reviewed_at IS NOT NULL
      AND length(reviewed_at) = 10
    )
  )
);

-- statement-breakpoint

CREATE TABLE medicine_group_memberships (
  medicine_id TEXT NOT NULL,
  group_id TEXT NOT NULL,
  is_primary INTEGER NOT NULL DEFAULT 0 CHECK (is_primary IN (0, 1)),
  PRIMARY KEY (medicine_id, group_id),
  FOREIGN KEY (medicine_id) REFERENCES medicines(medicine_id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  FOREIGN KEY (group_id) REFERENCES medicine_groups(group_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
);

-- statement-breakpoint

CREATE UNIQUE INDEX ux_medicine_one_primary_group
ON medicine_group_memberships(medicine_id)
WHERE is_primary = 1;

-- statement-breakpoint

CREATE TABLE catalog_metadata (
  metadata_key TEXT PRIMARY KEY,
  metadata_value TEXT NOT NULL
);

-- statement-breakpoint

CREATE TABLE treatment_plans (
  treatment_plan_id INTEGER PRIMARY KEY AUTOINCREMENT,
  medicine_id TEXT NOT NULL,
  start_date TEXT NOT NULL CHECK (length(start_date) = 10),
  end_date TEXT NOT NULL CHECK (length(end_date) = 10),
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'ended')),
  created_at_utc_ms INTEGER NOT NULL,
  updated_at_utc_ms INTEGER NOT NULL,
  CHECK (start_date <= end_date),
  FOREIGN KEY (medicine_id) REFERENCES medicines(medicine_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
);

-- statement-breakpoint

CREATE TABLE reminder_times (
  reminder_time_id INTEGER PRIMARY KEY AUTOINCREMENT,
  treatment_plan_id INTEGER NOT NULL,
  minute_of_day INTEGER NOT NULL CHECK (minute_of_day BETWEEN 0 AND 1439),
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
  created_at_utc_ms INTEGER NOT NULL,
  UNIQUE (treatment_plan_id, minute_of_day),
  UNIQUE (treatment_plan_id, reminder_time_id),
  FOREIGN KEY (treatment_plan_id) REFERENCES treatment_plans(treatment_plan_id)
    ON UPDATE CASCADE ON DELETE CASCADE
);

-- statement-breakpoint

CREATE TABLE dose_events (
  dose_event_id INTEGER PRIMARY KEY AUTOINCREMENT,
  treatment_plan_id INTEGER NOT NULL,
  reminder_time_id INTEGER NOT NULL,
  local_date TEXT NOT NULL CHECK (length(local_date) = 10),
  timezone_id TEXT NOT NULL CHECK (length(trim(timezone_id)) > 0),
  scheduled_for_utc_ms INTEGER NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'taken', 'missed')),
  taken_at_utc_ms INTEGER,
  snooze_count INTEGER NOT NULL DEFAULT 0 CHECK (snooze_count BETWEEN 0 AND 3),
  last_snoozed_at_utc_ms INTEGER,
  created_at_utc_ms INTEGER NOT NULL,
  updated_at_utc_ms INTEGER NOT NULL,
  UNIQUE (reminder_time_id, scheduled_for_utc_ms),
  CHECK (
    (status = 'taken' AND taken_at_utc_ms IS NOT NULL)
    OR (status <> 'taken' AND taken_at_utc_ms IS NULL)
  ),
  FOREIGN KEY (treatment_plan_id) REFERENCES treatment_plans(treatment_plan_id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  FOREIGN KEY (treatment_plan_id, reminder_time_id)
    REFERENCES reminder_times(treatment_plan_id, reminder_time_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
);

-- statement-breakpoint

CREATE TABLE scheduled_notifications (
  notification_id INTEGER PRIMARY KEY,
  dose_event_id INTEGER NOT NULL,
  notification_kind TEXT NOT NULL CHECK (
    notification_kind IN ('primary', 'repeat_1', 'repeat_2', 'repeat_3', 'snooze')
  ),
  scheduled_for_utc_ms INTEGER NOT NULL,
  state TEXT NOT NULL DEFAULT 'pending' CHECK (
    state IN ('pending', 'cancelled', 'delivered')
  ),
  UNIQUE (dose_event_id, notification_kind, scheduled_for_utc_ms),
  FOREIGN KEY (dose_event_id) REFERENCES dose_events(dose_event_id)
    ON UPDATE CASCADE ON DELETE CASCADE
);

-- statement-breakpoint

CREATE INDEX ix_groups_active_sort
ON medicine_groups(is_active, sort_order);

-- statement-breakpoint

CREATE INDEX ix_medicines_active_ar
ON medicines(is_active, search_name_ar);

-- statement-breakpoint

CREATE INDEX ix_medicines_active_en
ON medicines(is_active, search_name_en);

-- statement-breakpoint

CREATE INDEX ix_medicines_entry_type
ON medicines(entry_type, is_active);

-- statement-breakpoint

CREATE INDEX ix_treatment_plans_active_dates
ON treatment_plans(status, start_date, end_date);

-- statement-breakpoint

CREATE INDEX ix_reminder_times_active_plan
ON reminder_times(is_active, treatment_plan_id, minute_of_day);

-- statement-breakpoint

CREATE INDEX ix_dose_events_local_date_status
ON dose_events(local_date, status, scheduled_for_utc_ms);

-- statement-breakpoint

CREATE INDEX ix_notifications_pending_time
ON scheduled_notifications(state, scheduled_for_utc_ms);
