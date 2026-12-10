-- Preserve current customer records as Registered while enabling Owner-created Walk-in profiles.
ALTER TABLE public.customers
  ADD COLUMN IF NOT EXISTS customer_type text NOT NULL DEFAULT 'registered';

-- Walk-in customers may be recorded without an email address.
ALTER TABLE public.customers
  ALTER COLUMN email DROP NOT NULL;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid = 'public.customers'::regclass
      AND conname = 'customers_customer_type_check'
  ) THEN
    ALTER TABLE public.customers
      ADD CONSTRAINT customers_customer_type_check
      CHECK (customer_type IN ('registered', 'walk_in'));
  END IF;
END
$$;
