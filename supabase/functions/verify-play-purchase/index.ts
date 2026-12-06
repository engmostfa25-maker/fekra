import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

// Verifies a Google Play subscription purchase token and sets the user's tier.
// Required secrets (supabase secrets set ...):
//   GOOGLE_SERVICE_ACCOUNT_JSON  service-account key with Play "View financial data" + "Manage orders" access
//   PLAY_PACKAGE_NAME            the app's applicationId in Play Console

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (b: unknown, s = 200) =>
  new Response(JSON.stringify(b), { status: s, headers: { ...corsHeaders, "Content-Type": "application/json" } });

const ALLOWED = new Set(["fekra_pro_monthly", "fekra_pro_annual"]);

function b64url(input: ArrayBuffer | string) {
  const bytes = typeof input === "string" ? new TextEncoder().encode(input) : new Uint8Array(input);
  let s = "";
  bytes.forEach((b) => (s += String.fromCharCode(b)));
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

async function googleAccessToken(sa: { client_email: string; private_key: string }) {
  const now = Math.floor(Date.now() / 1000);
  const header = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claim = b64url(JSON.stringify({
    iss: sa.client_email,
    scope: "https://www.googleapis.com/auth/androidpublisher",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  }));
  const pem = sa.private_key.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey("pkcs8", der, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]);
  const sig = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(`${header}.${claim}`));
  const jwt = `${header}.${claim}.${b64url(sig)}`;
  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion: jwt }),
  });
  const data = await res.json();
  if (!data.access_token) throw new Error("google auth failed");
  return data.access_token as string;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const authHeader = req.headers.get("Authorization") ?? "";
  const url = Deno.env.get("SUPABASE_URL")!;
  const userClient = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, { global: { headers: { Authorization: authHeader } } });
  const { data: u, error: uErr } = await userClient.auth.getUser();
  if (uErr || !u.user) return json({ error: "Unauthorized" }, 401);

  const { productId, purchaseToken } = await req.json().catch(() => ({}));
  if (!ALLOWED.has(productId) || typeof purchaseToken !== "string" || !purchaseToken) {
    return json({ error: "Bad request" }, 400);
  }

  try {
    const sa = JSON.parse(Deno.env.get("GOOGLE_SERVICE_ACCOUNT_JSON")!);
    const pkg = Deno.env.get("PLAY_PACKAGE_NAME")!;
    const token = await googleAccessToken(sa);
    const r = await fetch(
      `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${pkg}/purchases/subscriptionsv2/tokens/${encodeURIComponent(purchaseToken)}`,
      { headers: { Authorization: `Bearer ${token}` } },
    );
    if (!r.ok) return json({ active: false, error: "play lookup failed" }, 200);
    const sub = await r.json();
    const state: string = sub.subscriptionState ?? "";
    const active = state === "SUBSCRIPTION_STATE_ACTIVE" || state === "SUBSCRIPTION_STATE_IN_GRACE_PERIOD";
    const expiry: string | null = sub.lineItems?.[0]?.expiryTime ?? null;

    const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
    if (active) {
      // Acknowledge so Play does not refund the purchase.
      if (sub.acknowledgementState === "ACKNOWLEDGEMENT_STATE_PENDING") {
        await fetch(
          `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${pkg}/purchases/subscriptions/${productId}/tokens/${encodeURIComponent(purchaseToken)}:acknowledge`,
          { method: "POST", headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" }, body: "{}" },
        );
      }
      const { data: existing } = await admin
        .from("user_subscriptions")
        .select("admin_override")
        .eq("user_id", u.user.id)
        .maybeSingle();
      if (!existing?.admin_override) {
        await admin.from("user_subscriptions").upsert({
          user_id: u.user.id,
          tier: "pro",
          expires_at: expiry,
          source: "play",
          plan_interval: productId === "fekra_pro_annual" ? "yearly" : "monthly",
          admin_override: false,
          updated_at: new Date().toISOString(),
        });
      }
    } else {
      // Play says the subscription is no longer active: drop Pro unless an admin overrode it.
      const { data: existing } = await admin
        .from("user_subscriptions")
        .select("admin_override,source")
        .eq("user_id", u.user.id)
        .maybeSingle();
      if (existing && existing.source === "play" && !existing.admin_override) {
        await admin
          .from("user_subscriptions")
          .update({ tier: "free", updated_at: new Date().toISOString() })
          .eq("user_id", u.user.id);
      }
    }
    return json({ active, expiresAt: expiry });
  } catch (e) {
    return json({ active: false, error: String(e) }, 500);
  }
});
