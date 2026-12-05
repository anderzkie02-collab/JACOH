-- Preserve existing addresses and store verified PSGC selections for new ones.
ALTER TABLE public.customers ADD COLUMN IF NOT EXISTS address_details jsonb NOT NULL DEFAULT '{}'::jsonb;
