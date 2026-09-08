CREATE TABLE IF NOT EXISTS medicine_strengths (
  strength_id TEXT PRIMARY KEY CHECK (length(trim(strength_id)) > 0),
  medicine_id TEXT NOT NULL,
  strength TEXT NOT NULL CHECK (length(trim(strength)) > 0),
  sort_order INTEGER NOT NULL CHECK (sort_order >= 0),
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
  updated_at_utc_ms INTEGER NOT NULL,
  UNIQUE (medicine_id, strength),
  FOREIGN KEY (medicine_id) REFERENCES medicines(medicine_id)
    ON UPDATE CASCADE ON DELETE CASCADE
);

-- statement-breakpoint

ALTER TABLE treatment_plans
ADD COLUMN medicine_strength_id TEXT
REFERENCES medicine_strengths(strength_id)
  ON UPDATE CASCADE ON DELETE RESTRICT;

-- statement-breakpoint

CREATE INDEX ix_medicine_strengths_active
ON medicine_strengths(medicine_id, is_active, sort_order);

-- statement-breakpoint

CREATE TRIGGER validate_treatment_strength_insert
BEFORE INSERT ON treatment_plans
WHEN NEW.medicine_strength_id IS NOT NULL
  AND NOT EXISTS (
    SELECT 1
    FROM medicine_strengths ms
    WHERE ms.strength_id = NEW.medicine_strength_id
      AND ms.medicine_id = NEW.medicine_id
  )
BEGIN
  SELECT RAISE(ABORT, 'Medicine strength does not belong to medicine');
END;

-- statement-breakpoint

CREATE TRIGGER validate_treatment_strength_update
BEFORE UPDATE OF medicine_id, medicine_strength_id ON treatment_plans
WHEN NEW.medicine_strength_id IS NOT NULL
  AND NOT EXISTS (
    SELECT 1
    FROM medicine_strengths ms
    WHERE ms.strength_id = NEW.medicine_strength_id
      AND ms.medicine_id = NEW.medicine_id
  )
BEGIN
  SELECT RAISE(ABORT, 'Medicine strength does not belong to medicine');
END;
