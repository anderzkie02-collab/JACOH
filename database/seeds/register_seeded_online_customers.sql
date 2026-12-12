-- Create history-only customer account records for the synthetic online-order contacts.
-- These addresses end in the reserved .invalid domain and cannot receive email.
-- Accounts are inactive with random bcrypt passwords; they are for admin history only.
-- Do not use this for real customer registration.
BEGIN;

DO $register_seed_history$
DECLARE
  eligible_count integer;
  linked_count integer;
BEGIN
  IF EXISTS (
    SELECT 1 FROM public.olap_seed_log
    WHERE table_name='users' AND row_id LIKE 'SEED-V3:%'
  ) THEN
    RAISE NOTICE 'History-only customer accounts already exist; no changes made.';
    RETURN;
  END IF;

  SELECT count(*) INTO eligible_count
  FROM public.customers c
  WHERE c.email LIKE 'seed-jacoh-v2-%@example.invalid'
    AND EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.customer_id=c.id AND o.id LIKE 'SEED-V2-%'
    );

  IF eligible_count <> 120 THEN
    RAISE EXCEPTION 'Expected 120 seed customers with online orders, found %; no changes made.', eligible_count;
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.customers c
    WHERE c.email LIKE 'seed-jacoh-v2-%@example.invalid'
      AND c.user_id IS NOT NULL
  ) THEN
    RAISE EXCEPTION 'A seed contact is already linked to a user; review before proceeding.';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.customers c
    CROSS JOIN LATERAL (
      SELECT trim(BOTH '.' FROM regexp_replace(lower(c.full_name), '[^a-z0-9]+', '.', 'g'))
        || '.seed' || lpad(c.id::text,5,'0') || '@gmail.com.invalid' AS generated_email
    ) e
    JOIN public.users u ON lower(u.email)=lower(e.generated_email)
    WHERE c.email LIKE 'seed-jacoh-v2-%@example.invalid'
  ) THEN
    RAISE EXCEPTION 'A generated history email already exists on a user; review before proceeding.';
  END IF;

  INSERT INTO public.users(email,full_name,password_hash,account_type,active,created_at,updated_at)
  SELECT
    trim(BOTH '.' FROM regexp_replace(lower(c.full_name), '[^a-z0-9]+', '.', 'g'))
      || '.seed' || lpad(c.id::text,5,'0') || '@gmail.com.invalid',
    c.full_name,
    crypt(encode(gen_random_bytes(32),'hex'),gen_salt('bf',12)),
    'customer',
    0,
    min(o.created_at),
    min(o.created_at)
  FROM public.customers c
  JOIN public.orders o ON o.customer_id=c.id AND o.id LIKE 'SEED-V2-%'
  WHERE c.email LIKE 'seed-jacoh-v2-%@example.invalid'
  GROUP BY c.id,c.full_name;

  UPDATE public.customers c
  SET email = trim(BOTH '.' FROM regexp_replace(lower(c.full_name), '[^a-z0-9]+', '.', 'g'))
        || '.seed' || lpad(c.id::text,5,'0') || '@gmail.com.invalid',
      user_id = u.id,
      customer_type = 'registered',
      updated_at = now(),
      address_details = coalesce(c.address_details,'{}'::jsonb)
        || jsonb_build_object(
          'synthetic_history_only_account', true,
          'seed_original_email', c.email
        )
  FROM public.users u
  WHERE c.email LIKE 'seed-jacoh-v2-%@example.invalid'
    AND u.email = trim(BOTH '.' FROM regexp_replace(lower(c.full_name), '[^a-z0-9]+', '.', 'g'))
        || '.seed' || lpad(c.id::text,5,'0') || '@gmail.com.invalid'
    AND u.account_type='customer'
    AND EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.customer_id=c.id AND o.id LIKE 'SEED-V2-%'
    );

  GET DIAGNOSTICS linked_count = ROW_COUNT;
  IF linked_count <> 120 THEN
    RAISE EXCEPTION 'Expected to link 120 seed contacts, linked %; rolling back.', linked_count;
  END IF;

  UPDATE public.order_receipt_details r
  SET customer_email=c.email
  FROM public.orders o
  JOIN public.customers c ON c.id=o.customer_id
  WHERE r.order_id=o.id AND o.id LIKE 'SEED-V2-%';

  INSERT INTO public.olap_seed_log(table_name,row_id)
  SELECT 'users','SEED-V3:'||u.id::text
  FROM public.users u
  JOIN public.customers c ON c.user_id=u.id
  WHERE c.address_details->>'synthetic_history_only_account'='true'
    AND NOT EXISTS (
      SELECT 1 FROM public.olap_seed_log l
      WHERE l.table_name='users' AND l.row_id='SEED-V3:'||u.id::text
    );

  RAISE NOTICE 'Created 120 inactive, non-deliverable history-only customer accounts and linked their online order history.';
END
$register_seed_history$;

COMMIT;
