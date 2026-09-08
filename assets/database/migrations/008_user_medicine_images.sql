-- Optional patient-provided medication photos. Paths point to files stored
-- privately inside the application support directory on this device.

ALTER TABLE medicines
ADD COLUMN user_image_path TEXT
CHECK (
  user_image_path IS NULL
  OR length(trim(user_image_path)) > 0
);
