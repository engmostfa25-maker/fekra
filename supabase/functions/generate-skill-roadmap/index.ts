// supabase/functions/generate-skill-roadmap/index.ts
// Learning roadmap generator for "Fekra". Built for minimum cost:
// lite model, short prompt, compact JSON, one call per plan (the app stores
// the plan locally). Output is expanded to the app's existing roadmap shape
// here, so the client needs no change. Videos stay YouTube search links.

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const MODEL = "gemini-3.5-flash-lite";

const compactSchema = {
  type: "object",
  properties: {
    title: { type: "string" },
    weeks: {
      type: "array",
      items: {
        type: "object",
        properties: {
          g: { type: "string" }, // week goal
          p: { type: "string" }, // mini project
          s: {
            type: "array",
            items: {
              type: "object",
              properties: {
                t: { type: "string" }, // step title
                d: { type: "string" }, // one short sentence
                q: { type: "string" }, // YouTube search query
              },
              required: ["t", "d", "q"],
            },
          },
        },
        required: ["g", "p", "s"],
      },
    },
  },
  required: ["title", "weeks"],
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  try {
    const apiKey = Deno.env.get("GEMINI_API_KEY") || Deno.env.get("GOOGLE_API_KEY");
    if (!apiKey) return json({ success: false, error: "GEMINI_API_KEY is not configured." }, 500);

    // Signed-in users only, so anonymous callers cannot spend tokens.
    const supaUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    const jwt = (req.headers.get("authorization") ?? "").replace(/^Bearer\s+/i, "");
    let userId = "";
    if (jwt && supaUrl && serviceKey) {
      const ures = await fetch(`${supaUrl}/auth/v1/user`, {
        headers: { authorization: `Bearer ${jwt}`, apikey: serviceKey },
      }).catch(() => undefined);
      if (ures?.ok) {
        const u = await ures.json();
        if (u && typeof u.id === "string") userId = u.id;
      }
    }
    if (!userId) return json({ success: false, error: "sign in required" }, 401);

    // The AI roadmap is a Pro feature. Free users keep the on-device plan, which
    // the app builds itself, so this only turns off the model call.
    const proRes = await fetch(
      `${supaUrl}/rest/v1/user_subscriptions?user_id=eq.${userId}&select=tier,expires_at&limit=1`,
      { headers: { apikey: serviceKey, authorization: `Bearer ${serviceKey}` } },
    ).catch(() => undefined);
    if (proRes?.ok) {
      const row = (await proRes.json())?.[0];
      const tier = typeof row?.tier === "string" ? row.tier : "free";
      const expMs = row?.expires_at ? new Date(row.expires_at).getTime() : null;
      const pro = (tier === "pro" || tier === "founder_pro") && (expMs === null || expMs > Date.now());
      if (!pro) {
        return json({
          success: false,
          error: "pro_required",
          message: "خارطة المهارات بالذكاء الاصطناعي في باقة فكرة Pro.",
        }, 402);
      }
    }

    const body = await req.json().catch(() => ({}));
    const skill = String(body.skill_title ?? "").trim().slice(0, 80) || "Flutter";
    const level = ["beginner", "intermediate", "advanced"].includes(body.current_level)
      ? body.current_level
      : "beginner";
    const minutes = Math.min(240, Math.max(15, Number(body.daily_minutes) || 60));
    const weeks = Math.min(8, Math.max(1, Number(body.target_weeks) || 4));
    const perWeek = minutes >= 45 ? 5 : 4;
    const totalSteps = weeks * perWeek;
    const course = typeof body.custom_course_url === "string" ? body.custom_course_url.slice(0, 200) : "";
    // Who the plan is for. Empty means behave exactly as before: no extra words
    // in the prompt, same size and token budget.
    const specialization = typeof body.specialization === "string" ? body.specialization.trim().slice(0, 60) : "";
    const goal = typeof body.goal === "string" ? body.goal.trim().slice(0, 80) : "";

    // Short prompt. Output budget is capped by step count.
    const prompt =
      `خطة تعلم "${skill}" (${level}) في ${weeks} أسابيع، ${perWeek} خطوات في الأسبوع، ${minutes} دقيقة يوميا. ` +
      (specialization
        ? `صاحب الخطة شغله أو دراسته: ${specialization}. خلي كل الأمثلة والتمارين والمشروع الأسبوعي من جوه ${specialization} نفسه، مش أمثلة عامة، وكأنه هو اللي بيطبق. `
        : "") +
      (goal ? `اللي عايز يوصله: ${goal}. ` : "") +
      `مصري مختصر. كل خطوة: عنوان قصير t، جملة واحدة قصيرة d، وعبارة بحث يوتيوب q. ` +
      `لكل أسبوع هدف g ومشروع صغير p (كلمات قليلة).` +
      (course ? ` المصدر المفضل: ${course}` : "");

    const maxOut = Math.min(3500, 160 + totalSteps * 90);
    const call = async () => {
      const ctl = new AbortController();
      const timer = setTimeout(() => ctl.abort(), 30_000);
      try {
        return await fetch("https://generativelanguage.googleapis.com/v1beta/interactions", {
          method: "POST",
          headers: { "Content-Type": "application/json", "x-goog-api-key": apiKey },
          signal: ctl.signal,
          body: JSON.stringify({
            model: MODEL,
            input: prompt,
            store: false,
            response_format: { type: "text", mime_type: "application/json", schema: compactSchema },
            generation_config: { temperature: 0.4, max_output_tokens: maxOut },
          }),
        });
      } catch (_) {
        return undefined;
      } finally {
        clearTimeout(timer);
      }
    };

    let res = await call();
    if (!res || res.status === 429 || res.status === 503) {
      await new Promise((r) => setTimeout(r, 600));
      res = await call();
    }
    if (!res?.ok) {
      console.error("roadmap gemini failed", res?.status, (await res?.text() ?? "").slice(0, 500));
      return json({ success: false, error: "generation failed" }, 502);
    }
    const result = await res.json();
    const text: string = (result?.steps ?? [])
      .filter((s: { type?: string }) => s.type === "model_output")
      .flatMap((s: { content?: Array<{ type?: string; text?: string }> }) => s.content ?? [])
      .filter((p: { type?: string }) => p.type === "text")
      .map((p: { text?: string }) => p.text ?? "")
      .join("");
    const compact = JSON.parse(text || "{}");
    if (!Array.isArray(compact.weeks) || compact.weeks.length === 0) {
      return json({ success: false, error: "empty plan" }, 502);
    }

    const usage = result?.usage ?? null;
    const inTok = Number(usage?.total_input_tokens ?? 0) || 0;
    const outTok = Number(usage?.total_output_tokens ?? 0) || 0;
    const cost = inTok * 0.30 / 1e6 + outTok * 2.50 / 1e6;
    console.log(`roadmap-usage model=${MODEL} user=${userId} in=${inTok} out=${outTok} cost_usd=${cost.toFixed(6)}`);

    const data = {
      skill_title: String(compact.title ?? skill).slice(0, 120),
      summary: "",
      current_level: level,
      daily_minutes: minutes,
      target_weeks: weeks,
      weeks: compact.weeks.slice(0, weeks).map((w: { g?: string; p?: string; s?: Array<{ t?: string; d?: string; q?: string }> }, i: number) => ({
        week_number: i + 1,
        week_goal: String(w.g ?? ""),
        weekly_project: String(w.p ?? ""),
        review_questions: [],
        steps: (w.s ?? []).slice(0, perWeek).map((s, j) => ({
          step_order: j + 1,
          title: String(s.t ?? "").slice(0, 120),
          description: String(s.d ?? "").slice(0, 240),
          resource_platform: "YouTube",
          resource_search_query: String(s.q ?? s.t ?? "").slice(0, 120),
          estimated_minutes: minutes,
        })),
      })),
    };
    return json({ success: true, data });
  } catch (error) {
    console.error("generate-skill-roadmap error", error);
    return json({ success: false, error: "failed" }, 500);
  }
});
