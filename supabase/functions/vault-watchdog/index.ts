// Vault watchdog: runs daily (pg_cron -> net.http_post with the service key).
// For each enabled vault_watch row:
//   1. inactive for inactivity_days -> email the OWNER a warning with a
//      one-tap cancel link (vault-cancel), mark warn_sent_at.
//   2. still inactive 7 days after the warning -> email the trusted contact
//      the vault summary, mark delivered_at.
// Any app activity (vault_ping / app open) resets the clock and cancels a
// pending delivery. Email goes through Resend; without RESEND_API_KEY the run
// logs and leaves rows untouched so nothing is ever "sent" silently.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const RESEND_KEY = Deno.env.get("RESEND_API_KEY");
const MAIL_FROM = Deno.env.get("VAULT_MAIL_FROM") || "فكرة <vault@resend.dev>";
const FUNCTIONS_BASE = Deno.env.get("SUPABASE_URL") + "/functions/v1";
const GRACE_DAYS = 7;

async function sendMail(to: string, subject: string, html: string): Promise<boolean> {
  if (!RESEND_KEY) {
    console.log("email provider not configured, would send to", to, ":", subject);
    return false;
  }
  const res = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: { Authorization: `Bearer ${RESEND_KEY}`, "Content-Type": "application/json" },
    body: JSON.stringify({ from: MAIL_FROM, to: [to], subject, html }),
  });
  if (!res.ok) {
    console.error("resend failed", res.status, (await res.text()).slice(0, 300));
    return false;
  }
  return true;
}

Deno.serve(async (req: Request) => {
  // Only the cron caller with the service key may run this.
  const auth = req.headers.get("authorization") || "";
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  if (auth !== `Bearer ${serviceKey}`) {
    return new Response(JSON.stringify({ error: "forbidden" }), { status: 403 });
  }

  const admin = createClient(
    Deno.env.get("SUPABASE_URL")!,
    serviceKey,
    { auth: { persistSession: false } },
  );

  const { data: rows, error } = await admin
    .from("vault_watch")
    .select("*")
    .eq("enabled", true)
    .is("delivered_at", null);
  if (error) {
    return new Response(JSON.stringify({ error: String(error) }), { status: 500 });
  }

  const now = Date.now();
  const results: Record<string, string> = {};

  for (const w of rows ?? []) {
    try {
      const inactiveDays = (now - new Date(w.last_activity_at).getTime()) / 86400000;
      if (inactiveDays < w.inactivity_days) continue;

      const { data: userData } = await admin.auth.admin.getUserById(w.user_id);
      const ownerEmail = userData?.user?.email;
      const cancelUrl = `${FUNCTIONS_BASE}/vault-cancel?user=${w.user_id}&token=${w.cancel_token}`;

      if (!w.warn_sent_at) {
        if (!ownerEmail) { results[w.user_id] = "no owner email"; continue; }
        const ok = await sendMail(
          ownerEmail,
          "فكرة: هل أنت بخير؟",
          `<div dir="rtl" style="font-family:sans-serif">
            <p>لاحظنا عدم نشاط في تطبيق فكرة منذ ${Math.floor(inactiveDays)} يوم.</p>
            <p>لو مرت ${GRACE_DAYS} أيام تانية من غير نشاط، هيتم إرسال ملخص الخزنة السرية لـ <b>${w.trusted_name}</b> (${w.trusted_email}).</p>
            <p>لإلغاء ذلك: افتح التطبيق، أو اضغط <a href="${cancelUrl}">هنا لإلغاء الإرسال</a>.</p>
          </div>`,
        );
        if (ok) {
          await admin.from("vault_watch").update({ warn_sent_at: new Date().toISOString() }).eq("user_id", w.user_id);
          results[w.user_id] = "warned";
        } else results[w.user_id] = "warn failed";
        continue;
      }

      const warnedDays = (now - new Date(w.warn_sent_at).getTime()) / 86400000;
      if (warnedDays < GRACE_DAYS) { results[w.user_id] = "in grace"; continue; }

      // Build the summary from the user's synced state.
      const { data: stateRow } = await admin
        .from("user_state")
        .select("state")
        .eq("user_id", w.user_id)
        .maybeSingle();
      const st = (stateRow?.state ?? {}) as Record<string, unknown>;
      const profile = (st.profile ?? {}) as Record<string, unknown>;
      const txs = (st.transactions ?? []) as Array<Record<string, unknown>>;
      const people = (st.people ?? []) as Array<Record<string, unknown>>;
      const goals = (st.goals ?? []) as Array<Record<string, unknown>>;

      const ok = await sendMail(
        w.trusted_email,
        "رسالة من تطبيق فكرة",
        `<div dir="rtl" style="font-family:sans-serif">
          <p>مرحباً ${w.trusted_name},</p>
          <p>أنت الشخص الموثوق في تطبيق فكرة لصاحب الحساب <b>${profile.fullName ?? ""}</b>. بعد ${w.inactivity_days} يوم من عدم النشاط و${GRACE_DAYS} أيام مهلة، هذا ملخص بياناته كما اتفق معك:</p>
          <ul>
            <li>عدد المعاملات المسجلة: ${txs.length}</li>
            <li>عدد الأشخاص/الديون: ${people.length}</li>
            <li>عدد الأهداف: ${goals.length}</li>
          </ul>
          <p>البيانات التفصيلية موجودة في حسابه السحابي وتحتاج وصوله القانوني.</p>
        </div>`,
      );
      if (ok) {
        await admin.from("vault_watch").update({ delivered_at: new Date().toISOString() }).eq("user_id", w.user_id);
        results[w.user_id] = "delivered";
      } else results[w.user_id] = "deliver failed";
    } catch (e) {
      results[w.user_id] = "error: " + String(e).slice(0, 120);
    }
  }

  return new Response(JSON.stringify({ ok: true, results }), {
    headers: { "Content-Type": "application/json" },
  });
});
