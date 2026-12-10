CREATE TABLE IF NOT EXISTS public.suppliers (
 id varchar(32) PRIMARY KEY,
 name varchar(120) NOT NULL,
 phone varchar(40) NOT NULL DEFAULT '',
 email varchar(254) NOT NULL DEFAULT '',
 active smallint NOT NULL DEFAULT 1 CHECK (active IN (0,1)),
 created_by bigint NULL REFERENCES public.users(id) ON DELETE SET NULL,
 created_at timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX IF NOT EXISTS suppliers_name_unique ON public.suppliers (lower(name));
CREATE TABLE IF NOT EXISTS public.stock_orders (
 id varchar(32) PRIMARY KEY,
 supplier_id varchar(32) NOT NULL REFERENCES public.suppliers(id),
 date_ordered date NOT NULL,
 expected_arrival date NOT NULL,
 courier_name varchar(100) NOT NULL,
 notes text NOT NULL DEFAULT '',
 status varchar(16) NOT NULL DEFAULT 'ordered' CHECK(status IN ('ordered','received','cancelled')),
 created_by bigint NULL REFERENCES public.users(id) ON DELETE SET NULL,
 received_at timestamptz NULL,
 created_at timestamptz NOT NULL DEFAULT now(),
 CHECK(expected_arrival >= date_ordered)
);
CREATE INDEX IF NOT EXISTS stock_orders_status_arrival ON public.stock_orders(status,expected_arrival);
CREATE TABLE IF NOT EXISTS public.stock_order_items (
 id varchar(32) PRIMARY KEY,
 stock_order_id varchar(32) NOT NULL REFERENCES public.stock_orders(id),
 product_id varchar(64) NOT NULL REFERENCES public.products(id),
 variant_id varchar(32) NOT NULL REFERENCES public.product_variants(id),
 quantity integer NOT NULL CHECK(quantity > 0),
 created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS stock_order_items_order ON public.stock_order_items(stock_order_id);
CREATE INDEX IF NOT EXISTS stock_order_items_variant ON public.stock_order_items(variant_id);
CREATE TABLE IF NOT EXISTS public.stock_receipts (
 id varchar(32) PRIMARY KEY,
 product_id varchar(64) NOT NULL REFERENCES public.products(id),
 variant_id varchar(32) NOT NULL REFERENCES public.product_variants(id),
 supplier_id varchar(32) NULL REFERENCES public.suppliers(id) ON DELETE SET NULL,
 supplier_name varchar(120) NOT NULL DEFAULT 'Not recorded',
 courier_name varchar(100) NOT NULL DEFAULT 'Not recorded',
 tracking_number varchar(100) NOT NULL DEFAULT 'Not recorded',
 quantity integer NOT NULL CHECK(quantity > 0),
 reference_id varchar(64) NOT NULL DEFAULT '',
 received_by bigint NULL REFERENCES public.users(id) ON DELETE SET NULL,
 received_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS stock_receipts_variant_received ON public.stock_receipts(variant_id,received_at DESC);
CREATE INDEX IF NOT EXISTS stock_receipts_supplier_received ON public.stock_receipts(supplier_id,received_at DESC);
ALTER TABLE public.suppliers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.stock_orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.stock_order_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.stock_receipts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.suppliers, public.stock_orders, public.stock_order_items, public.stock_receipts FROM anon, authenticated;

-- Associate existing stock movements with the most exact historical order variant available.
WITH exact_matches AS (
 SELECT m.id movement_id,min(oi.variant_id) variant_id
 FROM public.stock_movements m
 JOIN public.order_items oi ON m.reference_id=oi.order_id AND m.product_id=oi.product_id
 WHERE m.variant_id IS NULL AND oi.variant_id IS NOT NULL AND abs(m.quantity_delta)=oi.quantity
 GROUP BY m.id
 HAVING count(DISTINCT oi.variant_id)=1
)
UPDATE public.stock_movements m SET variant_id=matched.variant_id
FROM exact_matches matched
WHERE m.id=matched.movement_id AND m.variant_id IS NULL;
UPDATE public.stock_movements m SET variant_id=v.id
FROM public.products p JOIN public.product_variants v ON v.product_id=p.id AND v.sku=p.sku
WHERE m.variant_id IS NULL AND m.product_id=p.id;
