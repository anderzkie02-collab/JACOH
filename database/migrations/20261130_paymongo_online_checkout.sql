-- PayMongo hosted checkout and payment state
ALTER TABLE orders DROP CONSTRAINT IF EXISTS orders_status_check;
ALTER TABLE orders DROP CONSTRAINT IF EXISTS orders_payment_method_check;
ALTER TABLE orders DROP CONSTRAINT IF EXISTS orders_payment_status_check;
ALTER TABLE orders DROP CONSTRAINT IF EXISTS orders_payment_consistency_check;

ALTER TABLE orders
  ADD COLUMN IF NOT EXISTS payment_status text NOT NULL DEFAULT 'due_on_delivery',
  ADD COLUMN IF NOT EXISTS payment_session_id text,
  ADD COLUMN IF NOT EXISTS payment_checkout_url text,
  ADD COLUMN IF NOT EXISTS payment_provider_reference text,
  ADD COLUMN IF NOT EXISTS paid_at timestamptz;

UPDATE orders
SET payment_status='due_on_delivery'
WHERE payment_method='cash_on_delivery' AND payment_status IS DISTINCT FROM 'due_on_delivery';

ALTER TABLE orders
  ADD CONSTRAINT orders_status_check CHECK (status IN ('awaiting_payment','to_pack','processing','ready_to_ship','out_for_delivery','completed','cancelled')),
  ADD CONSTRAINT orders_payment_method_check CHECK (payment_method IN ('cash_on_delivery','paymongo')),
  ADD CONSTRAINT orders_payment_status_check CHECK (payment_status IN ('due_on_delivery','pending','paid','expired')),
  ADD CONSTRAINT orders_payment_consistency_check CHECK (
    (payment_method='cash_on_delivery' AND payment_status='due_on_delivery')
    OR (payment_method='paymongo' AND (
      (payment_status='pending' AND status='awaiting_payment')
      OR (payment_status='paid' AND status<>'awaiting_payment' AND paid_at IS NOT NULL)
      OR (payment_status='expired' AND status='cancelled')
    ))
  );

CREATE INDEX IF NOT EXISTS idx_orders_pending_payments
  ON orders (created_at)
  WHERE payment_method='paymongo' AND payment_status='pending' AND status='awaiting_payment';
CREATE UNIQUE INDEX IF NOT EXISTS idx_orders_payment_session
  ON orders (payment_session_id)
  WHERE payment_session_id IS NOT NULL;

ALTER TABLE olap_fact_sales DROP CONSTRAINT IF EXISTS olap_fact_sales_order_status_check;
ALTER TABLE olap_fact_sales DROP CONSTRAINT IF EXISTS olap_fact_sales_payment_method_check;
ALTER TABLE olap_fact_sales
  ADD CONSTRAINT olap_fact_sales_order_status_check CHECK (order_status IN ('awaiting_payment','to_pack','processing','ready_to_ship','out_for_delivery','completed','cancelled')),
  ADD CONSTRAINT olap_fact_sales_payment_method_check CHECK (payment_method IN ('cash_on_delivery','paymongo'));
