-- خدمة العملاء: تذاكر الدعم.
--
-- المستخدم بيكتب تذكرته من حسابه (insert مع RLS: user_id = auth.uid())،
-- فمفيش أي مفتاح خدمة في التطبيق. الأدمن بيقرأ ويحدّث من الدوال اللي تحت،
-- وكلها بتتحقق من public.admin_users الأول زي 20261205_admin_console.sql.

CREATE TABLE IF NOT EXISTS public.support_tickets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  message text NOT NULL CHECK (char_length(btrim(message)) BETWEEN 5 AND 4000),
  app_version text,
  platform text,
  status text NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'handled')),
  created_at timestamptz NOT NULL DEFAULT now(),
  handled_at timestamptz
);

ALTER TABLE public.support_tickets ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS support_tickets_insert_own ON public.support_tickets;
CREATE POLICY support_tickets_insert_own ON public.support_tickets
  FOR INSERT TO authenticated
  WITH CHECK (user_id = auth.uid() AND status = 'open' AND handled_at IS NULL);

DROP POLICY IF EXISTS support_tickets_select_own ON public.support_tickets;
CREATE POLICY support_tickets_select_own ON public.support_tickets
  FOR SELECT TO authenticated
  USING (user_id = auth.uid());

CREATE INDEX IF NOT EXISTS support_tickets_status_created_idx
  ON public.support_tickets (status, created_at DESC);

CREATE OR REPLACE FUNCTION public.admin_list_support_tickets(
  p_status text DEFAULT '',
  p_limit int DEFAULT 200
)
RETURNS TABLE (
  id uuid,
  user_id uuid,
  email text,
  message text,
  app_version text,
  platform text,
  status text,
  created_at timestamptz,
  handled_at timestamptz
) LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, auth AS $$
DECLARE
  v_status text := COALESCE(btrim(p_status), '');
BEGIN
  IF NOT public.admin_is_admin() THEN
    RAISE EXCEPTION 'not_admin' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT t.id, t.user_id, u.email::text, t.message, t.app_version, t.platform,
         t.status, t.created_at, t.handled_at
  FROM public.support_tickets t
  LEFT JOIN auth.users u ON u.id = t.user_id
  WHERE v_status = '' OR t.status = v_status
  ORDER BY t.created_at DESC
  LIMIT GREATEST(1, LEAST(p_limit, 500));
END $$;

CREATE OR REPLACE FUNCTION public.admin_set_ticket_status(
  p_id uuid,
  p_status text
)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NOT public.admin_is_admin() THEN
    RAISE EXCEPTION 'not_admin' USING ERRCODE = '42501';
  END IF;
  IF p_status NOT IN ('open', 'handled') THEN
    RAISE EXCEPTION 'bad_status' USING ERRCODE = '22023';
  END IF;

  UPDATE public.support_tickets
  SET status = p_status,
      handled_at = CASE WHEN p_status = 'handled' THEN now() ELSE NULL END
  WHERE id = p_id;
END $$;

GRANT EXECUTE ON FUNCTION public.admin_list_support_tickets(text, int) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_set_ticket_status(uuid, text) TO authenticated;
