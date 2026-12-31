/**
 * RAHI ELITE Ultimate — isolated Cloudflare Worker migration entrypoint.
 * This is deliberately a staging scaffold: business routes are not exposed
 * until their authentication, authorization, validation and D1 queries are ported.
 */
const json = (body, status = 200) => new Response(JSON.stringify(body), {
  status,
  headers: {
    "content-type": "application/json; charset=utf-8",
    "cache-control": "no-store",
    "x-content-type-options": "nosniff"
  }
});

export default {
  async fetch(request, env) {
    const url = new URL(request.url);

    if (request.method === "GET" && url.pathname === "/api/health") {
      if (!env.DB) return json({ ok: false, service: "rahi-elite-ultimate", database: "not_bound" }, 503);
      try {
        await env.DB.prepare("SELECT 1 AS ready").first();
        return json({ ok: true, service: "rahi-elite-ultimate", database: "ready", mode: "staging-migration" });
      } catch {
        return json({ ok: false, service: "rahi-elite-ultimate", database: "unavailable" }, 503);
      }
    }

    return json({ error: "Route not migrated yet" }, 404);
  }
};
