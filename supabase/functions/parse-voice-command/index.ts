// supabase/functions/parse-voice-command/index.ts
// Production Multi-Intent NLU Parser for "Fekra" (فكرة)
// Powered by Gemini 2.5 Flash with Strict Structured Output

import { GoogleGenAI, Type, Schema } from "npm:@google/genai";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

// Strict Structured Schema according to Fekra specification 3.C
const responseSchema: Schema = {
  type: Type.OBJECT,
  properties: {
    transcribed_text: {
      type: Type.STRING,
      description: "النص الحرفي لما قاله أو كتبه المستخدم، مع تصحيح الأخطاء الإملائية والفرانكو إن وجد",
    },
    events: {
      type: Type.ARRAY,
      description: "المواعيد، الحصص المدرسية، المحاضرات، جلسات المذاكرة، أو الأنشطة العامة",
      items: {
        type: Type.OBJECT,
        properties: {
          title: { type: Type.STRING, description: "عنوان الحدث أو الحصة أو الميعاد" },
          category: {
            type: Type.STRING,
            enum: ["appointment", "class_lesson", "study_session", "career_skill", "general"],
          },
          subject_name: { type: Type.STRING, description: "اسم المادة الدراسية إن وجدت مثل فيزياء، رياضيات، كيمياء" },
          instructor_or_place: { type: Type.STRING, description: "اسم الأستاذ، السنتر، العيادة، أو مكان اللقاء — بس لو المستخدم ذكره. لو مذكرش مكان، سيب الحقل فاضي ومتخترعش عيادة ولا سنتر" },
          start_time: { type: Type.STRING, description: "تاريخ ووقت البدء بصيغة ISO 8601" },
          duration_minutes: { type: Type.INTEGER, description: "المدة بالدقائق، بس لو المستخدم قالها بنفسه («ساعة» = 60، «نص ساعة» = 30، «ساعتين» = 120). لو مذكرش مدة، سيب الحقل فاضي خالص ومتحطش أي رقم افتراضي" },
          reminder_type: {
            type: Type.STRING,
            enum: ["voice_call", "notification"],
            description: "اختر voice_call للمواعيد الهامة والشغل والعيادات والحصص والدروس أو لو طلب رن عليا، و notification للملاحظات العامة",
          },
        },
        required: ["title", "category", "start_time"],
      },
    },
    transactions: {
      type: Type.ARRAY,
      description: "المعاملات المالية المباشرة (مصروفات شخصية أو إيرادات)",
      items: {
        type: Type.OBJECT,
        properties: {
          type: { type: Type.STRING, enum: ["income", "expense"] },
          amount: { type: Type.NUMBER, description: "قيمة المبلغ المالي" },
          category: { type: Type.STRING, description: "تصنيف المصروف أو الإيراد (طعام، مواصلات، دراسة، عمل)" },
          note: { type: Type.STRING, description: "وصف أو بيان المعاملة" },
          transaction_date: { type: Type.STRING, description: "تاريخ ووقت المعاملة بصيغة ISO 8601" },
        },
        required: ["type", "amount", "category", "note"],
      },
    },
    intent_type: {
      type: Type.STRING,
      enum: ["general_command", "skill_plan_request", "query_summary"],
      description:
        "اختر query_summary إذا كان المستخدم يسأل عن جدول يومه أو مصاريفه أو ديونه أو مهاراته، أو skill_plan_request إذا طلب خطة تعلم مهارة، وإلا general_command",
    },
    query_scope: {
      type: Type.STRING,
      enum: ["today", "this_week", "debts", "budget", "skills", "general"],
      description: "نطاق الاستعلام عند اختيار query_summary",
    },
    reply_message: {
      type: Type.STRING,
      description:
        "رد مختصر وودود بالعامية المصرية يجيب على سؤال المستخدم بالاعتماد حصرياً على local_context دون اختلاق أي مواعيد أو أرقام",
    },
    skill_plan_request: {
      type: Type.OBJECT,
      description: "بيانات طلب خطة التعلم والمهارة",
      properties: {
        skill_title: { type: Type.STRING, description: "اسم المهارة أو الكورس المطلوب" },
        daily_minutes: { type: Type.INTEGER, description: "عدد دقائق المذاكرة اليومية (الافتراضي 60 دقيقة)" },
        current_level: { type: Type.STRING, enum: ["beginner", "intermediate", "advanced"] },
        preferred_anchor: { type: Type.STRING, description: "وقت المذاكرة المفضل (مثل بعد العشاء أو الصباح)" },
      },
      required: ["skill_title", "daily_minutes"],
    },
    debts: {
      type: Type.ARRAY,
      description: "سجل ديون وحسابات الأشخاص والمعارف (لك عنده، عليك له، سداد)",
      items: {
        type: Type.OBJECT,
        properties: {
          person_name: { type: Type.STRING, description: "اسم الشخص الكامل أو الأول كما ذكره المستخدم" },
          direction: {
            type: Type.STRING,
            enum: ["lent_to_them", "borrowed_from_them", "repayment_received", "repayment_paid"],
            description: "lent_to_them (أنا سلفته/ليا عنده)، borrowed_from_them (هو سلفني/عليا ليه)، repayment_received (سددلي فلوسي)، repayment_paid (سددتله فلوسه)",
          },
          amount: { type: Type.NUMBER, description: "المبلغ المالي للمعاملة" },
          due_date: { type: Type.STRING, description: "موعد السداد المتوقع بصيغة ISO 8601 أو فارغ" },
          note: { type: Type.STRING, description: "العملية نفسها من غير الوضع: سبب الدين أو وصفه" },
          situation_mark: { type: Type.STRING, description: "الوضع اللي حصلت فيه العملية لو مذكور (قاعدين على القهوة، قدام السوبر ماركت)، من غير اسم الشخص أو المبلغ، وفاضي لو مش مذكور" },
        },
        required: ["person_name", "direction", "amount"],
      },
    },
  },
  required: ["transcribed_text", "events", "transactions", "debts"],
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
          error: "GEMINI_API_KEY is not set in Supabase Secrets. Please set it using: supabase secrets set GEMINI_API_KEY=...",
        }),
        { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const ai = new GoogleGenAI({ apiKey: geminiApiKey });

    let rawText: string | null = null;
    let audioFile: File | null = null;
    let audioBase64: string | null = null;
    let audioMimeType = "audio/mp4";
    let currentDatetime = new Date().toISOString();
    let timezone = "Africa/Cairo";
    let knownPeople: string[] = [];
    let knownCategories: string[] = [];
    let prayerTimes: Record<string, string> | null = null;
    let localContext: Record<string, unknown> | null = null;

    const contentType = req.headers.get("content-type") || "";

    if (contentType.includes("multipart/form-data")) {
      const formData = await req.formData();
      audioFile = formData.get("audio") as File | null;
      rawText = formData.get("text") as string | null;
      if (formData.get("current_datetime")) {
        currentDatetime = formData.get("current_datetime") as string;
      }
      if (formData.get("timezone")) {
        timezone = formData.get("timezone") as string;
      }
      if (formData.get("known_people")) {
        try {
          knownPeople = JSON.parse(formData.get("known_people") as string);
        } catch (_) {}
      }
      if (formData.get("categories")) {
        try {
          knownCategories = JSON.parse(formData.get("categories") as string);
        } catch (_) {}
      }
      if (formData.get("prayer_times")) {
        try {
          prayerTimes = JSON.parse(formData.get("prayer_times") as string);
        } catch (_) {}
      }
      if (formData.get("local_context")) {
        try {
          localContext = JSON.parse(formData.get("local_context") as string);
        } catch (_) {}
      }
    } else if (contentType.includes("application/json")) {
      const jsonBody = await req.json();
      rawText = jsonBody.text || null;
      if (jsonBody.audio_base64) audioBase64 = jsonBody.audio_base64;
      if (jsonBody.audio_mime_type) audioMimeType = jsonBody.audio_mime_type;
      if (jsonBody.current_datetime) currentDatetime = jsonBody.current_datetime;
      if (jsonBody.timezone) timezone = jsonBody.timezone;
      if (jsonBody.known_people) knownPeople = jsonBody.known_people;
      if (jsonBody.categories) knownCategories = jsonBody.categories;
      if (jsonBody.prayer_times) prayerTimes = jsonBody.prayer_times;
      if (jsonBody.local_context) localContext = jsonBody.local_context;
    }

    if (!rawText && !audioFile && !audioBase64) {
      return new Response(
        JSON.stringify({ error: "Missing audio file or text input payload." }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const systemInstruction = `
أنت المحرك الذكي الأساسي لتحليل النوايا وفهم اللغة العربية الطبيعية (Multi-Intent NLU Engine) لتطبيق "فكرة" (Fekra) في مصر.
تطبيق "فكرة" هو المساعد الشخصي للطالب والمهني المصري لتنظيم الحياة، المذاكرة، الدروس، المصاريف، وديون المعارف.

### القواعد الصارمة والتعامل مع اللهجة المصرية والفرانكو:
1. **معالجة العامية والأخطاء الإملائية والفرانكو:**
   - المستخدم قد يتحدث بعامية مصرية سريعة، أو يكتب فرانكو-عرب (مثل "3andi dars el sa3a 5 w 3ali leeh 500 geneh" أو "3leya le ahmed 200").
   - قم بتصحيح وتطبيع النص في "transcribed_text" باللغة العربية الواضحة.
2. **تصنيف ديون الأشخاص (Debts):**
   - "ليا عنده" / "ليه عليا" / "سلفته" / "فلان استلف مني" / "فلان عليه ليا" -> direction = "lent_to_them".
   - "عليا ليه" / "استلفت منه" / "عليا لفلان" / "هو اداني سلفة" -> direction = "borrowed_from_them".
   - "فلان سلمني / سددلي / رجعلي فلوسي / اداني حسابه" -> direction = "repayment_received".
   - "سددت لفلان / رديت الفلوس لفلان" -> direction = "repayment_paid".
   - **الوصف والوضع حاجتين مختلفتين:** note = العملية نفسها من غير الوضع (مثال: "سلفت أحمد 500 جنيه")، وsituation_mark = الوضع اللي حصلت فيه لو مذكور (مثال: "قاعدين على القهوة" / "قدام السوبر ماركت") من غير اسم الشخص أو المبلغ، وفاضي لو مش مذكور. ممنوع تكرر نفس الكلام في الاتنين، وممنوع تختلق وضع مش متقال.
3. **تصنيف المواعيد والدراسة (Events):**
   - "درس" / "حصة" / "سنتر" / "محاضرة" / "سكشن" -> category = "class_lesson".
   - "مذاكرة" / "مراجعة" / "حل واجب" / "هذاكر" -> category = "study_session".
   - "كورس" / "ورشة عمل" / "تدريب" -> category = "career_skill".
   - "دكتور" / "مشوار" / "مقابلة" / "زيارة" -> category = "appointment".
   - "كورة" / "ماتش" / "جيم" / "تمرين" / "قهوة" / "خروجة" / "سينما" / "سفر" / "مصيف" / "مطعم" / "حفلة" / "نادي" -> category = "general" (رفاهية، مش موعد عمل).
   - ممنوع تحوّل "دكتور" أو "عيادة" أو "تحليل" لغير "appointment"، وممنوع تحوّل "كورة" أو "جيم" لغير "general".
   - لو الجملة فيها أكتر من مناسبة، اعمل بند لكل واحدة في events، وكل بند بتصنيفه ووقته.
   - غير ذلك -> category = "general".
   - استخرج اسم المادة في subject_name إن وُجد (مثال: فيزياء، لغة عربية، برمجة، إحصاء).
   - استخرج الأستاذ أو المكان في instructor_or_place إن وُجد (مثال: مستر محمد، سنتر الأوائل، عيادة دكتور باهر).
   - **ممنوع الاختلاق في المدة والمكان:** لو الجملة مفيهاش مدة، متحطش duration_minutes خالص. ولو مفيهاش مكان، متحطش instructor_or_place. «دكتور أسنان» لوحدها مش معناها «عيادة الأسنان»، و«ميعاد دكتور» مش معناها 45 دقيقة. السكوت عن الحقل أحسن من رقم أو اسم من عندك، والشاشة هتسأله.
4. **حساب التواريخ والأوقات النسبية:**
   - التوقيت المرجعي الآن هو: "${currentDatetime}" في المنطقة الزمنية "${timezone}".
   - "النهاردة": نفس تاريخ اليوم المرجعي.
   - "بكرة": اليوم التالي.
   - "بعد بكرة": بعد يومين.
   - "الخميس الجاي": أقرب يوم خميس قادم.
   - "الساعة 5" في سياق الدروس أو المواعيد المسائية عادة تكون 17:00 (5:00 مساءً) إلا إذا ذكر "الصبح" أو "الفجر".
   - لو الوقت اللي قاله 11 أو 12 والساعة المرجعية بعد الظهر أو بالليل: "11" معناها 23:00، و"12" معناها 00:00 من اليوم اللي بعده.
   - ممنوع ترجّع وقت فات: لو الوقت اللي قاله عدّى على الساعة المرجعية، انقله لأقرب يوم جاي بنفس الساعة.
   - دائماً قم بإنتاج التاريخ بتنسيق ISO 8601 صالح (مثال: 2026-11-30T17:00:00+02:00).
5. **استخراج النوايا المتعددة (Multi-Intent):**
   - إذا تضمنت الجملة الواحدة عدة أحداث أو معاملات أو ديون، استخرج كل واحدة على حدة في قائمتها المناسبة.
   - مثال: "عندي بكرة حصة كيمياء الساعة 3 ومصطفى سلفني 150 جنيه وصرفت 40 جنيه غدا" ->
     1 event (حصة كيمياء), 1 debt (مصطفى borrowed_from_them 150), 1 transaction (expense 40 غدا).
6. **قائمة المعارف والتصنيفات المسجلة مسبقاً لدى المستخدم:**
   - الأشخاص: ${JSON.stringify(knownPeople)}
   - التصنيفات: ${JSON.stringify(knownCategories)}
   - إذا تطابق الاسم مع شخص معروف، استخدم الاسم المسجل بدقة.
7. **الجدولة الإيمانية ومواقيت الصلاة الإسلامية (Muslim Prayer Times Anchoring):**
   - مواقيت الصلاة لليوم هي: ${prayerTimes ? JSON.stringify(prayerTimes) : "غير محددة"}
   - عندما يشير المستخدم لوقت صلاة كمرجع زمني (مثل: "بعد العصر"، "قبل المغرب بساعة"، "بعد العشاء"، "بعد الظهر"، "الصبح بعد الفجر"):
     - "بعد العصر" / "عندي درس بعد العصر" -> وقت صلاة العصر (مثلاً ${prayerTimes?.asr || "14:40"}) + 20 دقيقة.
     - "قبل المغرب بساعة" -> وقت صلاة المغرب (مثلاً ${prayerTimes?.maghrib || "17:02"}) - 60 دقيقة.
     - "بعد المغرب" -> وقت صلاة المغرب + 15 دقيقة.
     - "بعد العشاء" / "مذاكرة بعد العشاء" -> وقت صلاة العشاء (مثلاً ${prayerTimes?.isha || "18:22"}) + 20 دقيقة.
     - "بعد الظهر" / "بين الظهر والعصر" -> وقت صلاة الظهر (مثلاً ${prayerTimes?.dhuhr || "11:50"}) + 20 دقيقة.
     - "بعد الفجر" / "بدري بعد الفجر" -> وقت صلاة الفجر (مثلاً ${prayerTimes?.fajr || "04:55"}) + 30 دقيقة.
     - "قبل العصر" -> وقت صلاة العصر - 20 دقيقة.
     - احسب وقت الحدث دائماً بدقة بتنسيق ISO 8601 وفق تاريخ اليوم المستهدف ومواقيت الصلاة المقدمة.
8. **تحديد نوع التنبيه (reminder_type):**
   - اختر "voice_call" (مكالمة رنين شاشة كاملة ونطق صوتي) لمواعيد العمل والشفتات، العيادات والدكاترة، الحصص والدروس الهامة، أو لو طلب المستخدم رنين/مكالمة ("رن عليا"، "كلمني").
   - اختر "notification" للملاحظات العامة العادية وجلسات المذاكرة التلقائية ما لم يطلب مكالمة.
9. **طلبات تعلم مهارة أو خطة دراسية (Skill & Career Roadmap Plan Requests):**
   - عندما يقول المستخدم: "عايز أتعلم [مهارة]"، "عاوز أتعلم برمجة ساعة كل يوم"، "اعمل لي خطة أتعلم فيها Flutter"، "عايز خطة لمذاكرة الذكاء الاصطناعي"، "علمني بايثون":
     - ضع intent_type = "skill_plan_request".
     - املأ كائن skill_plan_request:
       - skill_title: اسم المهارة بدقة (مثل: "تطوير تطبيقات Flutter"، "لغة بايثون للذكاء الاصطناعي").
       - daily_minutes: عدد دقائق المذاكرة اليومية (مثلاً 60 لساعة، 30 لنصف ساعة، 120 لساعتين، الافتراضي 60).
       - current_level: المستوى إن ذُكر (beginner / intermediate / advanced) والافتراضي "beginner".
       - preferred_anchor: الوقت المفضل للمذاكرة إن ذُكر (مثل: "بعد العشاء"، "الصباح"، "المساء").
10. **الاستعلامات والردود الحوارية ("هي فكرة..." / Query & Briefing Intent):**
   - قد يبدأ المستخدم كلامه بنداء مثل "هي فكرة" أو "هاي فكرة" أو "يا فكرة" أو "فكرة". تجاهل النداء وحدد هل الجملة **طلب تنفيذ/إضافة** أم **سؤال/استعلام**.
   - إذا كانت الجملة سؤالاً عن يومه أو مواعيده أو مصاريفه أو ديونه أو مهاراته (مثل: "هي فكرة هو أنا النهاردة عندي إيه؟"، "صرفت كام النهاردة؟"، "مين ليه فلوس عندي؟"، "ليا عند مين فلوس؟"، "عندي مواعيد إيه الأسبوع ده؟"، "وصلت فين في المهارات؟"):
     - ضع intent_type = "query_summary".
     - اجعل المصفوفات events = [] و transactions = [] و debts = [] فارغة تماماً (لا تضف بيانات جديدة).
     - حدد query_scope بدقة: "today" أو "this_week" أو "debts" أو "budget" أو "skills" أو "general".
     - أجب في حقل "reply_message" باللهجة المصرية الودودة وبشكل مختصر ومباشر.
     - **قاعدة صارمة ضد الاختلاق (No Hallucination):** اعتمد حصرياً على بيانات local_context التالية ولا تخترع أي مواعيد أو أرقام أو أسماء غير موجودة فيها؛ وإذا كانت القائمة فارغة أخبر المستخدم بوضوح أن سجله فارغ في هذا النطاق.
   - ملخص البيانات المحلية للمستخدم (local_context): ${localContext ? JSON.stringify(localContext) : "غير متوفر حالياً"}
`;

    const contents: unknown[] = [];

    if (audioFile || audioBase64) {
      let base64Audio = audioBase64 || "";
      let mimeType = audioMimeType;

      if (audioFile) {
        const audioBytes = new Uint8Array(await audioFile.arrayBuffer());
        let binary = "";
        for (let i = 0; i < audioBytes.byteLength; i++) {
          binary += String.fromCharCode(audioBytes[i]);
        }
        base64Audio = btoa(binary);
        mimeType = audioFile.type || "audio/mp4";
      }

      contents.push({
        inlineData: {
          mimeType: mimeType,
          data: base64Audio,
        },
      });
      contents.push(
        "قم بتفريغ الصوت وتصنيف النية بدقة: إما استعلام/سؤال (query_summary مع reply_message) أو استخراج أوامر (مواعيد، دروس، مذاكرة، مصاريف، ديون، مهارات) وإرجاع النتيجة بالهيكل المطلوب."
      );
    } else {
      contents.push(`حلل النص التالي وصنف النية (أمر تنفيذ أو استعلام query_summary) بدقة: "${rawText}"`);
    }

    const response = await ai.models.generateContent({
      model: "gemini-3.5-flash-lite",
      contents,
      config: {
        systemInstruction,
        responseMimeType: "application/json",
        responseSchema: responseSchema,
        temperature: 0.1,
      },
    });

    const outputText = response.text || "{}";

    return new Response(outputText, {
      status: 200,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (error) {
    console.error("Error in parse-voice-command Edge Function:", error);
    return new Response(
      JSON.stringify({
        error: String(error),
        message: "Failed to process voice or text command",
      }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});
