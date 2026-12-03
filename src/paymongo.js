const crypto = require("node:crypto");

const apiBase = "https://api.paymongo.com";
const allowedMethods = new Set(["card", "gcash", "grab_pay", "paymaya", "shopeepay", "qrph", "atome"]);
const methodLabels = {
  card: "Cards",
  gcash: "GCash",
  grab_pay: "GrabPay",
  paymaya: "Maya",
  shopeepay: "ShopeePay",
  qrph: "QR Ph",
  atome: "Atome"
};

function paymentMethods() {
  const configured = String(process.env.PAYMONGO_PAYMENT_METHODS || "qrph")
    .split(",")
    .map((value) => value.trim().toLowerCase())
    .filter((value) => allowedMethods.has(value));
  return Array.from(new Set(configured.length ? configured : ["qrph"]));
}

function configuredKey() {
  const secretKey = String(process.env.PAYMONGO_SECRET_KEY || "").trim();
  const mode = String(process.env.PAYMONGO_MODE || "test").trim().toLowerCase();
  const valid = (mode === "test" || mode === "live") && secretKey.startsWith("sk_" + mode + "_");
  return { secretKey, mode, valid };
}

function paymentConfiguration() {
  const { mode, valid } = configuredKey();
  return {
    mode,
    testMode: mode === "test",
    enabled: valid && Boolean(String(process.env.PAYMONGO_WEBHOOK_SECRET || "").trim()) && Boolean(String(process.env.CRON_SECRET || "").trim()),
    methods: paymentMethods(),
    labels: methodLabels
  };
}

function appOrigin() {
  const appUrl = new URL(String(process.env.APP_URL || "https://jacoh.vercel.app").trim());
  if (appUrl.protocol !== "https:" && appUrl.hostname !== "localhost") {
    throw Object.assign(new Error("APP_URL must use HTTPS."), { statusCode: 503 });
  }
  return appUrl.origin;
}

async function paymongoRequest(path, options = {}) {
  const { secretKey, valid } = configuredKey();
  if (!valid) {
    throw Object.assign(new Error("PayMongo is not configured."), { statusCode: 503 });
  }
  let response;
  try {
    response = await fetch(apiBase + path, {
      method: options.method || "GET",
      headers: {
        Authorization: "Basic " + Buffer.from(secretKey + ":").toString("base64"),
        "Content-Type": "application/json",
        ...(options.idempotencyKey ? { "Idempotency-Key": options.idempotencyKey } : {})
      },
      ...(options.body ? { body: JSON.stringify(options.body) } : {}),
      signal: AbortSignal.timeout(options.timeoutMs || 12000)
    });
  } catch {
    console.error("PayMongo API connection failed", JSON.stringify({ mode: configuredKey().mode }));
    throw Object.assign(new Error("PayMongo could not be reached."), { statusCode: 503 });
  }
  const raw = await response.text();
  let payload = {};
  if (raw) {
    try { payload = JSON.parse(raw); }
    catch { throw Object.assign(new Error("PayMongo returned an invalid response."), { statusCode: 502 }); }
  }
  if (!response.ok) {
    const error = new Error("PayMongo request failed.");
    error.statusCode = response.status >= 500 ? 503 : 502;
    error.providerStatus = response.status;
    // Log only machine-readable codes and field names, never keys, billing, or raw provider details.
    const providerErrors = (Array.isArray(payload.errors) ? payload.errors : []).slice(0, 5).map((item) => ({
      code: /^[a-z][a-z0-9_]{0,79}$/.test(String(item?.code || "")) ? item.code : "unknown",
      field: /^[a-zA-Z0-9_./-]{1,160}$/.test(String(item?.source?.attribute || item?.source?.pointer || ""))
        ? (item.source.attribute || item.source.pointer) : null
    }));
    console.error("PayMongo API rejected request", JSON.stringify({
      status: response.status,
      operation: path === "/v2/checkout_sessions" ? "create_checkout" : "manage_checkout",
      mode: configuredKey().mode,
      errors: providerErrors
    }));
    error.providerCode = providerErrors[0]?.code || "unknown";
    throw error;
  }
  return payload;
}

