-- Deprecated compatibility file.
-- Run seed_jacoh_apparel_2023_2026.sql, then run refresh_seeded_customer_history.sql.
-- The refresh script creates the randomized 60 Registered / 60 Walk-in history
-- records with Philippine locations and non-deliverable Gmail-style addresses.
DO $deprecated$
BEGIN
  RAISE NOTICE 'No data changed. Run database/seeds/refresh_seeded_customer_history.sql for the final customer history setup.';
END
$deprecated$;
