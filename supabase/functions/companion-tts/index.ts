// Gemini text-to-speech for the companion's spoken replies.
// POST { text: string } -> { audio: <base64 WAV>, mime_type: "audio/wav", model }
// JWT verification stays on (default), like companion-chat: only signed-in users can call it.
const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const MODELS = ["gemini-3.8-flash-tts", "gemini-3.8-flash-lite-tts"];
// TTS used to record nothing, so voice cost was invisible in the admin numbers.
// These two rates are ESTIMATES until they are checked against the current
// Gemini price sheet; every call also stores the raw measurements (characters,
// audio bytes, seconds) so the cost can be recomputed from the rows themselves.
const TTS_USD_PER_1K_CHARS_ESTIMATE = 0.0001;
const TTS_USD_PER_SECOND_ESTIMATE = 0.00025;
// Gemini returns 16-bit mono PCM wrapped in WAV; this is the byte rate used to
// turn the returned audio size into seconds.
const WAV_BYTES_PER_SECOND = 48000;
const VOICE = Deno.env.get("TTS_VOICE") || "ar-eg-techagent-12";
// The voice is a native Egyptian Arabic voice from Gemini's Extended Voice Library
// (26-year-old male, conversational, warm). The voice carries the accent; the style stays short.
const STYLE = "casual, warm, friendly";
const MAX_CHARS = 700;

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  try {
    const body = await req.json();
    const text = (typeof body.text === "string" ? body.text : "").replace(/\s+/g, " ").trim().slice(0, MAX_CHARS);
    if (!text) return json({ error: "text is required" }, 400);
    const apiKey = Deno.env.get("GEMINI_API_KEY") || Deno.env.get("GOOGLE_API_KEY");
    if (!apiKey) return json({ error: "AI service is not configured" }, 500);

    const supaUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    let userId: string | null = null;
    if (supaUrl && serviceKey) {
      try {
        const callerJwt = (req.headers.get("authorization") ?? "").replace(/^Bearer\s+/i, "");
        if (callerJwt) {
          const ures = await fetch(`${supaUrl}/auth/v1/user`, {
            headers: { authorization: `Bearer ${callerJwt}`, apikey: serviceKey },
          });
          if (ures.ok) {
            const u = await ures.json();
            if (u && typeof u.id === "string") userId = u.id;
          }
        }
      } catch (_) { /* measuring must never break speech */ }
    }

    // Voice is a Pro feature. Spoken assistant replies and reminder calls both
    // come through here, so this is the single server-side gate for both.
    if (supaUrl && serviceKey) {
      const pro = await isProUser(supaUrl, serviceKey, userId);
      if (!pro) {
        return json({
          error: "pro_required",
          message: "الرد الصوتي ومكالمات التذكير في باقة فكرة Pro.",
        }, 402);
      }
    }

    const ttsStart = Date.now();
    let lastStatus = 0;
    for (const model of MODELS) {
      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), 12_000);
      const tModel = Date.now();
      try {
        const res = await fetch("https://generativelanguage.googleapis.com/v1beta/interactions", {
          method: "POST",
          headers: { "Content-Type": "application/json", "x-goog-api-key": apiKey },
          signal: controller.signal,
          body: JSON.stringify({
            model,
            input: [{
              type: "user_input",
              content: [{
                type: "text",
                text,
                annotations: [{ type: "speech_metadata", style: STYLE }],
              }],
            }],
            response_format: { type: "audio" },
            generation_config: { speech_config: [{ voice: VOICE }] },
            store: false,
          }),
        });
        lastStatus = res.status;
        if (!res.ok) {
          console.error("Gemini TTS rejected", model, res.status, (await res.text()).slice(0, 600));
          continue;
        }
        const data = await res.json();
        const audio = findAudio(data);
        if (!audio) {
          console.error("Gemini TTS returned no audio", model, JSON.stringify(data).slice(0, 400));
          continue;
        }
        // Sanity check: a real WAV starts with RIFF/WAVE and holds more than a blip of audio.
        const head = atob(audio.data.slice(0, 16));
        const isWav = head.startsWith("RIFF") && head.slice(8, 12) === "WAVE";
        const approxBytes = Math.floor(audio.data.length * 0.75);
        console.log("Gemini TTS ok", model, VOICE, "wav:", isWav, "bytes:", approxBytes);
        if ((audio.mime ?? "").includes("wav") && !isWav || approxBytes < 2000) {
          console.error("Gemini TTS audio failed sanity check", model, audio.mime, approxBytes);
          continue;
        }
        await logTtsUsage(
          supaUrl, serviceKey, userId, model, text.length, approxBytes,
          Date.now() - tModel, Date.now() - ttsStart,
        );
        return json({ audio: audio.data, mime_type: audio.mime || "audio/wav", model }, 200);
      } catch (e) {
        console.warn("Gemini TTS request failed", model, e);
      } finally {
        clearTimeout(timer);
      }
    }
    return json({ error: "TTS unavailable", upstream_status: lastStatus }, 502);
  } catch (error) {
    console.error("companion-tts failed:", error);
    return json({ error: "bad request" }, 400);
  }
});