async function createCheckoutSession({ orderId, clientReference, items, shipping, total, name, email, customerId, paymentChannel = null }) {
  const available = paymentMethods();
  if (paymentChannel !== null && !available.includes(paymentChannel)) {
    throw Object.assign(new Error("Choose an available payment option."), { statusCode: 400 });
  }
  const selectedMethods = paymentChannel ? [paymentChannel] : available;
  const origin = appOrigin();
  const successUrl = new URL("/", origin);
  successUrl.searchParams.set("payment", "success");
  successUrl.searchParams.set("order", orderId);
  const cancelUrl = new URL("/", origin);
  cancelUrl.searchParams.set("payment", "cancelled");
  cancelUrl.searchParams.set("order", orderId);

  const lineItems = items.map((line) => ({
    name: line.product.name,
    description: line.color + " / " + line.size,
    amount: line.price * 100,
    currency: "PHP",
    quantity: line.quantity
  }));
  if (shipping > 0) {
    lineItems.push({ name: "Delivery", amount: shipping * 100, currency: "PHP", quantity: 1 });
  }

  let payload;
  try {
    payload = await paymongoRequest("/v2/checkout_sessions", {
      method: "POST",
      idempotencyKey: "jacoh-checkout-" + crypto.createHash("sha256").update(clientReference).digest("hex"),
      body: {
        data: {
          attributes: {
            line_items: lineItems,
            payment_method_types: selectedMethods,
            pass_on_fees: false,
            reference_number: orderId,
            success_url: successUrl.toString(),
            cancel_url: cancelUrl.toString(),
            send_email_receipt: true,
            show_line_items: true,
            billing: { name, email },
            metadata: { jacoh_order_id: orderId, jacoh_customer_id: String(customerId), jacoh_payment_mode: configuredKey().mode, ...(paymentChannel ? { jacoh_payment_channel: paymentChannel } : {}) }
          }
        }
      }
    });
  } catch (error) {
    if (error.statusCode === 503) {
      throw Object.assign(new Error("Online checkout is temporarily unavailable. Choose cash on delivery or try again later."), { statusCode: 503 });
    }
    throw Object.assign(new Error("PayMongo could not start checkout. Please try again or choose cash on delivery."), { statusCode: 503 });
  }

  const session = payload.data;
  const checkoutUrl = session?.attributes?.checkout_url;
  if (!session?.id || !/^https:\/\/checkout\.paymongo\.com\//i.test(String(checkoutUrl || ""))) {
    throw Object.assign(new Error("PayMongo returned an invalid checkout session. Please retry checkout."), { statusCode: 503 });
  }
  return { id: session.id, checkoutUrl };
}

function parsePaymongoWebhook(rawBody, signatureHeader) {
  const signingSecret = String(process.env.PAYMONGO_WEBHOOK_SECRET || "").trim();
  const { secretKey, valid } = configuredKey();
  if (!signingSecret || !valid || !signatureHeader) return null;

  let payload;
  try { payload = JSON.parse(rawBody.toString("utf8")); }
  catch { return null; }

  const outer = payload?.data || {};
  const eventAttributes = outer.attributes || {};
  const eventType = eventAttributes.type || outer.type || payload?.type || "";
  const session = eventAttributes.data || (outer.resource === "checkout_session" ? outer.data : null) || outer.data?.data || null;
  const liveMode = Boolean(eventAttributes.livemode ?? outer.livemode ?? payload?.livemode ?? false);
  if (liveMode !== secretKey.startsWith("sk_live_")) return null;

  const parts = {};
  for (const part of String(signatureHeader).split(",")) {
    const separator = part.indexOf("=");
    if (separator > 0) parts[part.slice(0, separator).trim()] = part.slice(separator + 1).trim();
  }
  const timestamp = Number(parts.t);
  const signature = liveMode ? parts.li : parts.te;
  if (!Number.isFinite(timestamp) || Math.abs(Date.now() / 1000 - timestamp) > 600 || !/^[a-f0-9]{64}$/i.test(signature || "")) return null;

  const expected = crypto.createHmac("sha256", signingSecret)
    .update(String(parts.t) + "." + rawBody.toString("utf8"))
    .digest();
  const received = Buffer.from(signature, "hex");
  if (received.length !== expected.length || !crypto.timingSafeEqual(received, expected)) return null;

  return { eventType, session, liveMode };
}

async function expireCheckoutSession(sessionId) {
  try {
    const payload = await paymongoRequest("/v1/checkout_sessions/" + encodeURIComponent(sessionId) + "/expire", { method: "POST", timeoutMs: 6000 });
    return { ok: true, resource: payload.data || null };
  } catch (error) {
    if (error.providerStatus) return { ok: false, status: error.providerStatus };
    throw error;
  }
}

async function retrieveCheckoutSession(sessionId) {
  const payload = await paymongoRequest("/v1/checkout_sessions/" + encodeURIComponent(sessionId), { timeoutMs: 6000 });
  return payload.data || null;
}

module.exports = {
  paymentConfiguration,
  createCheckoutSession,
  parsePaymongoWebhook,
  expireCheckoutSession,
  retrieveCheckoutSession
};
