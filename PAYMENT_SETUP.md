# PayMongo hosted checkout setup

JACOH keeps its existing customer accounts, product catalog, inventory, and order fulfillment flow. PayMongo hosts the payment page. A verified PayMongo webhook changes an online order to paid; the browser redirect alone never confirms payment.

## Before enabling online checkout

1. Apply `database/migrations/20261130_paymongo_online_checkout.sql` to the Supabase database before deploying this branch. It adds payment state and extends the order and analytics constraints. Existing cash-on-delivery orders remain due on delivery.
2. In PayMongo, activate the payment methods you want the account to accept. JACOH defaults to QR Ph. GCash, Maya, cards, and other methods only work when they are enabled for your PayMongo account.
3. Add these values in Vercel Project Settings → Environment Variables. Keep all secrets out of GitHub and chat.

   - `PAYMONGO_SECRET_KEY`: begin with a test key (`sk_test_...`) for preview testing. Use `sk_live_...` only when you are ready to accept real payments.
   - `PAYMONGO_WEBHOOK_SECRET`: the signing secret for the webhook endpoint below, from the same PayMongo mode as the API key.
   - `CRON_SECRET`: a long, random secret for Vercel Cron authorization.
   - `PAYMONGO_PAYMENT_METHODS` (optional): comma-separated allowed methods such as `qrph` or `qrph,gcash`. Defaults to `qrph`.
   - `APP_URL`: the public HTTPS URL for this deployment. Use `https://jacoh.vercel.app` for production, and the matching preview URL when testing a preview.

   The online option stays hidden until `PAYMONGO_SECRET_KEY`, `PAYMONGO_WEBHOOK_SECRET`, and `CRON_SECRET` are all set.

4. In the PayMongo dashboard, add a webhook URL of `https://jacoh.vercel.app/api/webhooks/paymongo` (or the matching preview URL) and subscribe to `checkout_session.payment.paid`. Copy the endpoint's signing secret to `PAYMONGO_WEBHOOK_SECRET`.
5. Deploy the code after the migration is applied. In preview, use test-mode credentials and a preview `APP_URL`; test cards or QR payments do not collect real funds. Switch to live credentials and the matching live webhook secret only when you are ready to accept payments.

## Order and inventory behavior

A PayMongo order reserves inventory when checkout starts. If it remains unpaid for 48 hours, the daily Vercel Cron job expires the hosted session and returns the reserved stock. The job runs at 18:00 UTC (02:00 Singapore time); depending on when the order was made, inventory can remain reserved for roughly 48–72 hours. Paid orders move into the existing fulfillment statuses. Cash on delivery remains available.

PayMongo's webhook is the source of truth for payment. A customer returning to JACOH from the hosted page may briefly see “Payment pending” while the signed webhook is arriving. The account page offers a “Complete payment” link for pending sessions.

## Demo payments on the production website

Set `PAYMONGO_MODE=test`, a matching `sk_test_...` key, the test webhook signing secret, and Production `APP_URL=https://jacoh.vercel.app`. Configure the PayMongo test webhook URL as `https://jacoh.vercel.app/api/webhooks/paymongo` with event `checkout_session.payment.paid`. No Preview bypass is needed for the public production domain.

Test mode is the default and rejects a live key. Real payments require explicitly setting `PAYMONGO_MODE=live` and matching live API and webhook credentials. Secrets stay server-side.

Checkout and receipts label test payments. Test order IDs start with `JH-TEST-` so their mode persists after configuration changes. They are excluded from sales totals and OLAP sales imports. Test orders still reserve inventory and appear in the order list; do not ship them as paid purchases. Cancel them after demonstrations to release stock. The Production cron cleans up old unpaid checkouts.

## Individual online payment choices

Set `PAYMONGO_PAYMENT_METHODS=gcash,paymaya,qrph` to show GCash, Maya, and QR Ph as separate checkout options. The API validates the selected channel and creates a hosted session restricted to it. The selected channel is included in checkout idempotency and PayMongo session metadata. Existing pending checkout links remain usable.

QR Ph supports participating bank and e-wallet apps; it is not a separate manual bank transfer. GCash and Maya must be available for the PayMongo account and mode. Keep `PAYMONGO_MODE=test` and the existing test API and webhook credentials. Use PayMongo's test simulator to complete demonstrations; do not scan a test QR with a real banking or wallet app.
