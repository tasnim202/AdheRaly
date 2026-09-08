CREATE TABLE IF NOT EXISTS app_settings (
  settings_id INTEGER PRIMARY KEY CHECK (settings_id = 1),
  language_code TEXT NOT NULL DEFAULT 'ar'
    CHECK (language_code IN ('ar', 'en')),
  font_scale REAL NOT NULL DEFAULT 1.0
    CHECK (font_scale BETWEEN 0.9 AND 1.3),
  updated_at_utc_ms INTEGER NOT NULL
);

-- statement-breakpoint

INSERT OR IGNORE INTO app_settings (
  settings_id,
  language_code,
  font_scale,
  updated_at_utc_ms
) VALUES (1, 'ar', 1.0, 0);
