-- Step 3: additive variant inventory; old product/order fields stay available.
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS cost_price numeric(12,2) NOT NULL DEFAULT 0 CHECK (cost_price >= 0);
CREATE TABLE IF NOT EXISTS public.product_variants (
  id varchar(32) PRIMARY KEY,
  product_id varchar(64) NOT NULL REFERENCES public.products(id),
  sku varchar(64) NOT NULL,
  color varchar(64) NOT NULL,
  size varchar(24) NOT NULL,
  stock integer NOT NULL DEFAULT 0 CHECK (stock >= 0),
  active smallint NOT NULL DEFAULT 1 CHECK (active IN (0,1)),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX IF NOT EXISTS product_variants_sku_unique ON public.product_variants (upper(sku));
CREATE UNIQUE INDEX IF NOT EXISTS product_variants_combination_unique ON public.product_variants (product_id,lower(color),lower(size));
CREATE INDEX IF NOT EXISTS product_variants_product ON public.product_variants (product_id);
ALTER TABLE public.product_variants ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.product_variants FROM anon, authenticated;
ALTER TABLE public.order_items ADD COLUMN IF NOT EXISTS variant_id varchar(32) REFERENCES public.product_variants(id);
ALTER TABLE public.stock_movements ADD COLUMN IF NOT EXISTS variant_id varchar(32) REFERENCES public.product_variants(id);
CREATE INDEX IF NOT EXISTS order_items_variant ON public.order_items (variant_id);
CREATE INDEX IF NOT EXISTS stock_movements_variant ON public.stock_movements (variant_id);

-- Preserve every legacy stock total in one established ordered combination.
-- Other advertised or historical combinations are retained with zero stock.
DO $migration$
DECLARE p record; chosen_color text; chosen_size text; pair record; variant_key text; variant_sku text;
BEGIN
  FOR p IN SELECT * FROM public.products ORDER BY id FOR UPDATE LOOP
    IF EXISTS (SELECT 1 FROM public.product_variants WHERE product_id=p.id) THEN CONTINUE; END IF;
    SELECT selected_color,selected_size INTO chosen_color,chosen_size
    FROM public.order_items WHERE product_id=p.id
    GROUP BY selected_color,selected_size ORDER BY count(*) DESC,selected_color,selected_size LIMIT 1;
    chosen_color := COALESCE(NULLIF(chosen_color,''),NULLIF(p.colors->0->>'name',''),NULLIF(p.color,''),'Default');
    chosen_size := COALESCE(NULLIF(chosen_size,''),NULLIF(p.sizes->>0,''),'Default');
    FOR pair IN
      SELECT DISTINCT color,size FROM (
        SELECT chosen_color AS color,chosen_size AS size
        UNION ALL SELECT c->>'name',s #>> '{}' FROM jsonb_array_elements(p.colors) c CROSS JOIN jsonb_array_elements(p.sizes) s
        UNION ALL SELECT selected_color,selected_size FROM public.order_items WHERE product_id=p.id
      ) all_pairs WHERE COALESCE(color,'')<>'' AND COALESCE(size,'')<>''
      ORDER BY color,size
    LOOP
      variant_key := md5(p.id||chr(31)||lower(pair.color)||chr(31)||lower(pair.size));
      variant_sku := CASE WHEN pair.color=chosen_color AND pair.size=chosen_size THEN p.sku ELSE left(p.sku,30)||'-'||variant_key END;
      INSERT INTO public.product_variants(id,product_id,sku,color,size,stock,active)
      VALUES (variant_key,p.id,variant_sku,pair.color,pair.size,CASE WHEN pair.color=chosen_color AND pair.size=chosen_size THEN p.stock ELSE 0 END,1)
      ON CONFLICT DO NOTHING;
    END LOOP;
    IF (SELECT COALESCE(sum(stock),0) FROM public.product_variants WHERE product_id=p.id) <> p.stock THEN
      RAISE EXCEPTION 'Variant migration would change stock for %',p.id;
    END IF;
  END LOOP;
END $migration$;
UPDATE public.order_items oi SET variant_id=v.id FROM public.product_variants v
WHERE oi.variant_id IS NULL AND oi.product_id=v.product_id AND lower(oi.selected_color)=lower(v.color) AND lower(oi.selected_size)=lower(v.size);
DO $mapping_check$ BEGIN IF EXISTS (SELECT 1 FROM public.order_items WHERE variant_id IS NULL) THEN RAISE EXCEPTION 'Historical order items must map to product variants before migration completes'; END IF; END $mapping_check$;
DO $mapping_check$ BEGIN IF EXISTS (SELECT 1 FROM public.order_items WHERE variant_id IS NULL) THEN RAISE EXCEPTION 'Historical order items must map to product variants before migration completes'; END IF; END $mapping_check$;

-- Compatibility during rollout and for legacy product-level stock writers.
-- New variant-aware writes update variants first, so this trigger is a no-op for them.
CREATE OR REPLACE FUNCTION public.jacoh_bridge_legacy_product_stock()
RETURNS trigger LANGUAGE plpgsql SET search_path=public AS $bridge$
DECLARE difference integer; remaining integer; v record; take_units integer;
BEGIN
  SELECT NEW.stock - COALESCE(sum(stock),0) INTO difference FROM public.product_variants WHERE product_id=NEW.id;
  IF difference=0 THEN RETURN NEW; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.product_variants WHERE product_id=NEW.id) THEN RETURN NEW; END IF;
  IF difference>0 THEN
    SELECT id INTO v FROM public.product_variants WHERE product_id=NEW.id
      ORDER BY (sku=NEW.sku) DESC,active DESC,created_at,id LIMIT 1 FOR UPDATE;
    UPDATE public.product_variants SET stock=stock+difference,active=1,updated_at=now() WHERE id=v.id;
  ELSE
    remaining := -difference;
    FOR v IN SELECT id,stock FROM public.product_variants WHERE product_id=NEW.id
      ORDER BY (sku=NEW.sku) DESC,stock DESC,id FOR UPDATE LOOP
      take_units := least(v.stock,remaining);
      IF take_units>0 THEN UPDATE public.product_variants SET stock=stock-take_units,updated_at=now() WHERE id=v.id; END IF;
      remaining := remaining-take_units;
      EXIT WHEN remaining=0;
    END LOOP;
    IF remaining<>0 THEN RAISE EXCEPTION 'Insufficient variant stock'; END IF;
  END IF;
  RETURN NEW;
END $bridge$;
REVOKE ALL ON FUNCTION public.jacoh_bridge_legacy_product_stock() FROM PUBLIC,anon,authenticated;
DO $trigger$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname='jacoh_legacy_stock_bridge' AND tgrelid='public.products'::regclass) THEN
    CREATE TRIGGER jacoh_legacy_stock_bridge AFTER UPDATE OF stock ON public.products
    FOR EACH ROW WHEN (OLD.stock IS DISTINCT FROM NEW.stock) EXECUTE FUNCTION public.jacoh_bridge_legacy_product_stock();
  END IF;
END $trigger$;
