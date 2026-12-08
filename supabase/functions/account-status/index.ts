import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

// إيقاف الحساب مؤقتاً (مش حذف) وفك الإيقاف.
//
// pause  : المستخدم نفسه بيوقف حسابه لمدة يختارها. البان في auth بيقفل الدخول،
//          و user_limits.blocked بيوقف المساعد. البيانات كلها بتفضل مكانها.
// resume : الأدمن بس — بيشيل البان ويفك العلم، فالحساب يرجع زي ما كان.
const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

// المدد المسموحة بس، عشان مفيش حد يوقف حسابه سنين بالغلط.
const ALLOWED_DAYS = new Set([30, 90, 365]);

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const authHeader = req.headers.get("Authorization") ?? "";
  if (!authHeader) return json({ error: "Unauthorized" }, 401);

  const url = Deno.env.get("SUPABASE_URL")!;
  const anon = Deno.env.get("SUPABASE_ANON_KEY")!;
  const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

  const userClient = createClient(url, anon, { global: { headers: { Authorization: authHeader } } });
  const { data, error } = await userClient.auth.getUser();
  if (error || !data.user) return json({ error: "Unauthorized" }, 401);
  const caller = data.user;
  const admin = createClient(url, service);

  let body: Record<string, unknown> = {};
  try {
    body = await req.json();
  } catch (_) { /* an empty body is a bad request, handled below */ }
  const action = typeof body.action === "string" ? body.action : "";

  if (action === "pause") {
    const days = Number(body.days);
    if (!ALLOWED_DAYS.has(days)) return json({ error: "bad_days" }, 400);
    const until = new Date(Date.now() + days * 24 * 60 * 60 * 1000);

    const { error: banError } = await admin.auth.admin.updateUserById(caller.id, {
      ban_duration: `${days * 24}h`,
    });
    if (banError) return json({ error: banError.message }, 500);

    const { error: limitError } = await admin.from("user_limits").upsert({
      user_id: caller.id,
      blocked: true,
      note: `pause_until:${until.toISOString()}`,
      updated_at: new Date().toISOString(),
    }, { onConflict: "user_id" });
    if (limitError) return json({ error: limitError.message }, 500);

    return json({ ok: true, until: until.toISOString(), days });
  }

  if (action === "resume") {
    // الأدمن بس: التحقق من admin_users بنفس جلسة اللي بيطلب.
    const { data: isAdmin, error: guardError } = await userClient.rpc("admin_is_admin");
    if (guardError || isAdmin !== true) return json({ error: "not_admin" }, 403);

    const target = typeof body.user_id === "string" ? body.user_id : "";
    if (!target) return json({ error: "user_id_required" }, 400);

    const { error: unbanError } = await admin.auth.admin.updateUserById(target, {
      ban_duration: "none",
    });
    if (unbanError) return json({ error: unbanError.message }, 500);

    await admin.from("user_limits").upsert({
      user_id: target,
      blocked: false,
      note: null,
      updated_at: new Date().toISOString(),
    }, { onConflict: "user_id" });

    return json({ ok: true, resumed: target });
  }

  return json({ error: "unknown_action" }, 400);
});
