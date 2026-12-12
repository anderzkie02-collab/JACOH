-- Randomly split the seeded customer history into Registered and Walk-in records.
-- Keep email addresses non-deliverable via the reserved .test TLD. Do not use real Gmail inboxes.
-- Registered history rows remain inactive; walk-in rows have no user account.
-- All locations are broad barangay/city/province references in the Philippines.
BEGIN;

DO $refresh_history$
DECLARE
  customer_count integer;
  expected_receipts integer;
  updated_receipts integer;
  registered_count integer;
  walkin_count integer;
BEGIN
  IF EXISTS (
    SELECT 1 FROM public.olap_seed_log
    WHERE table_name='customer_history_refresh' AND row_id='SEED-V4:complete'
  ) THEN
    RAISE NOTICE 'Seeded customer history was already refreshed; no changes made.';
    RETURN;
  END IF;

  SELECT count(*) INTO customer_count
  FROM public.customers
  WHERE address_details->>'seed_batch'='JACOH-HISTORICAL-2023-2026-V2';
  IF customer_count <> 120 THEN
    RAISE EXCEPTION 'Expected 120 seeded customer contacts, found %; no changes made.', customer_count;
  END IF;

  CREATE TEMP TABLE _jacoh_ph_locations ON COMMIT DROP AS
  SELECT * FROM (VALUES
    (1,'Ermita','Manila','Metro Manila'),
    (2,'Commonwealth','Quezon City','Metro Manila'),
    (3,'Poblacion','Makati City','Metro Manila'),
    (4,'Kapasigan','Pasig City','Metro Manila'),
    (5,'Pinagsama','Taguig City','Metro Manila'),
    (6,'San Roque','Antipolo City','Rizal'),
    (7,'Balibago','Angeles City','Pampanga'),
    (8,'Bakakeng Central','Baguio City','Benguet'),
    (9,'Poblacion Oeste','Dagupan City','Pangasinan'),
    (10,'Triangulo','Naga City','Camarines Sur'),
    (11,'Old Albay','Legazpi City','Albay'),
    (12,'Lahug','Cebu City','Cebu'),
    (13,'Banilad','Mandaue City','Cebu'),
    (14,'Pusok','Lapu-Lapu City','Cebu'),
    (15,'Jaro','Iloilo City','Iloilo'),
    (16,'Mandalagan','Bacolod City','Negros Occidental'),
    (17,'Piapi','Dumaguete City','Negros Oriental'),
    (18,'54-A','Tacloban City','Leyte'),
    (19,'Cogon','Ormoc City','Leyte'),
    (20,'Carmen','Cagayan de Oro City','Misamis Oriental'),
    (21,'Matina','Davao City','Davao del Sur'),
    (22,'Lagao','General Santos City','South Cotabato'),
    (23,'Tetuan','Zamboanga City','Zamboanga del Sur'),
    (24,'San Pedro','Puerto Princesa City','Palawan'),
    (25,'Libertad','Butuan City','Agusan del Norte'),
    (26,'Magugpo East','Tagum City','Davao del Norte'),
    (27,'Catbangen','San Fernando City','La Union'),
    (28,'Real','Calamba City','Laguna'),
    (29,'San Roque','Tarlac City','Tarlac'),
    (30,'East Bajac-Bajac','Olongapo City','Zambales')
  ) AS places(location_id,barangay,city,province);

  CREATE TEMP TABLE _jacoh_customer_assignments ON COMMIT DROP AS
  WITH ranked AS (
    SELECT c.id,c.user_id AS old_user_id,c.full_name,
           row_number() OVER (ORDER BY random()) AS customer_rank,
           count(*) OVER () AS total
    FROM public.customers c
    WHERE c.address_details->>'seed_batch'='JACOH-HISTORICAL-2023-2026-V2'
  ),
  typed AS (
    SELECT *,CASE WHEN customer_rank <= total/2 THEN 'registered' ELSE 'walk_in' END AS customer_type
    FROM ranked
  ),
  group_ranked AS (
    SELECT *,row_number() OVER (PARTITION BY customer_type ORDER BY random()) AS group_rank
    FROM typed
  )
  SELECT g.id,g.old_user_id,g.full_name,g.customer_type,
         trim(BOTH '.' FROM regexp_replace(lower(g.full_name),'[^a-z0-9]+','.', 'g'))
           || '.' || lpad(g.id::text,5,'0') || '@gmail.com.test' AS new_email,
         CASE WHEN g.customer_type='registered' THEN 'Barangay '||p.barangay ELSE 'JACOH Apparel Store' END AS address,
         CASE WHEN g.customer_type='registered'
              THEN p.city||', '||p.province||', Philippines'
              ELSE 'Talisay City, Negros Occidental, Philippines' END AS city_display,
         CASE WHEN g.customer_type='registered' THEN p.province ELSE 'Negros Occidental' END AS province,
         CASE WHEN g.customer_type='registered' THEN p.city ELSE 'Talisay City' END AS city
  FROM group_ranked g
  LEFT JOIN _jacoh_ph_locations p
    ON g.customer_type='registered'
   AND p.location_id=(((g.group_rank-1)::int % 30)+1);

  SELECT count(*) FILTER(WHERE customer_type='registered'),
         count(*) FILTER(WHERE customer_type='walk_in')
    INTO registered_count,walkin_count
  FROM _jacoh_customer_assignments;
  IF registered_count<>60 OR walkin_count<>60 THEN
    RAISE EXCEPTION 'Expected a 60/60 split, got % Registered and % Walk-in.',registered_count,walkin_count;
  END IF;

  IF EXISTS (
    SELECT 1 FROM _jacoh_customer_assignments a
    JOIN public.users u ON lower(u.email)=lower(a.new_email)
    WHERE u.id IS DISTINCT FROM a.old_user_id
  ) THEN
    RAISE EXCEPTION 'A generated history address already belongs to another user; no changes made.';
  END IF;

  -- If run immediately after the original seed script, create accounts for only
  -- the randomized Registered half. If prior history-only accounts exist, reuse them.
  INSERT INTO public.users(email,full_name,password_hash,account_type,active,created_at,updated_at)
  SELECT a.new_email,a.full_name,
         crypt(encode(gen_random_bytes(32),'hex'),gen_salt('bf',12)),
         'customer',0,coalesce(min(o.created_at),now()),coalesce(min(o.created_at),now())
  FROM _jacoh_customer_assignments a
  LEFT JOIN public.orders o ON o.customer_id=a.id AND o.id LIKE 'SEED-V2-%'
  WHERE a.customer_type='registered' AND a.old_user_id IS NULL
  GROUP BY a.id,a.new_email,a.full_name;

  UPDATE public.users u
  SET email=a.new_email,full_name=a.full_name,account_type='customer',active=0,updated_at=now()
  FROM _jacoh_customer_assignments a
  WHERE a.customer_type='registered' AND a.old_user_id=u.id;

  UPDATE public.customers c
  SET email=a.new_email,
      user_id=CASE WHEN a.customer_type='registered' THEN u.id ELSE NULL END,
      customer_type=a.customer_type,
      address=a.address,
      city=a.city_display,
      postal_code='',
      updated_at=now(),
      address_details=(coalesce(c.address_details,'{}'::jsonb)
        - 'seed_original_email' - 'synthetic_history_only_account')
        || jsonb_build_object(
          'country','Philippines',
          'province',a.province,
          'formattedStreet',a.address,
          'formattedCity',a.city_display,
          'history_only_record',true,
          'history_record_type',a.customer_type,
          'synthetic_history_only_account',(a.customer_type='registered')
        )
  FROM _jacoh_customer_assignments a
  LEFT JOIN public.users u ON u.email=a.new_email AND u.account_type='customer'
  WHERE c.id=a.id;

  IF (SELECT count(*) FROM public.customers c
      WHERE c.address_details->>'seed_batch'='JACOH-HISTORICAL-2023-2026-V2'
        AND c.customer_type='registered' AND c.user_id IS NOT NULL) <> 60 THEN
    RAISE EXCEPTION 'Not all 60 Registered history records linked to users; rolling back.';
  END IF;

  -- Remove accounts for contacts randomized into Walk-in; keep their customer
  -- and sales history as store-location contacts.
  DELETE FROM public.olap_seed_log l
  USING _jacoh_customer_assignments a
  WHERE a.customer_type='walk_in' AND a.old_user_id IS NOT NULL
    AND l.table_name='users' AND l.row_id='SEED-V3:'||a.old_user_id::text;

  DELETE FROM public.users u
  USING _jacoh_customer_assignments a
  WHERE a.customer_type='walk_in'
    AND a.old_user_id=u.id
    AND u.account_type='customer'
    AND NOT EXISTS (SELECT 1 FROM public.customers c WHERE c.user_id=u.id)
    AND NOT EXISTS (SELECT 1 FROM public.sessions s WHERE s.user_id=u.id)
    AND NOT EXISTS (SELECT 1 FROM public.customer_account_suspensions ca WHERE ca.user_id=u.id);

  INSERT INTO public.olap_seed_log(table_name,row_id)
  SELECT 'users','SEED-V3:'||u.id::text
  FROM public.users u
  JOIN public.customers c ON c.user_id=u.id
  WHERE c.address_details->>'seed_batch'='JACOH-HISTORICAL-2023-2026-V2'
    AND c.customer_type='registered'
    AND NOT EXISTS (
      SELECT 1 FROM public.olap_seed_log l
      WHERE l.table_name='users' AND l.row_id='SEED-V3:'||u.id::text
    );

  CREATE TEMP TABLE _jacoh_order_addresses ON COMMIT DROP AS
  WITH ranked_orders AS (
    SELECT o.id,row_number() OVER (ORDER BY random()) AS order_rank
    FROM public.orders o
    WHERE o.id LIKE 'SEED-V2-%'
  )
  SELECT r.id,
         'Barangay '||p.barangay AS delivery_address,
         p.city||', '||p.province||', Philippines' AS delivery_city
  FROM ranked_orders r
  JOIN _jacoh_ph_locations p
    ON p.location_id=(((r.order_rank-1)::int % 30)+1);

  SELECT count(*) INTO expected_receipts
  FROM public.order_receipt_details r
  JOIN public.orders o ON o.id=r.order_id
  WHERE o.id LIKE 'SEED-V2-%';

  UPDATE public.order_receipt_details r
  SET customer_name=c.full_name,
      customer_email=c.email,
      delivery_address=a.delivery_address,
      delivery_city=a.delivery_city,
      delivery_postal_code=''
  FROM public.orders o
  JOIN public.customers c ON c.id=o.customer_id
  JOIN _jacoh_order_addresses a ON a.id=o.id
  WHERE r.order_id=o.id AND o.id LIKE 'SEED-V2-%';

  GET DIAGNOSTICS updated_receipts = ROW_COUNT;
  IF updated_receipts<>expected_receipts THEN
    RAISE EXCEPTION 'Updated % of % seeded order receipts; rolling back.',updated_receipts,expected_receipts;
  END IF;

  INSERT INTO public.olap_seed_log(table_name,row_id)
  VALUES('customer_history_refresh','SEED-V4:complete');

  RAISE NOTICE 'Randomized 60 Registered and 60 Walk-in history records; updated addresses and non-deliverable emails.';
END
$refresh_history$;

COMMIT;
