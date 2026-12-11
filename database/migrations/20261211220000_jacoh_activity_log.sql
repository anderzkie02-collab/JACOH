ALTER TABLE public.activity_logs
  ADD COLUMN IF NOT EXISTS person_name text NOT NULL DEFAULT 'Unknown',
  ADD COLUMN IF NOT EXISTS actor_role text NOT NULL DEFAULT 'Unknown',
  ADD COLUMN IF NOT EXISTS action text NOT NULL DEFAULT 'Unknown',
  ADD COLUMN IF NOT EXISTS covered_period_result text NOT NULL DEFAULT 'Unknown',
  ADD COLUMN IF NOT EXISTS module text NOT NULL DEFAULT 'Unknown';

UPDATE public.activity_logs AS a
SET
  person_name = CASE
    WHEN legacy.event_type = 'customer.account_auto_suspended' THEN 'System'
    WHEN legacy.full_name IS NOT NULL THEN legacy.full_name
    WHEN legacy.event_type LIKE 'payment.%' THEN 'System'
    ELSE 'Unknown'
  END,
  actor_role = CASE
    WHEN legacy.event_type = 'customer.account_auto_suspended' THEN 'System'
    WHEN legacy.account_type = 'owner' THEN 'Owner'
    WHEN legacy.account_type IN ('seller', 'staff') THEN 'Staff'
    WHEN legacy.full_name IS NULL AND legacy.event_type LIKE 'payment.%' THEN 'System'
    ELSE 'Unknown'
  END,
  module = CASE
    WHEN legacy.event_type IN ('account.sign_in', 'account.sign_out') THEN 'Login'
    WHEN legacy.event_type LIKE 'product.%' THEN 'Product'
    WHEN legacy.event_type LIKE 'inventory.%' OR legacy.event_type LIKE 'stock.%' THEN 'Inventory'
    WHEN legacy.event_type LIKE 'customer.%' THEN 'Customer'
    WHEN legacy.event_type LIKE 'walk_in_sale.%' THEN 'Sales'
    WHEN legacy.event_type LIKE 'order.%' OR legacy.event_type LIKE 'payment.%' THEN 'Orders'
    WHEN legacy.event_type LIKE 'inquiry.%' OR legacy.event_type LIKE 'review.%' THEN 'Customer Feedback'
    WHEN legacy.event_type LIKE 'seller.%' OR legacy.event_type LIKE 'portal_user.%' THEN 'Users'
    WHEN legacy.event_type LIKE 'store.settings_%' THEN 'Store Settings'
    WHEN legacy.event_type LIKE 'report.%' THEN 'Reports'
    WHEN legacy.event_type LIKE 'sync.daily_sales.%' THEN 'Sync'
    WHEN legacy.event_type LIKE 'account.password_%' OR legacy.event_type = 'account.profile_updated'
      THEN CASE WHEN legacy.account_type = 'customer' THEN 'Customer' ELSE 'Users' END
    ELSE 'Unknown'
  END,
  action = CASE
    WHEN legacy.event_type = 'account.sign_in' THEN 'Signed in'
    WHEN legacy.event_type = 'account.sign_out' THEN 'Signed out'
    WHEN legacy.event_type = 'account.password_changed' THEN 'Password changed'
    WHEN legacy.event_type = 'account.password_reset' THEN 'Password reset'
    WHEN legacy.event_type = 'account.profile_updated' THEN 'Profile updated'
    WHEN legacy.event_type = 'customer.walk_in_created' THEN 'Customer added'
    WHEN legacy.event_type LIKE 'customer.account_%' THEN 'Customer account updated'
    WHEN legacy.event_type = 'walk_in_sale.saved' THEN 'Walk-in sale saved'
    WHEN legacy.event_type = 'order.status' AND legacy.details ~* '(cancelled|canceled)' THEN 'Order cancelled'
    WHEN legacy.event_type = 'order.status' THEN 'Order status changed'
    WHEN legacy.event_type = 'order.cancelled_by_customer' THEN 'Order cancelled'
    WHEN legacy.event_type IN ('order.courier_changed', 'order.delivery') THEN 'Order delivery details updated'
    WHEN legacy.event_type = 'payment.paymongo_expired' THEN 'Payment expired'
    WHEN legacy.event_type = 'payment.paymongo_paid' THEN 'Payment confirmed'
    WHEN legacy.event_type = 'inventory.stock_order_created' THEN 'Stock order created'
    WHEN legacy.event_type = 'inventory.stock_order_received' THEN 'Stock order received'
    WHEN legacy.event_type = 'inventory.stock_order_cancelled' THEN 'Stock order cancelled'
    WHEN legacy.event_type = 'inventory.supplier_created' THEN 'Supplier added'
    WHEN legacy.event_type = 'stock.received' THEN 'Stock received'
    WHEN legacy.event_type = 'product.created' THEN 'Product added'
    WHEN legacy.event_type = 'product.updated' THEN 'Product edited'
    WHEN legacy.event_type = 'product.archived' THEN 'Product archived'
    WHEN legacy.event_type = 'product.restored' THEN 'Product restored'
    WHEN legacy.event_type = 'inquiry.replied' THEN 'Inquiry replied'
    WHEN legacy.event_type = 'inquiry.updated' AND legacy.details ~* '\mresolved\M' THEN 'Inquiry replied'
    WHEN legacy.event_type = 'inquiry.updated' THEN 'Inquiry updated'
    WHEN legacy.event_type = 'review.saved' THEN 'Customer review saved'
    WHEN legacy.event_type = 'seller.created' THEN 'Staff added'
    WHEN legacy.event_type = 'seller.activated' THEN 'Staff activated'
    WHEN legacy.event_type = 'seller.deactivated' THEN 'Staff deactivated'
    WHEN legacy.event_type = 'seller.password_reset' THEN 'Staff password reset'
    WHEN legacy.event_type = 'portal_user.updated' THEN 'Staff edited'
    WHEN legacy.event_type = 'store.settings_saved' THEN 'Store settings saved'
    WHEN legacy.event_type = 'report.exported' THEN 'Report exported'
    WHEN legacy.event_type = 'report.printed' THEN 'Report printed'
    WHEN legacy.event_type LIKE 'sync.daily_sales.%' THEN 'Daily sales sync'
    WHEN legacy.event_type = 'olap.refreshed' THEN 'Analytics refreshed'
    ELSE 'Unknown'
  END,
  covered_period_result = CASE
    WHEN legacy.details ~* '\m(password|token|secret|api[_ -]?key|authorization|cookie)\M[[:space:]]*[:=]' THEN '[redacted]'
    WHEN COALESCE(legacy.details, '') = '' THEN 'Unknown'
    ELSE left(legacy.details, 1000)
  END
