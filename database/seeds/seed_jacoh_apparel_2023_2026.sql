-- Insert-only JACOH Apparel historical seed batch, 2023–2026.
-- Generated identities are synthetic, isolated from customer login, and traceable by SEED-V2 IDs/log rows.
-- No product, stock, settings, user, or existing transaction rows are updated or deleted.
DO $seed$
DECLARE
  plan record;
  first_names text[] := ARRAY[
    'Andrei','Mikaela','Joshua','Isabella','Lorenzo','Angela','Gabriel','Camille','Rafael','Sofia',
    'Nathaniel','Alyssa','Miguel','Bianca','Daniel','Clarisse','Paolo','Patricia','Ethan','Janelle',
    'Luis','Beatriz','Noah','Katrina','Marco','Andrea','Elijah','Danica','Adrian','Maeve',
    'Enzo','Nicole','Gabrielle','Liam','Samantha','Nathan','Rica','Paolo','Mara','Joaquin'
  ];
  last_names text[] := ARRAY[
    'Reyes','Santos','Cruz','Garcia','Mendoza','Bautista','Flores','Ramos','Aquino','Castillo',
    'Dela Cruz','Villanueva','Gonzales','Fernandez','Torres','Rivera','Lopez','Perez','Gomez','Diaz',
    'Navarro','Aguilar','Santiago','Domingo','Valdez','Mercado','Manalo','Pascual','Soriano','Delos Santos',
    'Lim','Tan','Chua','Ong','Uy','Co','Laurel','Robles','Abad','Salazar'
  ];
  owner_id bigint;
  owner_name text;
  customer_ids bigint[] := ARRAY[]::bigint[];
  customer_id bigint;
  customer_name text;
  customer_email text;
  first_name text;
  last_name text;
  i int;
  j int;
  year_target int;
  year_existing int;
  year_missing int;
  total_missing int := 0;
  walk_target int;
  online_target int;
  existing_complete int;
  target_complete int;
  online_complete int;
  online_index int;
  month_weights int[];
  total_weight int;
  roll int;
  month_num int;
  month_last int;
  day_num int;
  order_day date;
  stamp timestamptz;
  order_id text;
  line_count int;
  lines jsonb;
  line record;
  product record;
  subtotal int;
  quantity int;
  line_total int;
  delivery_fee int;
  order_status text;
  payment_method text;
  payment_status text;
  paid_stamp timestamptz;
  item_id bigint;
  fact_count int;
  inserted_key bigint;
  date_key int;
  date_cursor date;
  cust_index int;
  batch text := 'JACOH-HISTORICAL-2023-2026-V2';
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.store_settings
    WHERE id=1 AND settings->'profile'->>'businessName'='JACOH Apparel'
  ) THEN
    RAISE EXCEPTION 'The database is not configured for JACOH Apparel.';
  END IF;
  IF EXISTS (
    SELECT 1 FROM public.olap_seed_log
    WHERE row_id LIKE 'SEED-V2-%' OR row_id LIKE 'SEED-V2:%'
  ) THEN
    RAISE NOTICE 'JACOH V2 seed markers already exist; no duplicate rows inserted.';
    RETURN;
  END IF;
  IF EXISTS (
    SELECT 1 FROM public.orders
    WHERE (created_at AT TIME ZONE 'Asia/Manila')::date > DATE '2026-12-12'
  ) OR EXISTS (
    SELECT 1 FROM public.walk_in_sales
    WHERE (created_at AT TIME ZONE 'Asia/Manila')::date > DATE '2026-12-12'
  ) THEN
    RAISE EXCEPTION 'A transaction later than 2026-12-12 exists; review the baseline before seeding.';
  END IF;
  SELECT id,full_name INTO owner_id,owner_name
  FROM public.users
  WHERE account_type='owner' AND active=1
  ORDER BY id LIMIT 1;
  IF owner_id IS NULL THEN RAISE EXCEPTION 'No active Owner account exists.'; END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.products p
    JOIN public.product_variants v ON v.product_id=p.id
    WHERE p.active=1 AND v.active=1 AND v.stock>0
  ) THEN
    RAISE EXCEPTION 'No active stocked product variants are available.';
  END IF;

  -- Determine missing transaction counts without counting stale ledger entries.
  FOR plan IN SELECT * FROM (VALUES
    (2023,400,0.55::numeric),
    (2024,475,0.55::numeric),
    (2025,525,0.55::numeric),
    (2026,600,0.52::numeric)
  ) AS settings(year_num, target_count, walkin_share)
  LOOP
    SELECT count(*) INTO year_existing
    FROM (
      SELECT 1 FROM public.orders
      WHERE extract(year FROM created_at AT TIME ZONE 'Asia/Manila')=plan.year_num
      UNION ALL
      SELECT 1 FROM public.walk_in_sales
      WHERE extract(year FROM created_at AT TIME ZONE 'Asia/Manila')=plan.year_num
    ) existing_rows;
    total_missing := total_missing + greatest(0,plan.target_count-year_existing);
  END LOOP;
  IF total_missing=0 THEN
    RAISE NOTICE 'All requested yearly totals already exist; no transactions inserted.';
    RETURN;
  END IF;

  PERFORM setval('public.customers_id_seq',
    greatest(coalesce((SELECT max(id) FROM public.customers),1),
      coalesce((SELECT max(row_id::bigint) FROM public.olap_seed_log WHERE table_name='customers' AND row_id ~ '^[0-9]+ otherwise create fictional, non-login contacts.
  SELECT array_agg(id ORDER BY id) INTO customer_ids
  FROM public.customers
  WHERE email LIKE 'seed-jacoh-v2-%@example.invalid';
  IF coalesce(cardinality(customer_ids),0)<120 THEN
    FOR i IN 1..120 LOOP
      first_name := first_names[((i-1) % array_length(first_names,1))+1];
      last_name := last_names[((i*17-1) % array_length(last_names,1))+1];
      customer_name := first_name || ' ' || last_name;
      customer_email := 'seed-jacoh-v2-' || lpad(i::text,3,'0') || '@example.invalid';
      IF NOT EXISTS (SELECT 1 FROM public.customers WHERE email=customer_email) THEN
        INSERT INTO public.customers(
          user_id,email,full_name,phone,address,city,postal_code,created_at,updated_at,address_details,customer_type
        ) VALUES (
          NULL,customer_email,customer_name,'','Talisay City, Negros Occidental','Talisay City','6045',
          '2023-01-01 09:00:00+08'::timestamptz,'2023-01-01 09:00:00+08'::timestamptz,
          jsonb_build_object('seed_batch',batch,'synthetic',true),'walk_in'
        ) RETURNING id INTO customer_id;
        INSERT INTO public.olap_seed_log(table_name,row_id)
        VALUES('customers','SEED-V2:'||customer_id::text);
      END IF;
    END LOOP;
    SELECT array_agg(id ORDER BY id) INTO customer_ids
    FROM public.customers
    WHERE email LIKE 'seed-jacoh-v2-%@example.invalid';
  END IF;
  IF coalesce(cardinality(customer_ids),0)=0 THEN
    RAISE EXCEPTION 'No synthetic customer records are available for seed transactions.';
  END IF;

  -- Keep generated serial keys above old ledger values; do not touch any table rows.
  PERFORM setval('public.customers_id_seq',
    greatest(coalesce((SELECT max(id) FROM public.customers),1),
      coalesce((SELECT max(row_id::bigint) FROM public.olap_seed_log WHERE table_name='customers' AND row_id ~ '^[0-9]+$'),1),
      (SELECT last_value FROM public.customers_id_seq)),true);
  PERFORM setval('public.order_items_id_seq',
    greatest(coalesce((SELECT max(id) FROM public.order_items),1),
      coalesce((SELECT max(row_id::bigint) FROM public.olap_seed_log WHERE table_name='order_items' AND row_id ~ '^[0-9]+$'),1),
      (SELECT last_value FROM public.order_items_id_seq)),true);
  PERFORM setval('public.walk_in_sale_items_id_seq',
    greatest(coalesce((SELECT max(id) FROM public.walk_in_sale_items),1),
      coalesce((SELECT max(row_id::bigint) FROM public.olap_seed_log WHERE table_name='walk_in_sale_items' AND row_id ~ '^[0-9]+$'),1),
      (SELECT last_value FROM public.walk_in_sale_items_id_seq)),true);

  -- Add all calendar dates in scope, leaving any existing dimension row untouched.
  date_cursor := DATE '2023-01-01';
  WHILE date_cursor <= DATE '2026-12-12' LOOP
    date_key := to_char(date_cursor,'YYYYMMDD')::int;
    INSERT INTO public.olap_dim_date(
      date_key,calendar_date,calendar_year,calendar_quarter,month_number,month_name,
      day_number,weekday_number,weekday_name
    ) VALUES (
      date_key,date_cursor,extract(year FROM date_cursor)::smallint,extract(quarter FROM date_cursor)::smallint,
      extract(month FROM date_cursor)::smallint,trim(to_char(date_cursor,'FMMonth')),
      extract(day FROM date_cursor)::smallint,extract(dow FROM date_cursor)::smallint+1,
      trim(to_char(date_cursor,'FMDay'))
    ) ON CONFLICT (calendar_date) DO NOTHING
    RETURNING date_key INTO inserted_key;
    IF inserted_key IS NOT NULL THEN
      INSERT INTO public.olap_seed_log(table_name,row_id)
      VALUES('olap_dim_date','SEED-V2:'||inserted_key::text);
    END IF;
    inserted_key := NULL;
    date_cursor := date_cursor + 1;
  END LOOP;

  -- Add missing product/seller dimensions only; current dimension values remain untouched.
  FOR product IN
    SELECT p.id,p.name,p.category,p.price,p.active
    FROM public.products p
    WHERE NOT EXISTS(SELECT 1 FROM public.olap_dim_product d WHERE d.source_product_id=p.id)
    ORDER BY p.id
  LOOP
    INSERT INTO public.olap_dim_product(source_product_id,product_name,category,current_price,active)
    VALUES(product.id,product.name,product.category,product.price,product.active)
    ON CONFLICT (source_product_id) DO NOTHING
    RETURNING product_key INTO inserted_key;
    IF inserted_key IS NOT NULL THEN
      INSERT INTO public.olap_seed_log(table_name,row_id)
      VALUES('olap_dim_product','SEED-V2:'||inserted_key::text);
    END IF;
    inserted_key := NULL;
  END LOOP;

  FOR product IN
    SELECT u.id,u.full_name,u.account_type,u.active
    FROM public.users u
    WHERE u.account_type IN ('owner','seller')
      AND NOT EXISTS(SELECT 1 FROM public.olap_dim_seller d WHERE d.source_seller_id=u.id)
    ORDER BY u.id
  LOOP
    INSERT INTO public.olap_dim_seller(source_seller_id,seller_name,account_type,active)
    VALUES(product.id,product.full_name,product.account_type,product.active)
    ON CONFLICT (source_seller_id) DO NOTHING
    RETURNING seller_key INTO inserted_key;
    IF inserted_key IS NOT NULL THEN
      INSERT INTO public.olap_seed_log(table_name,row_id)
      VALUES('olap_dim_seller','SEED-V2:'||inserted_key::text);
    END IF;
    inserted_key := NULL;
  END LOOP;

  PERFORM setseed(0.261212);
  FOR plan IN SELECT * FROM (VALUES
    (2023,400,0.55::numeric),
    (2024,475,0.55::numeric),
    (2025,525,0.55::numeric),
    (2026,600,0.52::numeric)
  ) AS settings(year_num,target_count,walkin_share)
  LOOP
    SELECT count(*) INTO year_existing
    FROM (
      SELECT 1 FROM public.orders
      WHERE extract(year FROM created_at AT TIME ZONE 'Asia/Manila')=plan.year_num
      UNION ALL
      SELECT 1 FROM public.walk_in_sales
      WHERE extract(year FROM created_at AT TIME ZONE 'Asia/Manila')=plan.year_num
    ) existing_rows;
    year_missing := greatest(0,plan.target_count-year_existing);
    IF year_missing=0 THEN CONTINUE; END IF;

    walk_target := round(year_missing*plan.walkin_share)::int;
    online_target := year_missing-walk_target;
    SELECT
      (SELECT count(*) FROM public.walk_in_sales
        WHERE extract(year FROM created_at AT TIME ZONE 'Asia/Manila')=plan.year_num)
      + (SELECT count(*) FROM public.orders
        WHERE extract(year FROM created_at AT TIME ZONE 'Asia/Manila')=plan.year_num AND status='completed')
    INTO existing_complete;
    target_complete := round(plan.target_count*0.85)::int;
    online_complete := least(online_target,greatest(0,target_complete-existing_complete-walk_target));
    online_index := 0;

    FOR i IN 1..year_missing LOOP
      cust_index := 1+floor(random()*cardinality(customer_ids))::int;
      customer_id := customer_ids[cust_index];
      SELECT full_name,email INTO customer_name,customer_email
      FROM public.customers WHERE id=customer_id;

      IF plan.year_num=2026 THEN
        month_weights := ARRAY[7,7,8,8,8,8,8,8,8,8,11,4];
      ELSE
        month_weights := ARRAY[7,7,8,8,8,8,8,8,8,8,11,11];
      END IF;
      SELECT sum(w)::int INTO total_weight FROM unnest(month_weights) w;
      roll := 1+floor(random()*total_weight)::int;
      month_num := 1;
      WHILE roll>month_weights[month_num] LOOP
        roll := roll-month_weights[month_num];
        month_num := month_num+1;
      END LOOP;
      month_last := extract(day FROM (make_date(plan.year_num,month_num,1)+interval '1 month - 1 day'))::int;
      IF plan.year_num=2026 AND month_num=12 THEN month_last := least(month_last,12); END IF;
      day_num := 1+floor(random()*month_last)::int;
      order_day := make_date(plan.year_num,month_num,day_num);
      IF random()<0.28 THEN
        order_day := make_date(plan.year_num,month_num,
          CASE WHEN random()<0.5 AND month_last>=15 THEN 15 ELSE month_last END);
      ELSIF random()<0.22 THEN
        day_num := 1+((6-extract(dow FROM make_date(plan.year_num,month_num,1))::int+7)%7)
          +7*floor(random()*4)::int;
        IF day_num>month_last THEN day_num:=day_num-7; END IF;
        IF day_num<1 THEN day_num:=month_last; END IF;
        order_day := make_date(plan.year_num,month_num,day_num);
      END IF;
      stamp := ((order_day+time '10:00')+random()*interval '12 hours') AT TIME ZONE 'Asia/Manila';

      lines := '[]'::jsonb;
      subtotal := 0;
      line_count := 1+floor(random()*3)::int;
      FOR j IN 1..line_count LOOP
        SELECT p.id AS product_id,p.seller_id,p.name AS item_name,p.price,p.cost_price,
          v.id AS variant_id,v.sku,v.size AS selected_size,v.color AS selected_color
        INTO product
        FROM public.products p
        JOIN public.product_variants v ON v.product_id=p.id
        WHERE p.active=1 AND v.active=1 AND v.stock>0
        ORDER BY random() LIMIT 1;
        IF product.product_id IS NULL THEN RAISE EXCEPTION 'A product variant disappeared while seeding.'; END IF;
        quantity := 1+floor(random()*2)::int;
        line_total := product.price*quantity;
        subtotal := subtotal+line_total;
        lines := lines || jsonb_build_array(jsonb_build_object(
          'product_id',product.product_id,'seller_id',product.seller_id,'variant_id',product.variant_id,
          'sku',product.sku,'item_name',product.item_name,'selected_size',product.selected_size,
          'selected_color',product.selected_color,'unit_price',product.price,'cost_price',product.cost_price,
          'quantity',quantity
        ));
      END LOOP;

      IF i<=walk_target THEN
        order_id := 'SEED-V2-'||plan.year_num::text||'-W-'||lpad(i::text,5,'0');
        payment_method := (ARRAY['cash','gcash','maya'])[1+floor(random()*3)::int];
        INSERT INTO public.walk_in_sales(
          id,customer_id,customer_name,recorded_by,recorded_by_name,subtotal,discount,total,
          payment_method,notes,created_at
        ) VALUES(
          order_id,customer_id,customer_name,owner_id,owner_name,subtotal,0,subtotal,
          payment_method,'SEED-Historical walk-in sale',stamp
        );
        INSERT INTO public.olap_seed_log(table_name,row_id) VALUES('walk_in_sales',order_id);
        FOR line IN
          SELECT * FROM jsonb_to_recordset(lines) AS x(
            product_id text,seller_id bigint,variant_id text,sku text,item_name text,
            selected_size text,selected_color text,unit_price integer,cost_price numeric,quantity integer
          )
        LOOP
          INSERT INTO public.walk_in_sale_items(
            sale_id,product_id,variant_id,sku,item_name,selected_size,selected_color,
            unit_price,cost_price,quantity,line_total,created_at
          ) VALUES(
            order_id,line.product_id,line.variant_id,line.sku,line.item_name,line.selected_size,
            line.selected_color,line.unit_price,line.cost_price,line.quantity,line.unit_price*line.quantity,stamp
          ) RETURNING id INTO item_id;
          INSERT INTO public.olap_seed_log(table_name,row_id)
          VALUES('walk_in_sale_items','SEED-V2:'||item_id::text);
        END LOOP;
      ELSE
        online_index := online_index+1;
        order_id := 'SEED-V2-'||plan.year_num::text||'-O-'||lpad(i::text,5,'0');
        IF online_index<=online_complete THEN order_status:='completed'; ELSE order_status:='cancelled'; END IF;
        IF order_status='completed' AND random()<0.5 THEN
          payment_method:='paymongo'; payment_status:='paid'; paid_stamp:=stamp+interval '2 hours';
        ELSIF order_status='cancelled' AND random()<0.5 THEN
          payment_method:='paymongo'; payment_status:='expired'; paid_stamp:=NULL;
        ELSE
          payment_method:='cash_on_delivery'; payment_status:='due_on_delivery'; paid_stamp:=NULL;
        END IF;
        delivery_fee := CASE WHEN subtotal>=3500 THEN 0 ELSE 120 END;
        INSERT INTO public.orders(
          id,customer_id,status,payment_method,payment_status,paid_at,subtotal,delivery_fee,total,
          client_reference,delivery_notes,created_at,updated_at,logistics_provider,tracking_number,courier_name
        ) VALUES(
          order_id,customer_id,order_status,payment_method,payment_status,paid_stamp,subtotal,
          delivery_fee,subtotal+delivery_fee,
          'SEED-V2-REF-'||plan.year_num::text||'-'||lpad(i::text,5,'0'),
          'SEED-Historical online order',stamp,stamp,'LBC Express',
          CASE WHEN order_status='completed' THEN 'SEED-V2-TRK-'||plan.year_num::text||'-'||lpad(i::text,5,'0') ELSE '' END,
          'LBC Express'
        );
        INSERT INTO public.olap_seed_log(table_name,row_id) VALUES('orders',order_id);
        INSERT INTO public.order_receipt_details(
          order_id,customer_name,customer_email,customer_phone,delivery_address,delivery_city,delivery_postal_code,created_at
        ) VALUES(
          order_id,customer_name,customer_email,'','Talisay City, Negros Occidental',
          'Talisay City','6045',stamp
        );
        INSERT INTO public.olap_seed_log(table_name,row_id) VALUES('order_receipt_details',order_id);
        FOR line IN
          SELECT * FROM jsonb_to_recordset(lines) AS x(
            product_id text,seller_id bigint,variant_id text,sku text,item_name text,
            selected_size text,selected_color text,unit_price integer,cost_price numeric,quantity integer
          )
        LOOP
          INSERT INTO public.order_items(
            order_id,product_id,seller_id,sku,item_name,unit_price,quantity,selected_size,selected_color,variant_id
          ) VALUES(
            order_id,line.product_id,line.seller_id,line.sku,line.item_name,line.unit_price,
            line.quantity,line.selected_size,line.selected_color,line.variant_id
          ) RETURNING id INTO item_id;
          INSERT INTO public.olap_seed_log(table_name,row_id)
          VALUES('order_items','SEED-V2:'||item_id::text);

          IF payment_status IN ('paid','due_on_delivery') THEN
            INSERT INTO public.olap_fact_sales(
              order_item_id,order_id,date_key,product_key,seller_key,order_status,payment_method,
              ordered_at,quantity,unit_price,line_value,source_updated_at
            )
            SELECT item_id,order_id,to_char(order_day,'YYYYMMDD')::int,pd.product_key,sd.seller_key,
              order_status,payment_method,stamp,line.quantity,line.unit_price,
              line.unit_price*line.quantity,stamp
            FROM public.olap_dim_product pd
            JOIN public.products p ON p.id=pd.source_product_id
            JOIN public.olap_dim_seller sd ON sd.source_seller_id=line.seller_id
            WHERE pd.source_product_id=line.product_id
            ON CONFLICT (order_item_id) DO NOTHING
            RETURNING order_item_id INTO item_id;
            IF item_id IS NOT NULL THEN
              INSERT INTO public.olap_seed_log(table_name,row_id)
              VALUES('olap_fact_sales','SEED-V2:'||item_id::text);
            END IF;
          END IF;
        END LOOP;
      END IF;
    END LOOP;
  END LOOP;
  RAISE NOTICE 'Seeded only missing transaction counts; batch %. Inventory and existing rows were untouched.',batch;
END $seed$;),1),
      (SELECT last_value FROM public.customers_id_seq)),true);

  PERFORM setval('public.customers_id_seq',
    greatest(coalesce((SELECT max(id) FROM public.customers),1),
      coalesce((SELECT max(row_id::bigint) FROM public.olap_seed_log WHERE table_name='customers' AND row_id ~ '^[0-9]+ otherwise create fictional, non-login contacts.
  SELECT array_agg(id ORDER BY id) INTO customer_ids
  FROM public.customers
  WHERE email LIKE 'seed-jacoh-v2-%@example.invalid';
  IF coalesce(cardinality(customer_ids),0)<120 THEN
    FOR i IN 1..120 LOOP
      first_name := first_names[((i-1) % array_length(first_names,1))+1];
      last_name := last_names[((i*17-1) % array_length(last_names,1))+1];
      customer_name := first_name || ' ' || last_name;
      customer_email := 'seed-jacoh-v2-' || lpad(i::text,3,'0') || '@example.invalid';
      IF NOT EXISTS (SELECT 1 FROM public.customers WHERE email=customer_email) THEN
        INSERT INTO public.customers(
          user_id,email,full_name,phone,address,city,postal_code,created_at,updated_at,address_details,customer_type
        ) VALUES (
          NULL,customer_email,customer_name,'','Talisay City, Negros Occidental','Talisay City','6045',
          '2023-01-01 09:00:00+08'::timestamptz,'2023-01-01 09:00:00+08'::timestamptz,
          jsonb_build_object('seed_batch',batch,'synthetic',true),'walk_in'
        ) RETURNING id INTO customer_id;
        INSERT INTO public.olap_seed_log(table_name,row_id)
        VALUES('customers','SEED-V2:'||customer_id::text);
      END IF;
    END LOOP;
    SELECT array_agg(id ORDER BY id) INTO customer_ids
    FROM public.customers
    WHERE email LIKE 'seed-jacoh-v2-%@example.invalid';
  END IF;
  IF coalesce(cardinality(customer_ids),0)=0 THEN
    RAISE EXCEPTION 'No synthetic customer records are available for seed transactions.';
  END IF;

  -- Keep generated serial keys above old ledger values; do not touch any table rows.
  PERFORM setval('public.customers_id_seq',
    greatest(coalesce((SELECT max(id) FROM public.customers),1),
      coalesce((SELECT max(row_id::bigint) FROM public.olap_seed_log WHERE table_name='customers' AND row_id ~ '^[0-9]+$'),1),
      (SELECT last_value FROM public.customers_id_seq)),true);
  PERFORM setval('public.order_items_id_seq',
    greatest(coalesce((SELECT max(id) FROM public.order_items),1),
      coalesce((SELECT max(row_id::bigint) FROM public.olap_seed_log WHERE table_name='order_items' AND row_id ~ '^[0-9]+$'),1),
      (SELECT last_value FROM public.order_items_id_seq)),true);
  PERFORM setval('public.walk_in_sale_items_id_seq',
    greatest(coalesce((SELECT max(id) FROM public.walk_in_sale_items),1),
      coalesce((SELECT max(row_id::bigint) FROM public.olap_seed_log WHERE table_name='walk_in_sale_items' AND row_id ~ '^[0-9]+$'),1),
      (SELECT last_value FROM public.walk_in_sale_items_id_seq)),true);

  -- Add all calendar dates in scope, leaving any existing dimension row untouched.
  date_cursor := DATE '2023-01-01';
  WHILE date_cursor <= DATE '2026-12-12' LOOP
    date_key := to_char(date_cursor,'YYYYMMDD')::int;
    INSERT INTO public.olap_dim_date(
      date_key,calendar_date,calendar_year,calendar_quarter,month_number,month_name,
      day_number,weekday_number,weekday_name
    ) VALUES (
      date_key,date_cursor,extract(year FROM date_cursor)::smallint,extract(quarter FROM date_cursor)::smallint,
      extract(month FROM date_cursor)::smallint,trim(to_char(date_cursor,'FMMonth')),
      extract(day FROM date_cursor)::smallint,extract(dow FROM date_cursor)::smallint+1,
      trim(to_char(date_cursor,'FMDay'))
    ) ON CONFLICT (calendar_date) DO NOTHING
    RETURNING date_key INTO inserted_key;
    IF inserted_key IS NOT NULL THEN
      INSERT INTO public.olap_seed_log(table_name,row_id)
      VALUES('olap_dim_date','SEED-V2:'||inserted_key::text);
    END IF;
    inserted_key := NULL;
    date_cursor := date_cursor + 1;
  END LOOP;

  -- Add missing product/seller dimensions only; current dimension values remain untouched.
  FOR product IN
    SELECT p.id,p.name,p.category,p.price,p.active
    FROM public.products p
    WHERE NOT EXISTS(SELECT 1 FROM public.olap_dim_product d WHERE d.source_product_id=p.id)
    ORDER BY p.id
  LOOP
    INSERT INTO public.olap_dim_product(source_product_id,product_name,category,current_price,active)
    VALUES(product.id,product.name,product.category,product.price,product.active)
    ON CONFLICT (source_product_id) DO NOTHING
    RETURNING product_key INTO inserted_key;
    IF inserted_key IS NOT NULL THEN
      INSERT INTO public.olap_seed_log(table_name,row_id)
      VALUES('olap_dim_product','SEED-V2:'||inserted_key::text);
    END IF;
    inserted_key := NULL;
  END LOOP;

  FOR product IN
    SELECT u.id,u.full_name,u.account_type,u.active
    FROM public.users u
    WHERE u.account_type IN ('owner','seller')
      AND NOT EXISTS(SELECT 1 FROM public.olap_dim_seller d WHERE d.source_seller_id=u.id)
    ORDER BY u.id
  LOOP
    INSERT INTO public.olap_dim_seller(source_seller_id,seller_name,account_type,active)
    VALUES(product.id,product.full_name,product.account_type,product.active)
    ON CONFLICT (source_seller_id) DO NOTHING
    RETURNING seller_key INTO inserted_key;
    IF inserted_key IS NOT NULL THEN
      INSERT INTO public.olap_seed_log(table_name,row_id)
      VALUES('olap_dim_seller','SEED-V2:'||inserted_key::text);
    END IF;
    inserted_key := NULL;
  END LOOP;

  PERFORM setseed(0.261212);
  FOR plan IN SELECT * FROM (VALUES
    (2023,400,0.55::numeric),
    (2024,475,0.55::numeric),
    (2025,525,0.55::numeric),
    (2026,600,0.52::numeric)
  ) AS settings(year_num,target_count,walkin_share)
  LOOP
    SELECT count(*) INTO year_existing
    FROM (
      SELECT 1 FROM public.orders
      WHERE extract(year FROM created_at AT TIME ZONE 'Asia/Manila')=plan.year_num
      UNION ALL
      SELECT 1 FROM public.walk_in_sales
      WHERE extract(year FROM created_at AT TIME ZONE 'Asia/Manila')=plan.year_num
    ) existing_rows;
    year_missing := greatest(0,plan.target_count-year_existing);
    IF year_missing=0 THEN CONTINUE; END IF;

    walk_target := round(year_missing*plan.walkin_share)::int;
    online_target := year_missing-walk_target;
    SELECT
      (SELECT count(*) FROM public.walk_in_sales
        WHERE extract(year FROM created_at AT TIME ZONE 'Asia/Manila')=plan.year_num)
      + (SELECT count(*) FROM public.orders
        WHERE extract(year FROM created_at AT TIME ZONE 'Asia/Manila')=plan.year_num AND status='completed')
    INTO existing_complete;
    target_complete := round(plan.target_count*0.85)::int;
    online_complete := least(online_target,greatest(0,target_complete-existing_complete-walk_target));
    online_index := 0;

    FOR i IN 1..year_missing LOOP
      cust_index := 1+floor(random()*cardinality(customer_ids))::int;
      customer_id := customer_ids[cust_index];
      SELECT full_name,email INTO customer_name,customer_email
      FROM public.customers WHERE id=customer_id;

      IF plan.year_num=2026 THEN
        month_weights := ARRAY[7,7,8,8,8,8,8,8,8,8,11,4];
      ELSE
        month_weights := ARRAY[7,7,8,8,8,8,8,8,8,8,11,11];
      END IF;
      SELECT sum(w)::int INTO total_weight FROM unnest(month_weights) w;
      roll := 1+floor(random()*total_weight)::int;
      month_num := 1;
      WHILE roll>month_weights[month_num] LOOP
        roll := roll-month_weights[month_num];
        month_num := month_num+1;
      END LOOP;
      month_last := extract(day FROM (make_date(plan.year_num,month_num,1)+interval '1 month - 1 day'))::int;
      IF plan.year_num=2026 AND month_num=12 THEN month_last := least(month_last,12); END IF;
      day_num := 1+floor(random()*month_last)::int;
      order_day := make_date(plan.year_num,month_num,day_num);
      IF random()<0.28 THEN
        order_day := make_date(plan.year_num,month_num,
          CASE WHEN random()<0.5 AND month_last>=15 THEN 15 ELSE month_last END);
      ELSIF random()<0.22 THEN
        day_num := 1+((6-extract(dow FROM make_date(plan.year_num,month_num,1))::int+7)%7)
          +7*floor(random()*4)::int;
        IF day_num>month_last THEN day_num:=day_num-7; END IF;
        IF day_num<1 THEN day_num:=month_last; END IF;
        order_day := make_date(plan.year_num,month_num,day_num);
      END IF;
      stamp := ((order_day+time '10:00')+random()*interval '12 hours') AT TIME ZONE 'Asia/Manila';

      lines := '[]'::jsonb;
      subtotal := 0;
      line_count := 1+floor(random()*3)::int;
      FOR j IN 1..line_count LOOP
        SELECT p.id AS product_id,p.seller_id,p.name AS item_name,p.price,p.cost_price,
          v.id AS variant_id,v.sku,v.size AS selected_size,v.color AS selected_color
        INTO product
        FROM public.products p
        JOIN public.product_variants v ON v.product_id=p.id
        WHERE p.active=1 AND v.active=1 AND v.stock>0
        ORDER BY random() LIMIT 1;
        IF product.product_id IS NULL THEN RAISE EXCEPTION 'A product variant disappeared while seeding.'; END IF;
        quantity := 1+floor(random()*2)::int;
        line_total := product.price*quantity;
        subtotal := subtotal+line_total;
        lines := lines || jsonb_build_array(jsonb_build_object(
          'product_id',product.product_id,'seller_id',product.seller_id,'variant_id',product.variant_id,
          'sku',product.sku,'item_name',product.item_name,'selected_size',product.selected_size,
          'selected_color',product.selected_color,'unit_price',product.price,'cost_price',product.cost_price,
          'quantity',quantity
        ));
      END LOOP;

      IF i<=walk_target THEN
        order_id := 'SEED-V2-'||plan.year_num::text||'-W-'||lpad(i::text,5,'0');
        payment_method := (ARRAY['cash','gcash','maya'])[1+floor(random()*3)::int];
        INSERT INTO public.walk_in_sales(
          id,customer_id,customer_name,recorded_by,recorded_by_name,subtotal,discount,total,
          payment_method,notes,created_at
        ) VALUES(
          order_id,customer_id,customer_name,owner_id,owner_name,subtotal,0,subtotal,
          payment_method,'SEED-Historical walk-in sale',stamp
        );
        INSERT INTO public.olap_seed_log(table_name,row_id) VALUES('walk_in_sales',order_id);
        FOR line IN
          SELECT * FROM jsonb_to_recordset(lines) AS x(
            product_id text,seller_id bigint,variant_id text,sku text,item_name text,
            selected_size text,selected_color text,unit_price integer,cost_price numeric,quantity integer
          )
        LOOP
          INSERT INTO public.walk_in_sale_items(
            sale_id,product_id,variant_id,sku,item_name,selected_size,selected_color,
            unit_price,cost_price,quantity,line_total,created_at
          ) VALUES(
            order_id,line.product_id,line.variant_id,line.sku,line.item_name,line.selected_size,
            line.selected_color,line.unit_price,line.cost_price,line.quantity,line.unit_price*line.quantity,stamp
          ) RETURNING id INTO item_id;
          INSERT INTO public.olap_seed_log(table_name,row_id)
          VALUES('walk_in_sale_items','SEED-V2:'||item_id::text);
        END LOOP;
      ELSE
        online_index := online_index+1;
        order_id := 'SEED-V2-'||plan.year_num::text||'-O-'||lpad(i::text,5,'0');
        IF online_index<=online_complete THEN order_status:='completed'; ELSE order_status:='cancelled'; END IF;
        IF order_status='completed' AND random()<0.5 THEN
          payment_method:='paymongo'; payment_status:='paid'; paid_stamp:=stamp+interval '2 hours';
        ELSIF order_status='cancelled' AND random()<0.5 THEN
          payment_method:='paymongo'; payment_status:='expired'; paid_stamp:=NULL;
        ELSE
          payment_method:='cash_on_delivery'; payment_status:='due_on_delivery'; paid_stamp:=NULL;
        END IF;
        delivery_fee := CASE WHEN subtotal>=3500 THEN 0 ELSE 120 END;
        INSERT INTO public.orders(
          id,customer_id,status,payment_method,payment_status,paid_at,subtotal,delivery_fee,total,
          client_reference,delivery_notes,created_at,updated_at,logistics_provider,tracking_number,courier_name
        ) VALUES(
          order_id,customer_id,order_status,payment_method,payment_status,paid_stamp,subtotal,
          delivery_fee,subtotal+delivery_fee,
          'SEED-V2-REF-'||plan.year_num::text||'-'||lpad(i::text,5,'0'),
          'SEED-Historical online order',stamp,stamp,'LBC Express',
          CASE WHEN order_status='completed' THEN 'SEED-V2-TRK-'||plan.year_num::text||'-'||lpad(i::text,5,'0') ELSE '' END,
          'LBC Express'
        );
        INSERT INTO public.olap_seed_log(table_name,row_id) VALUES('orders',order_id);
        INSERT INTO public.order_receipt_details(
          order_id,customer_name,customer_email,customer_phone,delivery_address,delivery_city,delivery_postal_code,created_at
        ) VALUES(
          order_id,customer_name,customer_email,'','Talisay City, Negros Occidental',
          'Talisay City','6045',stamp
        );
        INSERT INTO public.olap_seed_log(table_name,row_id) VALUES('order_receipt_details',order_id);
        FOR line IN
          SELECT * FROM jsonb_to_recordset(lines) AS x(
            product_id text,seller_id bigint,variant_id text,sku text,item_name text,
            selected_size text,selected_color text,unit_price integer,cost_price numeric,quantity integer
          )
        LOOP
          INSERT INTO public.order_items(
            order_id,product_id,seller_id,sku,item_name,unit_price,quantity,selected_size,selected_color,variant_id
          ) VALUES(
            order_id,line.product_id,line.seller_id,line.sku,line.item_name,line.unit_price,
            line.quantity,line.selected_size,line.selected_color,line.variant_id
          ) RETURNING id INTO item_id;
          INSERT INTO public.olap_seed_log(table_name,row_id)
          VALUES('order_items','SEED-V2:'||item_id::text);

          IF payment_status IN ('paid','due_on_delivery') THEN
            INSERT INTO public.olap_fact_sales(
              order_item_id,order_id,date_key,product_key,seller_key,order_status,payment_method,
              ordered_at,quantity,unit_price,line_value,source_updated_at
            )
            SELECT item_id,order_id,to_char(order_day,'YYYYMMDD')::int,pd.product_key,sd.seller_key,
              order_status,payment_method,stamp,line.quantity,line.unit_price,
              line.unit_price*line.quantity,stamp
            FROM public.olap_dim_product pd
            JOIN public.products p ON p.id=pd.source_product_id
            JOIN public.olap_dim_seller sd ON sd.source_seller_id=line.seller_id
            WHERE pd.source_product_id=line.product_id
            ON CONFLICT (order_item_id) DO NOTHING
            RETURNING order_item_id INTO item_id;
            IF item_id IS NOT NULL THEN
              INSERT INTO public.olap_seed_log(table_name,row_id)
              VALUES('olap_fact_sales','SEED-V2:'||item_id::text);
            END IF;
          END IF;
        END LOOP;
      END IF;
    END LOOP;
  END LOOP;
  RAISE NOTICE 'Seeded only missing transaction counts; batch %. Inventory and existing rows were untouched.',batch;
END $seed$;),1),
      (SELECT last_value FROM public.customers_id_seq)),true);

  -- Reuse this batch's customers if present; otherwise create fictional, non-login contacts.
  SELECT array_agg(id ORDER BY id) INTO customer_ids
  FROM public.customers
  WHERE email LIKE 'seed-jacoh-v2-%@example.invalid';
  IF coalesce(cardinality(customer_ids),0)<120 THEN
    FOR i IN 1..120 LOOP
      first_name := first_names[((i-1) % array_length(first_names,1))+1];
      last_name := last_names[((i*17-1) % array_length(last_names,1))+1];
      customer_name := first_name || ' ' || last_name;
      customer_email := 'seed-jacoh-v2-' || lpad(i::text,3,'0') || '@example.invalid';
      IF NOT EXISTS (SELECT 1 FROM public.customers WHERE email=customer_email) THEN
        INSERT INTO public.customers(
          user_id,email,full_name,phone,address,city,postal_code,created_at,updated_at,address_details,customer_type
        ) VALUES (
          NULL,customer_email,customer_name,'','Talisay City, Negros Occidental','Talisay City','6045',
          '2023-01-01 09:00:00+08'::timestamptz,'2023-01-01 09:00:00+08'::timestamptz,
          jsonb_build_object('seed_batch',batch,'synthetic',true),'walk_in'
        ) RETURNING id INTO customer_id;
        INSERT INTO public.olap_seed_log(table_name,row_id)
        VALUES('customers','SEED-V2:'||customer_id::text);
      END IF;
    END LOOP;
    SELECT array_agg(id ORDER BY id) INTO customer_ids
    FROM public.customers
    WHERE email LIKE 'seed-jacoh-v2-%@example.invalid';
  END IF;
  IF coalesce(cardinality(customer_ids),0)=0 THEN
    RAISE EXCEPTION 'No synthetic customer records are available for seed transactions.';
  END IF;

  -- Keep generated serial keys above old ledger values; do not touch any table rows.
  PERFORM setval('public.customers_id_seq',
    greatest(coalesce((SELECT max(id) FROM public.customers),1),
      coalesce((SELECT max(row_id::bigint) FROM public.olap_seed_log WHERE table_name='customers' AND row_id ~ '^[0-9]+$'),1),
      (SELECT last_value FROM public.customers_id_seq)),true);
  PERFORM setval('public.order_items_id_seq',
    greatest(coalesce((SELECT max(id) FROM public.order_items),1),
      coalesce((SELECT max(row_id::bigint) FROM public.olap_seed_log WHERE table_name='order_items' AND row_id ~ '^[0-9]+$'),1),
      (SELECT last_value FROM public.order_items_id_seq)),true);
  PERFORM setval('public.walk_in_sale_items_id_seq',
    greatest(coalesce((SELECT max(id) FROM public.walk_in_sale_items),1),
      coalesce((SELECT max(row_id::bigint) FROM public.olap_seed_log WHERE table_name='walk_in_sale_items' AND row_id ~ '^[0-9]+$'),1),
      (SELECT last_value FROM public.walk_in_sale_items_id_seq)),true);

  -- Add all calendar dates in scope, leaving any existing dimension row untouched.
  date_cursor := DATE '2023-01-01';
  WHILE date_cursor <= DATE '2026-12-12' LOOP
    date_key := to_char(date_cursor,'YYYYMMDD')::int;
    INSERT INTO public.olap_dim_date(
      date_key,calendar_date,calendar_year,calendar_quarter,month_number,month_name,
      day_number,weekday_number,weekday_name
    ) VALUES (
      date_key,date_cursor,extract(year FROM date_cursor)::smallint,extract(quarter FROM date_cursor)::smallint,
      extract(month FROM date_cursor)::smallint,trim(to_char(date_cursor,'FMMonth')),
      extract(day FROM date_cursor)::smallint,extract(dow FROM date_cursor)::smallint+1,
      trim(to_char(date_cursor,'FMDay'))
    ) ON CONFLICT (calendar_date) DO NOTHING
    RETURNING date_key INTO inserted_key;
    IF inserted_key IS NOT NULL THEN
      INSERT INTO public.olap_seed_log(table_name,row_id)
      VALUES('olap_dim_date','SEED-V2:'||inserted_key::text);
    END IF;
    inserted_key := NULL;
    date_cursor := date_cursor + 1;
  END LOOP;

  -- Add missing product/seller dimensions only; current dimension values remain untouched.
  FOR product IN
    SELECT p.id,p.name,p.category,p.price,p.active
    FROM public.products p
    WHERE NOT EXISTS(SELECT 1 FROM public.olap_dim_product d WHERE d.source_product_id=p.id)
    ORDER BY p.id
  LOOP
    INSERT INTO public.olap_dim_product(source_product_id,product_name,category,current_price,active)
    VALUES(product.id,product.name,product.category,product.price,product.active)
    ON CONFLICT (source_product_id) DO NOTHING
    RETURNING product_key INTO inserted_key;
    IF inserted_key IS NOT NULL THEN
      INSERT INTO public.olap_seed_log(table_name,row_id)
      VALUES('olap_dim_product','SEED-V2:'||inserted_key::text);
    END IF;
    inserted_key := NULL;
  END LOOP;

  FOR product IN
    SELECT u.id,u.full_name,u.account_type,u.active
    FROM public.users u
    WHERE u.account_type IN ('owner','seller')
      AND NOT EXISTS(SELECT 1 FROM public.olap_dim_seller d WHERE d.source_seller_id=u.id)
    ORDER BY u.id
  LOOP
    INSERT INTO public.olap_dim_seller(source_seller_id,seller_name,account_type,active)
    VALUES(product.id,product.full_name,product.account_type,product.active)
    ON CONFLICT (source_seller_id) DO NOTHING
    RETURNING seller_key INTO inserted_key;
    IF inserted_key IS NOT NULL THEN
      INSERT INTO public.olap_seed_log(table_name,row_id)
      VALUES('olap_dim_seller','SEED-V2:'||inserted_key::text);
    END IF;
    inserted_key := NULL;
  END LOOP;

  PERFORM setseed(0.261212);
  FOR plan IN SELECT * FROM (VALUES
    (2023,400,0.55::numeric),
    (2024,475,0.55::numeric),
    (2025,525,0.55::numeric),
    (2026,600,0.52::numeric)
  ) AS settings(year_num,target_count,walkin_share)
  LOOP
    SELECT count(*) INTO year_existing
    FROM (
      SELECT 1 FROM public.orders
      WHERE extract(year FROM created_at AT TIME ZONE 'Asia/Manila')=plan.year_num
      UNION ALL
      SELECT 1 FROM public.walk_in_sales
      WHERE extract(year FROM created_at AT TIME ZONE 'Asia/Manila')=plan.year_num
    ) existing_rows;
    year_missing := greatest(0,plan.target_count-year_existing);
    IF year_missing=0 THEN CONTINUE; END IF;

    walk_target := round(year_missing*plan.walkin_share)::int;
    online_target := year_missing-walk_target;
    SELECT
      (SELECT count(*) FROM public.walk_in_sales
        WHERE extract(year FROM created_at AT TIME ZONE 'Asia/Manila')=plan.year_num)
      + (SELECT count(*) FROM public.orders
        WHERE extract(year FROM created_at AT TIME ZONE 'Asia/Manila')=plan.year_num AND status='completed')
    INTO existing_complete;
    target_complete := round(plan.target_count*0.85)::int;
    online_complete := least(online_target,greatest(0,target_complete-existing_complete-walk_target));
    online_index := 0;

    FOR i IN 1..year_missing LOOP
      cust_index := 1+floor(random()*cardinality(customer_ids))::int;
      customer_id := customer_ids[cust_index];
      SELECT full_name,email INTO customer_name,customer_email
      FROM public.customers WHERE id=customer_id;

      IF plan.year_num=2026 THEN
        month_weights := ARRAY[7,7,8,8,8,8,8,8,8,8,11,4];
      ELSE
        month_weights := ARRAY[7,7,8,8,8,8,8,8,8,8,11,11];
      END IF;
      SELECT sum(w)::int INTO total_weight FROM unnest(month_weights) w;
      roll := 1+floor(random()*total_weight)::int;
      month_num := 1;
      WHILE roll>month_weights[month_num] LOOP
        roll := roll-month_weights[month_num];
        month_num := month_num+1;
      END LOOP;
      month_last := extract(day FROM (make_date(plan.year_num,month_num,1)+interval '1 month - 1 day'))::int;
      IF plan.year_num=2026 AND month_num=12 THEN month_last := least(month_last,12); END IF;
      day_num := 1+floor(random()*month_last)::int;
      order_day := make_date(plan.year_num,month_num,day_num);
      IF random()<0.28 THEN
        order_day := make_date(plan.year_num,month_num,
          CASE WHEN random()<0.5 AND month_last>=15 THEN 15 ELSE month_last END);
      ELSIF random()<0.22 THEN
        day_num := 1+((6-extract(dow FROM make_date(plan.year_num,month_num,1))::int+7)%7)
          +7*floor(random()*4)::int;
        IF day_num>month_last THEN day_num:=day_num-7; END IF;
        IF day_num<1 THEN day_num:=month_last; END IF;
        order_day := make_date(plan.year_num,month_num,day_num);
      END IF;
      stamp := ((order_day+time '10:00')+random()*interval '12 hours') AT TIME ZONE 'Asia/Manila';

      lines := '[]'::jsonb;
      subtotal := 0;
      line_count := 1+floor(random()*3)::int;
      FOR j IN 1..line_count LOOP
        SELECT p.id AS product_id,p.seller_id,p.name AS item_name,p.price,p.cost_price,
          v.id AS variant_id,v.sku,v.size AS selected_size,v.color AS selected_color
        INTO product
        FROM public.products p
        JOIN public.product_variants v ON v.product_id=p.id
        WHERE p.active=1 AND v.active=1 AND v.stock>0
        ORDER BY random() LIMIT 1;
        IF product.product_id IS NULL THEN RAISE EXCEPTION 'A product variant disappeared while seeding.'; END IF;
        quantity := 1+floor(random()*2)::int;
        line_total := product.price*quantity;
        subtotal := subtotal+line_total;
        lines := lines || jsonb_build_array(jsonb_build_object(
          'product_id',product.product_id,'seller_id',product.seller_id,'variant_id',product.variant_id,
          'sku',product.sku,'item_name',product.item_name,'selected_size',product.selected_size,
          'selected_color',product.selected_color,'unit_price',product.price,'cost_price',product.cost_price,
          'quantity',quantity
        ));
      END LOOP;

      IF i<=walk_target THEN
        order_id := 'SEED-V2-'||plan.year_num::text||'-W-'||lpad(i::text,5,'0');
        payment_method := (ARRAY['cash','gcash','maya'])[1+floor(random()*3)::int];
        INSERT INTO public.walk_in_sales(
          id,customer_id,customer_name,recorded_by,recorded_by_name,subtotal,discount,total,
          payment_method,notes,created_at
        ) VALUES(
          order_id,customer_id,customer_name,owner_id,owner_name,subtotal,0,subtotal,
          payment_method,'SEED-Historical walk-in sale',stamp
        );
        INSERT INTO public.olap_seed_log(table_name,row_id) VALUES('walk_in_sales',order_id);
        FOR line IN
          SELECT * FROM jsonb_to_recordset(lines) AS x(
            product_id text,seller_id bigint,variant_id text,sku text,item_name text,
            selected_size text,selected_color text,unit_price integer,cost_price numeric,quantity integer
          )
        LOOP
          INSERT INTO public.walk_in_sale_items(
            sale_id,product_id,variant_id,sku,item_name,selected_size,selected_color,
            unit_price,cost_price,quantity,line_total,created_at
          ) VALUES(
            order_id,line.product_id,line.variant_id,line.sku,line.item_name,line.selected_size,
            line.selected_color,line.unit_price,line.cost_price,line.quantity,line.unit_price*line.quantity,stamp
          ) RETURNING id INTO item_id;
          INSERT INTO public.olap_seed_log(table_name,row_id)
          VALUES('walk_in_sale_items','SEED-V2:'||item_id::text);
        END LOOP;
      ELSE
        online_index := online_index+1;
        order_id := 'SEED-V2-'||plan.year_num::text||'-O-'||lpad(i::text,5,'0');
        IF online_index<=online_complete THEN order_status:='completed'; ELSE order_status:='cancelled'; END IF;
        IF order_status='completed' AND random()<0.5 THEN
          payment_method:='paymongo'; payment_status:='paid'; paid_stamp:=stamp+interval '2 hours';
        ELSIF order_status='cancelled' AND random()<0.5 THEN
          payment_method:='paymongo'; payment_status:='expired'; paid_stamp:=NULL;
        ELSE
          payment_method:='cash_on_delivery'; payment_status:='due_on_delivery'; paid_stamp:=NULL;
        END IF;
        delivery_fee := CASE WHEN subtotal>=3500 THEN 0 ELSE 120 END;
        INSERT INTO public.orders(
          id,customer_id,status,payment_method,payment_status,paid_at,subtotal,delivery_fee,total,
          client_reference,delivery_notes,created_at,updated_at,logistics_provider,tracking_number,courier_name
        ) VALUES(
          order_id,customer_id,order_status,payment_method,payment_status,paid_stamp,subtotal,
          delivery_fee,subtotal+delivery_fee,
          'SEED-V2-REF-'||plan.year_num::text||'-'||lpad(i::text,5,'0'),
          'SEED-Historical online order',stamp,stamp,'LBC Express',
          CASE WHEN order_status='completed' THEN 'SEED-V2-TRK-'||plan.year_num::text||'-'||lpad(i::text,5,'0') ELSE '' END,
          'LBC Express'
        );
        INSERT INTO public.olap_seed_log(table_name,row_id) VALUES('orders',order_id);
        INSERT INTO public.order_receipt_details(
          order_id,customer_name,customer_email,customer_phone,delivery_address,delivery_city,delivery_postal_code,created_at
        ) VALUES(
          order_id,customer_name,customer_email,'','Talisay City, Negros Occidental',
          'Talisay City','6045',stamp
        );
        INSERT INTO public.olap_seed_log(table_name,row_id) VALUES('order_receipt_details',order_id);
        FOR line IN
          SELECT * FROM jsonb_to_recordset(lines) AS x(
            product_id text,seller_id bigint,variant_id text,sku text,item_name text,
            selected_size text,selected_color text,unit_price integer,cost_price numeric,quantity integer
          )
        LOOP
          INSERT INTO public.order_items(
            order_id,product_id,seller_id,sku,item_name,unit_price,quantity,selected_size,selected_color,variant_id
          ) VALUES(
            order_id,line.product_id,line.seller_id,line.sku,line.item_name,line.unit_price,
            line.quantity,line.selected_size,line.selected_color,line.variant_id
          ) RETURNING id INTO item_id;
          INSERT INTO public.olap_seed_log(table_name,row_id)
          VALUES('order_items','SEED-V2:'||item_id::text);

          IF payment_status IN ('paid','due_on_delivery') THEN
            INSERT INTO public.olap_fact_sales(
              order_item_id,order_id,date_key,product_key,seller_key,order_status,payment_method,
              ordered_at,quantity,unit_price,line_value,source_updated_at
            )
            SELECT item_id,order_id,to_char(order_day,'YYYYMMDD')::int,pd.product_key,sd.seller_key,
              order_status,payment_method,stamp,line.quantity,line.unit_price,
              line.unit_price*line.quantity,stamp
            FROM public.olap_dim_product pd
            JOIN public.products p ON p.id=pd.source_product_id
            JOIN public.olap_dim_seller sd ON sd.source_seller_id=line.seller_id
            WHERE pd.source_product_id=line.product_id
            ON CONFLICT (order_item_id) DO NOTHING
            RETURNING order_item_id INTO item_id;
            IF item_id IS NOT NULL THEN
              INSERT INTO public.olap_seed_log(table_name,row_id)
              VALUES('olap_fact_sales','SEED-V2:'||item_id::text);
            END IF;
          END IF;
        END LOOP;
      END IF;
    END LOOP;
  END LOOP;
  RAISE NOTICE 'Seeded only missing transaction counts; batch %. Inventory and existing rows were untouched.',batch;
END $seed$;