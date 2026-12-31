/**
 * RAHI ELITE Ultimate — isolated Cloudflare Worker migration entrypoint.
 * Business routes remain closed until their security and data rules are ported.
 */
const REQUIRED_TABLES = [
  "app_settings", "audit_logs", "branches", "business_documents",
  "idempotency_records", "portal_customers", "portal_requests",
  "role_permissions", "schema_migrations", "sessions", "travel_cases",
  "umrah_hajj_cases", "umrah_hajj_documents", "umrah_hajj_travelers", "users"
];

const json = (body, status = 200) => new Response(JSON.stringify(body), {
  status,
  headers: {
    "content-type": "application/json; charset=utf-8",
    "cache-control": "no-store, max-age=0",
    "x-content-type-options": "nosniff",
    "x-frame-options": "DENY",
    "referrer-policy": "no-referrer",
    "content-security-policy": "default-src 'none'; frame-ancestors 'none'"
  }
});

export default {
  async fetch(request, env) {
    const url = new URL(request.url);

    if (request.method === "GET" && url.pathname === "/api/health") {
      if (!env.DB) return json({
        ok: false, service: "rahi-elite-ultimate", database: "not_bound"
      }, 503);

      try {
        const tableRows = await env.DB.prepare(
          "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'"
        ).all();
        const actual = new Set((tableRows.results || []).map(row => row.name));
        const missingTables = REQUIRED_TABLES.filter(name => !actual.has(name));
        const owner = await env.DB.prepare(
          "SELECT COUNT(*) AS total FROM users WHERE role='owner' AND deleted_at IS NULL AND is_active=1"
        ).first();
        const fkIssue = await env.DB.prepare("PRAGMA foreign_key_check").first();

        if (missingTables.length || fkIssue) {
          return json({
            ok: false,
            service: "rahi-elite-ultimate",
            database: "schema_incomplete",
            missingTableCount: missingTables.length,
            foreignKeyIntegrity: fkIssue ? "failed" : "ok"
          }, 503);
        }

        return json({
          ok: true,
          service: "rahi-elite-ultimate",
          database: "ready",
          schema: "ready",
          ownerConfigured: Number(owner?.total || 0) > 0,
          mode: "staging-migration"
        });
      } catch {
        return json({
          ok: false, service: "rahi-elite-ultimate", database: "unavailable"
        }, 503);
      }
    }

    return json({ error: "Route not migrated yet" }, 404);
  }
};
