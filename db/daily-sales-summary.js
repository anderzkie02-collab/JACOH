const ORGANIZATION_ID = 1;

function parseJson(value) {
  if (value && typeof value === "object") return value;
  if (typeof value === "string") {
    try { return JSON.parse(value); } catch { return null; }
  }
  return null;
}

async function sendDailySalesSummary(pool, { organizationId = ORGANIZATION_ID, summaryDate = null, trigger = "manual" } = {}) {
  const [rows] = await pool.execute(
    "SELECT public.send_daily_sales_summary(?::smallint,?::date,?) AS result",
    [organizationId, summaryDate, trigger]
  );
  return parseJson(rows[0]?.result) || { status: "failed", error: "The daily sales summary could not be read." };
}

async function latestSyncStatus(pool, organizationId = ORGANIZATION_ID) {
  const [rows] = await pool.execute(
    "SELECT summary_date::text summaryDate,started_at syncedStartedAt,finished_at syncedAt,status,error_message errorMessage " +
    "FROM public.daily_sales_sync_log WHERE organization_id=? ORDER BY started_at DESC,id DESC LIMIT 1",
    [organizationId]
  );
  const row = rows[0];
  if (!row) return null;
  return {
    summaryDate: String(row.summaryDate).slice(0, 10),
    syncedAt: row.syncedAt || row.syncedStartedAt,
    status: row.status,
    errorMessage: row.errorMessage || ""
  };
}

module.exports = { ORGANIZATION_ID, sendDailySalesSummary, latestSyncStatus };
