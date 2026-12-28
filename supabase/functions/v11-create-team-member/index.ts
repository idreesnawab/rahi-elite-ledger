import { createClient } from "npm:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};
const reply = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: cors });

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return reply(405, { error: "Method not allowed" });

  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader?.startsWith("Bearer ")) return reply(401, { error: "Sign-in required" });

    const url = Deno.env.get("SUPABASE_URL");
    const publishable = JSON.parse(Deno.env.get("SUPABASE_PUBLISHABLE_KEYS") || "{}").default;
    const secret = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") || "{}").default;
    if (!url || !publishable || !secret) return reply(500, { error: "Server configuration incomplete" });

    const caller = createClient(url, publishable, {
      global: { headers: { Authorization: authHeader } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: authData, error: authError } = await caller.auth.getUser();
    if (authError || !authData.user) return reply(401, { error: "Invalid session" });

    const { data: owner, error: ownerError } = await caller
      .from("profiles").select("role").eq("id", authData.user.id).maybeSingle();
    if (ownerError || owner?.role !== "owner") return reply(403, { error: "Owner permission required" });

    const body = await req.json();
    const email = String(body.email || "").trim().toLowerCase();
    const fullName = String(body.full_name || "").trim();
    const password = String(body.password || "");
    const role = String(body.role || "").toLowerCase();
    const branchId = String(body.branch_id || "");
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) return reply(400, { error: "Valid email required" });
    if (fullName.length < 2 || fullName.length > 100) return reply(400, { error: "Name must be 2–100 characters" });
    if (password.length < 12 || password.length > 128) return reply(400, { error: "Password must be 12–128 characters" });
    if (!["manager", "staff"].includes(role)) return reply(400, { error: "Role must be manager or staff" });
    if (!/^[0-9a-f-]{36}$/i.test(branchId)) return reply(400, { error: "Valid branch required" });

    const admin = createClient(url, secret, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: branch, error: branchError } = await admin.from("branches").select("id").eq("id", branchId).eq("is_active", true).maybeSingle();
    if (branchError || !branch) return reply(400, { error: "Active branch not found" });

    const { data: created, error: createError } = await admin.auth.admin.createUser({
      email, password, email_confirm: true, user_metadata: { full_name: fullName },
    });
    if (createError || !created.user) return reply(400, { error: createError?.message || "Could not create user" });

    const userId = created.user.id;
    const { error: profileError } = await admin.from("profiles").insert({ id: userId, full_name: fullName, role });
    if (profileError) {
      await admin.auth.admin.deleteUser(userId);
      return reply(500, { error: "Profile setup failed: " + profileError.message });
    }
    const { error: membershipError } = await admin.from("branch_memberships").insert({
      user_id: userId, branch_id: branchId, role, is_active: true,
    });
    if (membershipError) {
      await admin.from("profiles").delete().eq("id", userId);
      await admin.auth.admin.deleteUser(userId);
      return reply(500, { error: "Branch assignment failed: " + membershipError.message });
    }
    return reply(201, { success: true, user_id: userId, email, full_name: fullName, role, branch_id: branchId });
  } catch (_error) {
    return reply(500, { error: "Unexpected server error" });
  }
});
