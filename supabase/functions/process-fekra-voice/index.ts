// supabase/functions/process-fekra-voice/index.ts
import { GoogleGenAI, Type, Schema } from "npm:@google/genai";

const ai = new GoogleGenAI({ apiKey: Deno.env.get("GEMINI_API_KEY") });

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

// تعريف الهيكل الصارم للبيانات المستخرجة (Structured Schema)
const fekraActionSchema: Schema = {
  type: Type.OBJECT,
  properties: {
    transcript: { type: Type.STRING, description: "النص الحرفي لما قاله المستخدم بالعامية" },
    transactions: {
      type: Type.ARRAY,
      items: {
        type: Type.OBJECT,
        properties: {
          type: {
            type: Type.STRING,
            enum: ["EXPENSE", "INCOME", "PERSON_LENT", "PERSON_BORROWED", "GOAL_DEPOSIT"],
          },
          amount: { type: Type.NUMBER },
          category: { type: Type.STRING },
          person_id: { type: Type.STRING, nullable: true, description: "مطابقة الـ ID من قائمة known_people إن وجد" },
          person_name: { type: Type.STRING, nullable: true, description: "اسم الشخص إذا كان غير مسجل سابقاً" },
          description: { type: Type.STRING },
          tx_date: { type: Type.STRING, description: "تاريخ ISO-8601" },
          is_recurring_sub: { type: Type.BOOLEAN },
        },
        required: ["type", "amount", "category", "description", "tx_date"],
      },
    },
    events: {
      type: Type.ARRAY,
      items: {
        type: Type.OBJECT,
        properties: {
          title: { type: Type.STRING },
          event_type: { type: Type.STRING, enum: ["PERSONAL", "WORK", "SKILL_DEV", "FINANCIAL_DUE"] },
          start_datetime: { type: Type.STRING },
          linked_amount: { type: Type.NUMBER },
          linked_tx_type: { type: Type.STRING, enum: ["EXPENSE", "INCOME", "NONE"] },
        },
        required: ["title", "event_type", "start_datetime"],
      },
    },
    goal_request: {
      type: Type.OBJECT,
      nullable: true,
      properties: {
        title: { type: Type.STRING },
        target_amount: { type: Type.NUMBER },
      },
    },
  },
  required: ["transcript", "transactions", "events"],
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const formData = await req.formData();
    const audioFile = formData.get("audio") as File | null;
    const textCommand = formData.get("text") as string | null;
    const context = JSON.parse((formData.get("context") as string) ?? "{}");

    const systemInstruction = `
      أنت العقل المدبر لتطبيق "فكرة" (Fekra). استخرج كافة العمليات بدقة من مدخلات المستخدم بالعامية المصرية:
      - التاريخ المرجعي الحالي: ${context.current_datetime ?? new Date().toISOString()}
      - العملة الأساسية: ${context.currency ?? "EGP"}
      - التصنيفات المتاحة: ${JSON.stringify(context.categories ?? [])}
      - الأشخاص المسجلون مسبقاً: ${JSON.stringify(context.known_people ?? [])}
      - إذا ذكر المستخدم اسم شخص يطابق أو يشبه اسماً في القائمة (مثل "أحمد" لـ "أحمد محمود")، ضع الـ id الخاص به في person_id.
      - إذا لم يكن الشخص موجوداً في القائمة، اجعل person_id = null وضع اسمه في person_name.
      - في حالة تقسيم الفواتير (مثل: "دفعت 1200 عشا ليا أنا ومصطفى وأحمد")، قسّم المبلغ بالتساوي (400 لكل فرد): سجّل نصيب المستخدم كـ EXPENSE، ونصيب كل صديق كـ PERSON_LENT.
    `;

    const contents: unknown[] = [];
    if (audioFile) {
      const audioBytes = new Uint8Array(await audioFile.arrayBuffer());
      const base64Audio = btoa(String.fromCharCode(...audioBytes));
      contents.push({ inlineData: { mimeType: "audio/mp4", data: base64Audio } });
      contents.push("استخرج كافة المعاملات والمواعيد والأهداف من هذا التسجيل الصوتي.");
    } else if (textCommand) {
      contents.push(`استخرج كافة المعاملات والمواعيد والأهداف من هذا النص: "${textCommand}"`);
    } else {
      return new Response(JSON.stringify({ error: "Missing audio or text input" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const response = await ai.models.generateContent({
      model: "gemini-2.5-flash",
      contents,
      config: {
        systemInstruction,
        responseMimeType: "application/json",
        responseSchema: fekraActionSchema,
        temperature: 0.1,
      },
    });

    return new Response(response.text, {
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (error) {
    return new Response(JSON.stringify({ error: String(error) }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