// Pro check straight from the server-side entitlement table. Fails open on a
// lookup error: a database blip must never silence a paying subscriber.
async function isProUser(supaUrl: string, serviceKey: string, userId: string | null): Promise<boolean> {
  if (!userId) return false;
  try {
    const res = await fetch(
      `${supaUrl}/rest/v1/user_subscriptions?user_id=eq.${userId}&select=tier,expires_at&limit=1`,
      { headers: { apikey: serviceKey, authorization: `Bearer ${serviceKey}` } },
    );
    if (!res.ok) return true;
    const row = (await res.json())?.[0];
    const tier = typeof row?.tier === "string" ? row.tier : "free";
    const expMs = row?.expires_at ? new Date(row.expires_at).getTime() : null;
    return (tier === "pro" || tier === "founder_pro") && (expMs === null || expMs > Date.now());
  } catch (_) {
    return true;
  }
}

// One row per spoken reply in public.companion_usage, next to the chat turns.
// route = "tts" keeps it out of the message allowance (the turn that produced
// the speech already counts) while still feeding the admin monthly cost cap.
async function logTtsUsage(
  supaUrl: string,
  serviceKey: string,
  userId: string | null,
  model: string,
  chars: number,
  audioBytes: number,
  modelMs: number | null = null,
  serverMs: number | null = null,
): Promise<void> {
  const seconds = audioBytes / WAV_BYTES_PER_SECOND;
  const cost = (chars / 1000) * TTS_USD_PER_1K_CHARS_ESTIMATE + seconds * TTS_USD_PER_SECOND_ESTIMATE;
  // سطر واحد لكل صوت: منه يتعرف الصوت البطيء، وبنفس شكل سطر الدردشة.
  console.log(
    `FekraLatency route=tts model=${model} server_ms=${serverMs ?? "n/a"} model_ms=${modelMs ?? "n/a"} chars=${chars} audio_bytes=${audioBytes} est_seconds=${seconds.toFixed(2)} cost_usd=${cost.toFixed(7)} user=${userId ?? "anon"}`,
  );
  if (!supaUrl || !serviceKey) return;
  try {
    await fetch(`${supaUrl}/rest/v1/companion_usage`, {
      method: "POST",
      headers: {
        apikey: serviceKey,
        authorization: `Bearer ${serviceKey}`,
        "Content-Type": "application/json",
        Prefer: "return=minimal",
      },
      body: JSON.stringify({
        user_id: userId,
        model,
        route: "tts",
        is_voice: true,
        input_tokens: 0,
        output_tokens: 0,
        cost_usd: cost,
        usage_raw: {
          chars,
          ...(typeof (body as Record<string, unknown>).app_build === "string"
            ? { app_build: String((body as Record<string, unknown>).app_build).slice(0, 20) }
            : {}),
          audio_bytes: audioBytes,
          est_seconds: Number(seconds.toFixed(2)),
          model_ms: modelMs,
          server_ms: serverMs,
        },
      }),
    });
  } catch (e) { console.warn("tts usage log failed", e); }
}

// Finds the first base64 audio block anywhere in the response (steps[].content[].data).
function findAudio(node: unknown): { data: string; mime?: string } | null {
  if (!node || typeof node !== "object") return null;
  const o = node as Record<string, unknown>;
  if (typeof o.data === "string" && o.data.length > 100 && (o.type === "audio" || String(o.mime_type ?? "").startsWith("audio"))) {
    return { data: o.data, mime: typeof o.mime_type === "string" ? o.mime_type : undefined };
  }
  for (const v of Object.values(o)) {
    const found = Array.isArray(v) ? v.map(findAudio).find(Boolean) ?? null : findAudio(v);
    if (found) return found;
  }
  return null;
}

function json(body: Record<string, unknown>, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}
