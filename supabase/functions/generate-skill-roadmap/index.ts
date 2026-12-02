// supabase/functions/generate-skill-roadmap/index.ts
// AI Skill & Career Learning Roadmap Generator for "Fekra" (فكرة)
// Powered by Gemini 2.5 Flash with Strict Structured Output Schema

import { GoogleGenAI, Type, Schema } from "npm:@google/genai";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

// Strict Structured Schema for Curriculum Generation
const responseSchema: Schema = {
  type: Type.OBJECT,
  properties: {
    skill_title: {
      type: Type.STRING,
      description: "عنوان المهارة بعد الصياغة الاحترافية بالعربية والإنجليزية",
    },
    summary: {
      type: Type.STRING,
      description: "نظرة عامة مشجعة وملهمة وموجزة عن مسار التعلم وخريطة الطريق",
    },
    current_level: {
      type: Type.STRING,
      enum: ["beginner", "intermediate", "advanced"],
    },
    daily_minutes: {
      type: Type.INTEGER,
      description: "الوقت اليومي المخصص للمذاكرة بالدقائق",
    },
    target_weeks: {
      type: Type.INTEGER,
      description: "المدة الزمنية الإجمالية للمسار بالأسابيع",
    },
    weeks: {
      type: Type.ARRAY,
      description: "مراحل المسار مقسمة أسبوعياً وفق وتيرة المذاكرة المحددة",
      items: {
        type: Type.OBJECT,
        properties: {
          week_number: { type: Type.INTEGER },
          week_goal: {
            type: Type.STRING,
            description: "الهدف التعليمي الأساسي الذي سيتقنه المستخدم في نهاية هذا الأسبوع",
          },
          weekly_project: {
            type: Type.STRING,
            description: "تطبيق عملي حقيقي (Mini-Project) يُبنى خطوة بخطوة خلال الأسبوع لترسيخ التعلم بالتطبيق",
          },
          review_questions: {
            type: Type.ARRAY,
            description: "3 أسئلة مراجعة واختبار ذاتي سريعة لتثبيت فهم مفاهيم الأسبوع",
            items: { type: Type.STRING },
          },
          steps: {
            type: Type.ARRAY,
            description: "الخطوات والمهام اليومية المحددة والمباشرة لهذا الأسبوع",
            items: {
              type: Type.OBJECT,
              properties: {
                step_order: { type: Type.INTEGER },
                title: { type: Type.STRING, description: "عنوان المهمة أو الدرس اليومي" },
                description: {
                  type: Type.STRING,
                  description: "شرح عملي ومبسط لما يجب فعله وكتابته أو تطبيقه اليوم",
                },
                resource_platform: {
                  type: Type.STRING,
                  enum: ["YouTube", "Maharah-Tech", "Coursera", "FreeCodeCamp", "Docs"],
                  description: "المنصة الأكثر ملاءمة للبحث عن مصدر التعلم المجاني الموصى به",
                },
                resource_search_query: {
                  type: Type.STRING,
                  description: "نص البحث الدقيق والصحيح على المنصة (بدون روابط وهمية معطوبة)",
                },
                estimated_minutes: { type: Type.INTEGER, description: "المدة المتوقعة للدراسة اليوم" },
              },
              required: [
                "step_order",
                "title",
                "description",
                "resource_platform",
                "resource_search_query",
                "estimated_minutes",
              ],
            },
          },
        },
        required: ["week_number", "week_goal", "weekly_project", "review_questions", "steps"],
      },
    },
  },
  required: ["skill_title", "summary", "current_level", "daily_minutes", "target_weeks", "weeks"],
};

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const geminiApiKey = Deno.env.get("GEMINI_API_KEY") || Deno.env.get("GOOGLE_API_KEY");
    if (!geminiApiKey) {
      return new Response(
        JSON.stringify({
          error: "GEMINI_API_KEY is not configured in Supabase Secrets.",
        }),
        { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const ai = new GoogleGenAI({ apiKey: geminiApiKey });

    const requestBody = await req.json().catch(() => ({}));
    const skillTitle = requestBody.skill_title || "تطوير تطبيقات الموبايل";
    const currentLevel = requestBody.current_level || "beginner";
    const dailyMinutes = Number(requestBody.daily_minutes) || 60;
    const targetWeeks = Number(requestBody.target_weeks) || 4;
    const customCourseUrl = requestBody.custom_course_url || null;

    const systemInstruction = `
أنت خبير بناء المسارات المهنية والتعليمية الذكي في تطبيق "فكرة" (Fekra OS).
مهمتك تصميم خطة وخارطة طريق عملية (Roadmap) دقيقة وعملية 100% لتعلم واحتراف المهارة المطلوبة.

قواعد صارمة لبناء المسار:
1. المهارة: "${skillTitle}".
2. المستوى الحالي للمتعلم: "${currentLevel}".
3. وقت التعلم اليومي: ${dailyMinutes} دقيقة يومياً.
4. مدة المسار: ${targetWeeks} أسابيع.
5. لا تنظير ولا حشو: قسّم المهارة إلى خطوات يومية محددة وقابلة للتنفيذ المباشر وفق الوقت المتاح (${dailyMinutes} دقيقة/يوم).
6. التعلم بالتطبيق العملي (Learn by Building): يجب أن يحتوي كل أسبوع على (تطبيق عملي حقيقي / weekly_project) يقوم المتعلم ببنائه بأيديه.
7. منصات ومصادر التعلم:
   - رشّح أفضل المنصات المتاحة والمجانية: YouTube, Maharah-Tech (مبادرة وزارة الاتصالات المصرية), FreeCodeCamp, Coursera, Docs.
   - احذر تماماً من توليد روابط عميقة مكسورة (No broken URLs). بدلاً من ذلك، اكتب نص بحث دقيق جداً (resource_search_query) يستطيع التطبيق فتحه تلقائياً في خانة بحث المنصة (مثال: "Flutter Riverpod 2 architecture tutorial arabic").
8. 3 أسئلة مراجعة وتثبيت فهم (review_questions) في نهاية كل أسبوع للتأكد من استيعاب أهم المفاهيم.
9. اللغة: لغة عربية مصرية راقية ومحفزة مع المصطلحات التقنية الإنجليزية الشائعة بدقة.
${customCourseUrl ? `ملاحظة: المستخدم أرفق رابط دورة/قائمة تشغيل محددة: ${customCourseUrl}. قم بتنسيق الخطوات وفق محتوى هذا الرابط إن أمكن.` : ""}
`;

    const userPrompt = `
قم بإنشاء خطة دراسية تفصيلية واحترافية وفق القواعد أعلاه للمهارة التالية:
• المهارة: ${skillTitle}
• المستوى: ${currentLevel}
• المدة: ${targetWeeks} أسابيع (${dailyMinutes} دقيقة يومياً)
`;

    const response = await ai.models.generateContent({
      model: "gemini-2.5-flash",
      contents: [
        {
          role: "user",
          parts: [{ text: userPrompt }],
        },
      ],
      config: {
        systemInstruction: systemInstruction,
        temperature: 0.3,
        responseMimeType: "application/json",
        responseSchema: responseSchema,
      },
    });

    const outputText = response.text?.trim() || "{}";
    const parsedData = JSON.parse(outputText);

    return new Response(JSON.stringify({ success: true, data: parsedData }), {
      headers: { ...corsHeaders, "Content-Type": "application/json" },
      status: 200,
    });
  } catch (error: any) {
    console.error("Error generating skill roadmap:", error);
    return new Response(
      JSON.stringify({
        success: false,
        error: error.message || "Failed to generate skill roadmap via Gemini 2.5 Flash",
      }),
      {
        headers: { ...corsHeaders, "Content-Type": "application/json" },
        status: 500,
      }
    );
  }
});
