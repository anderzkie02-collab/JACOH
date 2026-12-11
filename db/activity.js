const ACTIVITY_MODULES = Object.freeze([
  "Login",
  "Product",
  "Inventory",
  "Customer",
  "Sales",
  "Orders",
  "Customer Feedback",
  "Reports",
  "Users",
  "Store Settings",
  "Sync",
]);
const ACTIVITY_ROLES = Object.freeze(["Owner", "Staff", "System"]);
const SYSTEM_EVENTS = new Set([
  "payment.paymongo_paid",
  "payment.paymongo_expired",
  "customer.account_auto_suspended",
]);

function roleLabel(accountType) {
  if (accountType === "owner") return "Owner";
  if (accountType === "seller" || accountType === "staff") return "Staff";
  return "Unknown";
}

function moduleFor(event, role) {
  if (event === "account.sign_in" || event === "account.sign_out") return "Login";
  if (event.startsWith("product.")) return "Product";
  if (event.startsWith("inventory.") || event.startsWith("stock.")) return "Inventory";
  if (event.startsWith("customer.")) return "Customer";
  if (event.startsWith("walk_in_sale.")) return "Sales";
  if (event.startsWith("order.") || event.startsWith("payment.")) return "Orders";
  if (event.startsWith("inquiry.") || event.startsWith("review.")) return "Customer Feedback";
  if (event.startsWith("seller.") || event.startsWith("portal_user.")) return "Users";
  if (event.startsWith("store.settings_")) return "Store Settings";
  if (event.startsWith("report.")) return "Reports";
  if (event.startsWith("sync.daily_sales.")) return "Sync";
  if (event === "account.password_reset" || (event.startsWith("account.") && role === "Unknown")) return "Customer";
  if (event.startsWith("account.password_") || event === "account.profile_updated") return "Users";
  return "Unknown";
}

function actionFor(event, details = "") {
  if (event === "account.sign_in") return "Signed in";
  if (event === "account.sign_out") return "Signed out";
  if (event === "account.password_changed") return "Password changed";
  if (event === "account.password_reset") return "Password reset";
  if (event === "account.profile_updated") return "Profile updated";
  if (event === "customer.walk_in_created") return "Customer added";
  if (event === "customer.account_enabled") return "Customer account enabled";
  if (event === "customer.account_suspended") return "Customer account suspended";
  if (event === "customer.account_auto_suspended") return "Customer account auto-suspended";
  if (event.startsWith("customer.account_")) return "Customer account updated";
  if (event === "walk_in_sale.saved") return "Walk-in sale saved";
  if (event === "order.status") return /\b(cancelled|canceled)\b/i.test(details) ? "Order cancelled" : "Order status changed";
  if (event === "order.cancelled_by_customer") return "Order cancelled";
  if (event === "order.courier_changed" || event === "order.delivery") return "Order delivery details updated";
  if (event === "payment.paymongo_expired") return "Payment expired";
  if (event === "payment.paymongo_paid") return "Payment confirmed";
  if (event === "inventory.stock_order_created") return "Stock order created";
  if (event === "inventory.stock_order_received") return "Stock order received";
  if (event === "inventory.stock_order_cancelled") return "Stock order cancelled";
  if (event === "inventory.supplier_created") return "Supplier added";
  if (event === "stock.received") return "Stock received";
  if (event === "product.created") return "Product added";
  if (event === "product.updated") return "Product edited";
  if (event === "product.archived") return "Product archived";
  if (event === "product.restored") return "Product restored";
  if (event === "inquiry.replied") return "Inquiry replied";
  if (event === "inquiry.updated") return /\bresolved\b/i.test(details) ? "Inquiry replied" : "Inquiry updated";
  if (event === "review.saved") return "Customer review saved";
  if (event === "seller.created") return "Staff added";
  if (event === "seller.activated") return "Staff activated";
  if (event === "seller.deactivated") return "Staff deactivated";
  if (event === "seller.password_reset") return "Staff password reset";
  if (event === "portal_user.updated") return "Staff edited";
  if (event === "store.settings_saved") return "Store settings saved";
  if (event === "report.exported") return "Report exported";
  if (event === "report.printed") return "Report printed";
  if (event.startsWith("sync.daily_sales.")) return "Daily sales sync";
  if (event === "olap.refreshed") return "Analytics refreshed";
  return "Unknown";
}

