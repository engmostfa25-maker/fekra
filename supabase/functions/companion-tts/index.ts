// Gemini text-to-speech for the companion's spoken replies.
// POST { text: string } -> { audio: <base64 WAV>, mime_type: "audio/wav", model }
// JWT verification stays on (default), like companion-chat: only signed-in users can call it.
const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const MODELS = ["gemini-3.8-flash-tts", "gemini-3.8-flash-lite-tts"];
const VOICE = Deno.env.get("TTS_VOICE") || "Zubenelgenubi";
// One constant style for every reply. The user asked for a natural Cairo (Egyptian) delivery.
const STYLE =
  "Speak natural Egyptian Arabic in a casual Cairo dialect, warm and relaxed, like a friendly voice note between friends. Not Modern Standard Arabic, not formal.";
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

    let lastStatus = 0;
    for (const model of MODELS) {
      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), 12_000);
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
