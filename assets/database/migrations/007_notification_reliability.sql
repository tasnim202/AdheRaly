ALTER TABLE dose_events
ADD COLUMN snoozed_until_utc_ms INTEGER;

-- statement-breakpoint

UPDATE treatment_plans
SET medicine_strength_id = (
  SELECT ms.strength_id
  FROM medicine_strengths ms
  WHERE ms.medicine_id = treatment_plans.medicine_id
    AND ms.is_active = 1
  ORDER BY ms.sort_order ASC, ms.strength_id ASC
  LIMIT 1
)
WHERE treatment_plans.medicine_strength_id IS NULL
  AND (
    SELECT COUNT(*)
    FROM medicine_strengths ms
    WHERE ms.medicine_id = treatment_plans.medicine_id
      AND ms.is_active = 1
  ) = 1;