FROM (
  SELECT a0.id,a0.event_type,a0.details,u.full_name,u.account_type
  FROM public.activity_logs a0
  LEFT JOIN public.users u ON u.id=a0.actor_user_id
) AS legacy
WHERE legacy.id=a.id;

CREATE INDEX IF NOT EXISTS activity_logs_module_role_created_idx
  ON public.activity_logs (module, actor_role, created_at DESC, id DESC);

CREATE OR REPLACE FUNCTION public.log_daily_sales_sync_activity()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, public
AS $$
DECLARE
  v_result text;
  v_detail text;
BEGIN
  IF NEW.status NOT IN ('success', 'failed') THEN
    RETURN NEW;
  END IF;
  IF TG_OP = 'UPDATE' AND OLD.status = NEW.status THEN
    RETURN NEW;
  END IF;

  v_result := CASE WHEN NEW.status = 'success' THEN 'Sent' ELSE 'Failed' END;
  v_detail := to_char(NEW.summary_date, 'YYYY-MM-DD') || ' · ' || v_result;

  INSERT INTO public.activity_logs (
    actor_user_id,event_type,details,person_name,actor_role,action,covered_period_result,module
  ) VALUES (
    NULL,'sync.daily_sales.' || NEW.status,v_detail,'System','System','Daily sales sync',v_detail,'Sync'
  );
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.log_daily_sales_sync_activity() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.log_daily_sales_sync_activity() TO service_role;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_trigger
    WHERE tgname='daily_sales_sync_activity_log' AND tgrelid='public.daily_sales_sync_log'::regclass AND NOT tgisinternal
  ) THEN
    EXECUTE 'CREATE TRIGGER daily_sales_sync_activity_log
      AFTER INSERT OR UPDATE ON public.daily_sales_sync_log
      FOR EACH ROW EXECUTE FUNCTION public.log_daily_sales_sync_activity()';
  END IF;
END
$$;
