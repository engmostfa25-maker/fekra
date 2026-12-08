import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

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

// Deletes the calling user's auth record. All app tables reference auth.users
// with ON DELETE CASCADE, so their server-side data is removed with it.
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

  const admin = createClient(url, service);

  // Files first: the bucket keeps the avatar and the CV under the user's id, and
  // once the auth row is gone there is nothing left to list that folder by.
  // A storage failure must not block the deletion the user asked for, but it is
  // logged so it can be cleaned up by hand.
  try {
    const { data: objects, error: listError } = await admin.storage
      .from("profile-media")
      .list(data.user.id, { limit: 100 });
    if (listError) {
      console.warn("profile-media list failed", listError.message);
    } else if (objects && objects.length > 0) {
      const paths = objects.map((o: { name: string }) => `${data.user!.id}/${o.name}`);
      const { error: removeError } = await admin.storage.from("profile-media").remove(paths);
      if (removeError) console.warn("profile-media remove failed", removeError.message);
      else console.log("profile-media removed", paths.length);
    }
  } catch (e) {
    console.warn("profile-media cleanup threw", e);
  }

  const { error: delError } = await admin.auth.admin.deleteUser(data.user.id);
  if (delError) return json({ error: delError.message }, 500);
  return json({ ok: true });
});