function redactSecrets(value) {
  return String(value ?? "")
    .replace(/\b(password|token|secret|api[_ -]?key|authorization|cookie)\b\s*[:=]\s*[^\s,;]+/gi, "$1=[redacted]")
    .slice(0, 500);
}

async function writeActivity(pool, actorId, eventValue, detailsValue = "", options = {}) {
  const event = String(eventValue || "unknown").slice(0, 120);
  const details = redactSecrets(detailsValue);
  const isSystem = options.system === true || SYSTEM_EVENTS.has(event);
  const [userRows] = actorId && !isSystem
    ? await pool.execute("SELECT full_name,account_type FROM public.users WHERE id=? LIMIT 1", [actorId])
    : [[]];
  const actor = userRows[0];
  const role = isSystem ? "System" : roleLabel(actor?.account_type);
  const person = isSystem ? "System" : String(actor?.full_name || options.personName || "Unknown").slice(0, 120);
  const module = ACTIVITY_MODULES.includes(options.module) ? options.module : moduleFor(event, role);
  const action = String(options.action || actionFor(event, details) || "Unknown").slice(0, 120);
  const result = redactSecrets(options.coveredPeriodResult ?? options.result ?? details ?? "Success") || "Success";
  await pool.execute(
    "INSERT INTO public.activity_logs (actor_user_id,event_type,details,person_name,actor_role,action,covered_period_result,module) VALUES (?,?,?,?,?,?,?,?)",
    [isSystem ? null : actorId || null, event, details, person, role, action, result.slice(0, 1000), module]
  );
}

async function loadActivity(pool, query = {}) {
  const rawPage = Number(query.page);
  const requestedPage = Number.isSafeInteger(rawPage) && rawPage > 0 ? rawPage : 1;
  const search = String(query.search || "").trim().slice(0, 120);
  const module = ACTIVITY_MODULES.includes(query.module) ? query.module : "";
  const role = ACTIVITY_ROLES.includes(query.role) ? query.role : "";
  const clauses = [];
  const params = [];
  if (search) {
    clauses.push("(action ILIKE ? OR person_name ILIKE ?)");
    params.push("%" + search + "%", "%" + search + "%");
  }
  if (module) { clauses.push("module=?"); params.push(module); }
  if (role) { clauses.push("actor_role=?"); params.push(role); }
  const where = clauses.length ? " WHERE " + clauses.join(" AND ") : "";
  const [countRows] = await pool.execute("SELECT COUNT(*)::int total FROM public.activity_logs" + where, params);
  const total = Number(countRows[0]?.total || 0);
  const pageSize = 30;
  const totalPages = Math.max(1, Math.ceil(total / pageSize));
  const page = Math.min(requestedPage, totalPages);
  const offset = (page - 1) * pageSize;
  const [rows] = await pool.execute(
    "SELECT person_name person,actor_role role,action,covered_period_result coveredPeriodResult,module,created_at createdAt " +
    "FROM public.activity_logs" + where + " ORDER BY created_at DESC,id DESC LIMIT ? OFFSET ?",
    [...params, pageSize, offset]
  );
  return {
    items: rows,
    filters: { search, module, role },
    options: { modules: [...ACTIVITY_MODULES], roles: [...ACTIVITY_ROLES], searchMaxLength: 120 },
    pagination: {
      page, pageSize, total, from: total ? offset + 1 : 0, to: total ? Math.min(offset + pageSize, total) : 0,
      hasPrevious: page > 1, hasNext: page < totalPages
    }
  };
}

module.exports = { ACTIVITY_MODULES, ACTIVITY_ROLES, writeActivity, loadActivity };
