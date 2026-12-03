// vault-cancel?user=<id>&token=<uuid> — the one-tap cancel link from the
// warning email. Resets the inactivity clock and clears any pending warning
// or delivery. Deploy with --no-verify-jwt: it is a public link, authorized
// by the unguessable per-user token, not a session.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

function page(title: string, body: string): Response {
  return new Response(
    `<!doctype html><html dir="rtl" lang="ar"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${title}</title></head>
     <body style="font-family:sans-serif;text-align:center;padding:48px 16px">
       <h2>${title}</h2><p>${body}</p>
     </body></html>`,
    { headers: { "Content-Type": "text/html; charset=utf-8" } },
  );
}

Deno.serve(async (req: Request) => {
  const url = new URL(req.url);
  const user = url.searchParams.get("user") || "";
  const token = url.searchParams.get("token") || "";
  if (!user || !token) {
    return page("رابط غير مكتمل", "الرابط ده ناقص بيانات. اتأكد إنك فتحت الرابط كامل من الإيميل.");
  }

  const admin = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    { auth: { persistSession: false } },
  );

  const { data: row } = await admin
    .from("vault_watch")
    .select("user_id, cancel_token")
    .eq("user_id", user)
    .maybeSingle();

  if (!row || row.cancel_token !== token) {
    return page("رابط غير صالح", "رابط الإلغاء ده مش صالح أو اتغير. افتح التطبيق لإلغاء الإرسال.");
  }

  const { error } = await admin
    .from("vault_watch")
    .update({
      last_activity_at: new Date().toISOString(),
      warn_sent_at: null,
      delivered_at: null,
      // rotate the token so an old leaked link stops working
      cancel_token: crypto.randomUUID(),
    })
    .eq("user_id", user);

  if (error) {
    return page("حصلت مشكلة", "مقدرناش نسجل الإلغاء دلوقتي. جرّب تاني أو افتح التطبيق.");
  }
  return page("تم الإلغاء ✅", "اتلغى إرسال تقرير الخزنة السرية، واتصفر عدّاد عدم النشاط. فتحك للتطبيق بيعمل نفس الإلغاء تلقائياً.");
});
