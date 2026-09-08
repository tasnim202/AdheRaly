ALTER TABLE medicines
ADD COLUMN entry_type TEXT NOT NULL DEFAULT 'catalog'
CHECK (entry_type IN ('catalog', 'user'));

-- statement-breakpoint

CREATE INDEX ix_medicines_entry_type
ON medicines(entry_type, is_active);
