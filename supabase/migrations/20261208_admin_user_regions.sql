-- لوحة الإدارة: منطقة كل مستخدم (مدينة/محافظة) عشان يعرف مستخدمينه جايين منين.
--
-- المصدر هو الموقع اللي المستخدم سمح بيه بنفسه لمواقيت الصلاة، ومش الـIP:
--   user_state.state -> 'muslim' -> 'cityName'            (الحالة المتزامنة)
--   raw_user_meta_data -> 'muslim_settings' -> 'cityName' (لو المزامنة لسه ماحصلتش)
-- اللي مالوش موقع خالص بيرجع NULL، والتطبيق بيعرضه «غير معروف» بدل ما يخمّن.
--
-- نفس حارس 20261205_admin_console.sql: كل دالة بتتحقق من public.admin_users
-- الأول وبترمي not_admin (42501). مفيش أي صلاحية جديدة ولا أي بيانات بتخرج
-- برّه دوال الأدمن دي.
--
-- إضافة عمود لـ RETURNS TABLE محتاجة DROP قبل CREATE، و admin_user_profile
-- بتعتمد على admin_list_user_profiles فالاتنين بيتعادوا مع بعض.

DROP FUNCTION IF EXISTS public.admin_user_profile(uuid);
DROP FUNCTION IF EXISTS public.admin_list_user_profiles(text, int);

CREATE FUNCTION public.admin_list_user_profiles(
  p_search text DEFAULT '',
  p_limit int DEFAULT 100
)
RETURNS TABLE (
  user_id uuid,
  email text,
  created_at timestamptz,
  last_sign_in_at timestamptz,
  month_calls bigint,
  month_cents numeric,
  blocked boolean,
  monthly_cap_cents numeric,
  full_name text,
  profession text,
  specialization text,
  avatar_url text,
  graduation_year int,
  years_experience int,
  has_cv boolean,
  cv_path text,
  region text
) LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, auth AS $$
DECLARE
  v_month timestamptz := (date_trunc('month', now() AT TIME ZONE 'Africa/Cairo') AT TIME ZONE 'Africa/Cairo');
  v_q text := COALESCE(btrim(p_search), '');
BEGIN
  IF NOT public.admin_is_admin() THEN
    RAISE EXCEPTION 'not_admin' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT u.id,
         u.email::text,
         u.created_at,
         u.last_sign_in_at,
         COALESCE(c.calls, 0),
         COALESCE(round(c.usd * 100, 2), 0),
         COALESCE(l.blocked, false),
         l.monthly_cap_cents,
         COALESCE(pr.p ->> 'fullName', ''),
         COALESCE(pr.p ->> 'profession', ''),
         COALESCE(pr.p ->> 'specialization', ''),
         COALESCE(pr.p ->> 'avatarUrl', ''),
         NULLIF(pr.p ->> 'graduationYear', '')::int,
         NULLIF(pr.p ->> 'yearsExperience', '')::int,
         COALESCE(pr.p ->> 'cvPath', '') <> '',
         NULLIF(pr.p ->> 'cvPath', ''),
         NULLIF(btrim(COALESCE(
           st.state -> 'muslim' ->> 'cityName',
           u.raw_user_meta_data -> 'muslim_settings' ->> 'cityName'
         )), '')
  FROM auth.users u
  LEFT JOIN (
    SELECT cu.user_id AS uid, count(*) AS calls, sum(cu.cost_usd) AS usd
    FROM public.companion_usage cu
    WHERE cu.created_at >= v_month AND cu.route <> 'layer0'
    GROUP BY cu.user_id
  ) c ON c.uid = u.id
  LEFT JOIN public.user_limits l ON l.user_id = u.id
  LEFT JOIN public.user_state st ON st.user_id = u.id
  CROSS JOIN LATERAL (
    SELECT COALESCE(st.state -> 'profile', '{}'::jsonb) AS p
  ) pr
  WHERE v_q = ''
     OR u.email ILIKE '%' || v_q || '%'
     OR COALESCE(pr.p ->> 'fullName', '') ILIKE '%' || v_q || '%'
     OR COALESCE(pr.p ->> 'specialization', '') ILIKE '%' || v_q || '%'
  ORDER BY u.created_at DESC
  LIMIT LEAST(GREATEST(COALESCE(p_limit, 100), 1), 500);
END $$;

CREATE FUNCTION public.admin_user_profile(p_user uuid)
RETURNS TABLE (
  user_id uuid,
  email text,
  created_at timestamptz,
  last_sign_in_at timestamptz,
  month_calls bigint,
  month_cents numeric,
  blocked boolean,
  monthly_cap_cents numeric,
  full_name text,
  profession text,
  specialization text,
  avatar_url text,
  graduation_year int,
  years_experience int,
  has_cv boolean,
  cv_path text,
  region text
) LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, auth AS $$
BEGIN
  IF NOT public.admin_is_admin() THEN
    RAISE EXCEPTION 'not_admin' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT * FROM public.admin_list_user_profiles('', 500) q
  WHERE q.user_id = p_user;
END $$;

REVOKE ALL ON FUNCTION public.admin_list_user_profiles(text, int), public.admin_user_profile(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_user_profiles(text, int), public.admin_user_profile(uuid)
  TO authenticated;
