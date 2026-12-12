-- Roll back only the synthetic JACOH historical seed batch.
-- Run only if you intend to remove the SEED-V2/SEED-V3 records described in
-- JACOH_SEED_FINAL_REPORT_TL.md. This script does not change products, stock,
-- settings, or unmarked user accounts.
BEGIN;

DO $rollback$
DECLARE
  seed_order_ids text[];
  seed_walkin_ids text[];
BEGIN
  SELECT array_agg(o.id) INTO seed_order_ids
  FROM public.orders o
  WHERE EXISTS (
    SELECT 1 FROM public.olap_seed_log l
    WHERE l.table_name='orders' AND l.row_id=o.id
      AND l.row_id LIKE 'SEED-V2-%'
  );

  SELECT array_agg(s.id) INTO seed_walkin_ids
  FROM public.walk_in_sales s
  WHERE EXISTS (
    SELECT 1 FROM public.olap_seed_log l
    WHERE l.table_name='walk_in_sales' AND l.row_id=s.id
      AND (l.row_id LIKE 'SEED-V2-%' OR l.row_id LIKE 'SEED-V3-%')
  );

  -- Remove fact rows before their source order items and dimension references.
  DELETE FROM public.olap_fact_sales f
  WHERE f.order_id::text = ANY(coalesce(seed_order_ids, ARRAY[]::text[]));

  DELETE FROM public.order_receipt_details r
  WHERE r.order_id::text = ANY(coalesce(seed_order_ids, ARRAY[]::text[]));

  DELETE FROM public.order_items i
  WHERE i.order_id::text = ANY(coalesce(seed_order_ids, ARRAY[]::text[]));

  DELETE FROM public.orders o
  WHERE o.id = ANY(coalesce(seed_order_ids, ARRAY[]::text[]));

  DELETE FROM public.walk_in_sale_items i
  WHERE i.sale_id::text = ANY(coalesce(seed_walkin_ids, ARRAY[]::text[]));

  DELETE FROM public.walk_in_sales s
  WHERE s.id = ANY(coalesce(seed_walkin_ids, ARRAY[]::text[]));

  -- Remove only batch-marked synthetic contacts after their seeded sales are gone.
  DELETE FROM public.customers c
  USING public.olap_seed_log l
  WHERE l.table_name='customers'
    AND l.row_id LIKE 'SEED-V2:%'
    AND c.id::text=split_part(l.row_id,':',2)
    AND c.address_details->>'seed_batch'='JACOH-HISTORICAL-2023-2026-V2'
    AND NOT EXISTS (SELECT 1 FROM public.orders o WHERE o.customer_id=c.id)
    AND NOT EXISTS (SELECT 1 FROM public.walk_in_sales s WHERE s.customer_id=c.id);

  -- Remove only inactive history-only customer accounts created by the V3
  -- enrichment script, and only after no customer or session still references them.
  DELETE FROM public.users u
  USING public.olap_seed_log l
  WHERE l.table_name='users'
    AND l.row_id LIKE 'SEED-V3:%'
    AND u.id::text=split_part(l.row_id,':',2)
    AND u.account_type='customer'
    AND u.active=0
    AND u.email LIKE '%@gmail.com.test'
    AND NOT EXISTS (SELECT 1 FROM public.customers c WHERE c.user_id=u.id)
    AND NOT EXISTS (SELECT 1 FROM public.sessions s WHERE s.user_id=u.id)
    AND NOT EXISTS (SELECT 1 FROM public.customer_account_suspensions ca WHERE ca.user_id=u.id);

  -- Remove only dimensions logged as newly inserted by this batch, and only
  -- when no remaining fact row references them.
  DELETE FROM public.olap_dim_date d
  USING public.olap_seed_log l
  WHERE l.table_name='olap_dim_date'
    AND l.row_id LIKE 'SEED-V2:%'
    AND d.date_key::text=split_part(l.row_id,':',2)
    AND NOT EXISTS (SELECT 1 FROM public.olap_fact_sales f WHERE f.date_key=d.date_key);

  DELETE FROM public.olap_dim_product d
  USING public.olap_seed_log l
  WHERE l.table_name='olap_dim_product'
    AND l.row_id LIKE 'SEED-V2:%'
    AND d.product_key::text=split_part(l.row_id,':',2)
    AND NOT EXISTS (SELECT 1 FROM public.olap_fact_sales f WHERE f.product_key=d.product_key);

  DELETE FROM public.olap_dim_seller d
  USING public.olap_seed_log l
  WHERE l.table_name='olap_dim_seller'
    AND l.row_id LIKE 'SEED-V2:%'
    AND d.seller_key::text=split_part(l.row_id,':',2)
    AND NOT EXISTS (SELECT 1 FROM public.olap_fact_sales f WHERE f.seller_key=d.seller_key);
END
$rollback$;

-- Clear only seed-ledger rows whose corresponding seeded data row no longer
-- exists. If a generated customer/dimension is still referenced, its ledger
-- row remains so a later, reviewed rollback can identify it.
DELETE FROM public.olap_seed_log l
WHERE (l.row_id LIKE 'SEED-V2:%' OR l.row_id LIKE 'SEED-V2-%'
       OR l.row_id LIKE 'SEED-V3:%' OR l.row_id LIKE 'SEED-V3-%'
       OR (l.table_name='customer_history_refresh' AND l.row_id='SEED-V4:complete'))
  AND (
    (l.table_name='customers' AND NOT EXISTS (
      SELECT 1 FROM public.customers c
      WHERE c.id::text=split_part(l.row_id,':',2)
    ))
    OR (l.table_name='olap_dim_date' AND NOT EXISTS (
      SELECT 1 FROM public.olap_dim_date d
      WHERE d.date_key::text=split_part(l.row_id,':',2)
    ))
    OR (l.table_name='olap_dim_product' AND NOT EXISTS (
      SELECT 1 FROM public.olap_dim_product d
      WHERE d.product_key::text=split_part(l.row_id,':',2)
    ))
    OR (l.table_name='olap_dim_seller' AND NOT EXISTS (
      SELECT 1 FROM public.olap_dim_seller d
      WHERE d.seller_key::text=split_part(l.row_id,':',2)
    ))
    OR (l.table_name='orders' AND NOT EXISTS (
      SELECT 1 FROM public.orders o WHERE o.id=l.row_id
    ))
    OR (l.table_name='order_receipt_details' AND NOT EXISTS (
      SELECT 1 FROM public.order_receipt_details r WHERE r.order_id=l.row_id
    ))
    OR (l.table_name='order_items' AND NOT EXISTS (
      SELECT 1 FROM public.order_items i
      WHERE i.id::text=split_part(l.row_id,':',2)
    ))
    OR (l.table_name='walk_in_sales' AND NOT EXISTS (
      SELECT 1 FROM public.walk_in_sales s WHERE s.id=l.row_id
    ))
    OR (l.table_name='walk_in_sale_items' AND NOT EXISTS (
      SELECT 1 FROM public.walk_in_sale_items i
      WHERE i.id::text=split_part(l.row_id,':',2)
    ))
    OR (l.table_name='olap_fact_sales' AND NOT EXISTS (
      SELECT 1 FROM public.olap_fact_sales f
      WHERE f.order_item_id::text=split_part(l.row_id,':',2)
    ))
    OR (l.table_name='users' AND NOT EXISTS (
      SELECT 1 FROM public.users u
      WHERE u.id::text=split_part(l.row_id,':',2)
    ))
    OR (l.table_name='customer_history_refresh' AND l.row_id='SEED-V4:complete')
  );

COMMIT;
