-- Per-user cloud copy of the companion chat history and memory summary (stage 3).
CREATE TABLE IF NOT EXISTS public.user_chat (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  messages jsonb NOT NULL DEFAULT '[]'::jsonb,
  memory text NOT NULL DEFAULT '',
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.user_chat ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "user_chat_select_own" ON public.user_chat;
DROP POLICY IF EXISTS "user_chat_insert_own" ON public.user_chat;
DROP POLICY IF EXISTS "user_chat_update_own" ON public.user_chat;
DROP POLICY IF EXISTS "user_chat_delete_own" ON public.user_chat;

CREATE POLICY "user_chat_select_own" ON public.user_chat
  FOR SELECT TO authenticated USING (auth.uid() = user_id);
CREATE POLICY "user_chat_insert_own" ON public.user_chat
  FOR INSERT TO authenticated WITH CHECK (auth.uid() = user_id);
CREATE POLICY "user_chat_update_own" ON public.user_chat
  FOR UPDATE TO authenticated USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
CREATE POLICY "user_chat_delete_own" ON public.user_chat
  FOR DELETE TO authenticated USING (auth.uid() = user_id);
