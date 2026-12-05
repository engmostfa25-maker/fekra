-- Server-checked admin console: user counts, per-user AI cost, block / monthly cap.
-- Nothing here trusts the client. Every admin_* function checks admin_users first.

CREATE TABLE IF NOT EXISTS public.admin_users (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.admin_users ENABLE ROW LEVEL SECURITY;  -- no policies: invisible to clients

CREATE TABLE IF NOT EXISTS public.user_limits (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  blocked boolean NOT NULL DEFAULT false,
  monthly_cap_cents numeric,            -- USD cents of AI cost per calendar month; NULL = no cap
  note text,
  updated_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.user_limits ENABLE ROW LEVEL SECURITY;  -- no policies: only server code reads it

CREATE INDEX IF NOT EXISTS idx_companion_usage_user_created ON public.companion_usage (user_id, created_at);

CREATE OR REPLACE FUNCTION public.admin_is_admin()
RETURNS boolean LANGUAGE sql SECURITY DEFINER SET search_path = public, auth AS $$
  SELECT EXISTS (SELECT 1 FROM public.admin_users WHERE user_id = auth.uid());
$$;

CREATE OR REPLACE FUNCTION public.admin_dashboard()
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, auth AS $$
DECLARE
  v_today timestamptz := (date_trunc('day', now() AT TIME ZONE 'Africa/Cairo') AT TIME ZONE 'Africa/Cairo');
  v_month timestamptz := (date_trunc('month', now() AT TIME ZONE 'Africa/Cairo') AT TIME ZONE 'Africa/Cairo');
BEGIN
  IF NOT public.admin_is_admin() THEN RAISE EXCEPTION 'not_admin' USING ERRCODE = '42501'; END IF;
  RETURN jsonb_build_object(
    'total_users',  (SELECT count(*) FROM auth.users),
    'new_today',    (SELECT count(*) FROM auth.users WHERE created_at >= v_today),
    'new_7d',       (SELECT count(*) FROM auth.users WHERE created_at >= now() - interval '7 days'),
    'active_today', (SELECT count(*) FROM auth.users WHERE last_sign_in_at >= v_today),
    'blocked',      (SELECT count(*) FROM public.user_limits WHERE blocked),
    'month_cents',  (SELECT COALESCE(round(sum(cost_usd) * 100, 2), 0) FROM public.companion_usage WHERE created_at >= v_month AND route <> 'layer0'),
    'month_calls',  (SELECT count(*) FROM public.companion_usage WHERE created_at >= v_month AND route <> 'layer0'),
    'month_local',  (SELECT count(*) FROM public.companion_usage WHERE created_at >= v_month AND route = 'layer0')
  );
END $$;

CREATE OR REPLACE FUNCTION public.admin_list_users(p_search text DEFAULT '', p_limit int DEFAULT 50)
RETURNS TABLE (
  user_id uuid, email text, created_at timestamptz, last_sign_in_at timestamptz,
  month_calls bigint, month_cents numeric, blocked boolean, monthly_cap_cents numeric
) LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, auth AS $$
DECLARE
  v_month timestamptz := (date_trunc('month', now() AT TIME ZONE 'Africa/Cairo') AT TIME ZONE 'Africa/Cairo');
BEGIN
  IF NOT public.admin_is_admin() THEN RAISE EXCEPTION 'not_admin' USING ERRCODE = '42501'; END IF;
  RETURN QUERY
  SELECT u.id, u.email::text, u.created_at, u.last_sign_in_at,
         COALESCE(c.calls, 0), COALESCE(round(c.usd * 100, 2), 0),
         COALESCE(l.blocked, false), l.monthly_cap_cents
  FROM auth.users u
  LEFT JOIN (
    SELECT cu.user_id AS uid, count(*) AS calls, sum(cu.cost_usd) AS usd
    FROM public.companion_usage cu
    WHERE cu.created_at >= v_month AND cu.route <> 'layer0'
    GROUP BY cu.user_id
  ) c ON c.uid = u.id
  LEFT JOIN public.user_limits l ON l.user_id = u.id
  WHERE COALESCE(p_search, '') = '' OR u.email ILIKE '%' || p_search || '%'
  ORDER BY COALESCE(c.usd, 0) DESC, u.created_at DESC
  LIMIT LEAST(GREATEST(COALESCE(p_limit, 50), 1), 200);
END $$;

CREATE OR REPLACE FUNCTION public.admin_set_user_limit(p_user uuid, p_blocked boolean, p_cap_cents numeric DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, auth AS $$
BEGIN
  IF NOT public.admin_is_admin() THEN RAISE EXCEPTION 'not_admin' USING ERRCODE = '42501'; END IF;
  IF p_user = auth.uid() AND p_blocked THEN RAISE EXCEPTION 'cannot_block_self'; END IF;
  IF p_cap_cents IS NOT NULL AND p_cap_cents < 0 THEN RAISE EXCEPTION 'bad_cap'; END IF;
  INSERT INTO public.user_limits (user_id, blocked, monthly_cap_cents, updated_at)
  VALUES (p_user, COALESCE(p_blocked, false), p_cap_cents, now())
  ON CONFLICT (user_id) DO UPDATE
    SET blocked = EXCLUDED.blocked, monthly_cap_cents = EXCLUDED.monthly_cap_cents, updated_at = now();
  RETURN jsonb_build_object('success', true);
END $$;

REVOKE ALL ON FUNCTION public.admin_is_admin(), public.admin_dashboard(),
  public.admin_list_users(text, int), public.admin_set_user_limit(uuid, boolean, numeric) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_is_admin(), public.admin_dashboard(),
  public.admin_list_users(text, int), public.admin_set_user_limit(uuid, boolean, numeric) TO authenticated;

-- After applying: make the owner an admin (one time, by user id or email):
--   insert into public.admin_users (user_id) select id from auth.users where email = '<owner email>';
