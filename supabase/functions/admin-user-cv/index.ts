// رابط موقّت لملف الـ CV بتاع مستخدم، للأدمن بس.
//
// ليه فنكشن ومش رابط من التطبيق: المساحة خاصة وبوليسي التخزين بتسمح لكل
// مستخدم بملفاته هو بس. الأدمن مش استثناء، فمحدش يقدر يوقّع رابط لحد تاني
// من المتصفح. هنا بنتحقق إن اللي بيسأل أدمن (بنفس دالة admin_is_admin اللي
// كل لوحة الإدارة بتستخدمها) وبعدين بنوقّع الرابط بمفتاح الخدمة اللي موجود
// على السيرفر بس، وبيرجع للعميل رابط بينتهي في دقايق.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "content-type": "application/json" },
  });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const url = Deno.env.get("SUPABASE_URL")!;
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const authHeader = req.headers.get("Authorization") ?? "";
  if (!authHeader.startsWith("Bearer ")) return json({ error: "unauthorized" }, 401);

  // 1. مين اللي بيسأل؟ بنتحقق بالتوكن بتاعه هو، مش بمفتاح الخدمة.
  const asCaller = createClient(url, anonKey, {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false },
  });
  const { data: who, error: whoErr } = await asCaller.auth.getUser();
  if (whoErr || !who?.user) return json({ error: "unauthorized" }, 401);

  // 2. هل هو أدمن؟ نفس الحارس اللي الدوال التانية بتستخدمه.
  const { data: isAdmin, error: adminErr } = await asCaller.rpc("admin_is_admin");
  if (adminErr) return json({ error: "admin_check_failed" }, 500);
  if (isAdmin !== true) return json({ error: "not_admin" }, 403);

  // 3. مين المستخدم المطلوب؟ مساره لازم يبقى <uuid>/cv.pdf
  let body: { user_id?: string; seconds?: number };
  try {
    body = await req.json();
  } catch {
    return json({ error: "bad_json" }, 400);
  }
  const target = (body.user_id ?? "").trim();
  if (!/^[0-9a-f-]{36}$/i.test(target)) return json({ error: "bad_user" }, 400);

  const seconds = Math.min(Math.max(Number(body.seconds ?? 120), 30), 300);

  // 4. التوقيع بمفتاح الخدمة، على السيرفر بس، وبعد التحقق.
  const admin = createClient(url, serviceKey, { auth: { persistSession: false } });
  const path = `${target}/cv.pdf`;
  const { data: signed, error: signErr } = await admin.storage
    .from("profile-media")
    .createSignedUrl(path, seconds);

  if (signErr || !signed?.signedUrl) {
    return json({ error: "no_cv", detail: signErr?.message ?? null }, 404);
  }

  return json({ url: signed.signedUrl, expires_in: seconds });
});
