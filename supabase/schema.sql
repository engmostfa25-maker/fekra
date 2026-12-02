-- ==============================================================================
-- FEKRA (فكرة) - Production Supabase PostgreSQL Schema
-- Module: Multi-Intent Voice & Text AI Parser + Student Schedule & Smart Reminders
-- ==============================================================================

-- Enable UUID extension if not already enabled
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- 1. Events (Calendar, Classes, Study Sessions, Career Skills)
CREATE TABLE IF NOT EXISTS public.events (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    category TEXT NOT NULL CHECK (category IN ('appointment', 'class_lesson', 'study_session', 'career_skill', 'general')),
    subject_name TEXT,
    instructor_or_place TEXT,
    start_time TIMESTAMPTZ NOT NULL,
    end_time TIMESTAMPTZ NOT NULL,
    is_recurring BOOLEAN DEFAULT false,
    recurrence_rule TEXT,
    reminder_minutes_before INT DEFAULT 30,
    is_completed BOOLEAN DEFAULT false,
    updated_at TIMESTAMPTZ DEFAULT now()
);

-- Index for querying user events by date range
CREATE INDEX IF NOT EXISTS idx_events_user_start_time ON public.events (user_id, start_time);
CREATE INDEX IF NOT EXISTS idx_events_category ON public.events (category);

-- 2. Transactions (Income & Expenses)
CREATE TABLE IF NOT EXISTS public.transactions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    type TEXT NOT NULL CHECK (type IN ('income', 'expense')),
    amount NUMERIC(12, 2) NOT NULL,
    currency TEXT DEFAULT 'EGP',
    category TEXT NOT NULL,
    note TEXT,
    transaction_date TIMESTAMPTZ DEFAULT now(),
    updated_at TIMESTAMPTZ DEFAULT now()
);

-- Index for querying user transactions by date
CREATE INDEX IF NOT EXISTS idx_transactions_user_date ON public.transactions (user_id, transaction_date DESC);
CREATE INDEX IF NOT EXISTS idx_transactions_type ON public.transactions (type);

-- 3. People & Debt Records (People Financial Ledger)
CREATE TABLE IF NOT EXISTS public.people (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    full_name TEXT NOT NULL,
    phone TEXT,
    net_balance NUMERIC(12, 2) DEFAULT 0.00
);

CREATE INDEX IF NOT EXISTS idx_people_user_name ON public.people (user_id, full_name);

CREATE TABLE IF NOT EXISTS public.debt_records (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    person_id UUID NOT NULL REFERENCES public.people(id) ON DELETE CASCADE,
    direction TEXT NOT NULL CHECK (direction IN ('lent_to_them', 'borrowed_from_them', 'repayment_received', 'repayment_paid')),
    amount NUMERIC(12, 2) NOT NULL,
    due_date TIMESTAMPTZ,
    note TEXT,
    created_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_debt_records_person ON public.debt_records (person_id, created_at DESC);

-- 4. Voice & Text AI Logs (Audit & Debugging)
CREATE TABLE IF NOT EXISTS public.voice_logs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    raw_input TEXT NOT NULL,
    parsed_json JSONB,
    status TEXT DEFAULT 'success',
    created_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_voice_logs_user_date ON public.voice_logs (user_id, created_at DESC);

-- Enable Row Level Security (RLS) on all tables
ALTER TABLE public.events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.people ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.debt_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.voice_logs ENABLE ROW LEVEL SECURITY;

-- Default RLS Policies (Allow access for authenticated user or demo public access)
DO $$
BEGIN
    -- Events
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'events' AND policyname = 'Users can manage their events') THEN
        CREATE POLICY "Users can manage their events" ON public.events
            FOR ALL USING (auth.uid() = user_id OR user_id IS NULL);
    END IF;

    -- Transactions
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'transactions' AND policyname = 'Users can manage their transactions') THEN
        CREATE POLICY "Users can manage their transactions" ON public.transactions
            FOR ALL USING (auth.uid() = user_id OR user_id IS NULL);
    END IF;

    -- People
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'people' AND policyname = 'Users can manage their people') THEN
        CREATE POLICY "Users can manage their people" ON public.people
            FOR ALL USING (auth.uid() = user_id OR user_id IS NULL);
    END IF;

    -- Debt Records
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'debt_records' AND policyname = 'Users can manage their debt records') THEN
        CREATE POLICY "Users can manage their debt records" ON public.debt_records
            FOR ALL USING (auth.uid() = user_id OR user_id IS NULL);
    END IF;

    -- Voice Logs
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'voice_logs' AND policyname = 'Users can view their voice logs') THEN
        CREATE POLICY "Users can view their voice logs" ON public.voice_logs
            FOR ALL USING (auth.uid() = user_id OR user_id IS NULL);
    END IF;
END $$;

-- 5. Users Profile & Subscription Table
CREATE TABLE IF NOT EXISTS public.users (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    full_name TEXT,
    usage_mode TEXT,
    current_balance NUMERIC DEFAULT 0,
    is_muslim_mode BOOLEAN DEFAULT false,
    city_name TEXT,
    subscription_tier TEXT DEFAULT 'free',
    subscription_expires_at TIMESTAMPTZ,
    daily_voice_count INTEGER DEFAULT 0,
    user_number BIGINT GENERATED BY DEFAULT AS IDENTITY,
    created_at TIMESTAMPTZ DEFAULT now(),
    updated_at TIMESTAMPTZ DEFAULT now()
);

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='users' AND column_name='subscription_tier') THEN
        ALTER TABLE public.users ADD COLUMN subscription_tier TEXT DEFAULT 'free';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='users' AND column_name='subscription_expires_at') THEN
        ALTER TABLE public.users ADD COLUMN subscription_expires_at TIMESTAMPTZ;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='users' AND column_name='daily_voice_count') THEN
        ALTER TABLE public.users ADD COLUMN daily_voice_count INTEGER DEFAULT 0;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='users' AND column_name='user_number') THEN
        ALTER TABLE public.users ADD COLUMN user_number BIGINT GENERATED BY DEFAULT AS IDENTITY;
    END IF;
END $$;

-- 6. Promo Codes Table
CREATE TABLE IF NOT EXISTS public.promo_codes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code TEXT UNIQUE NOT NULL,
    tier TEXT DEFAULT 'pro',
    duration_days INTEGER NOT NULL,
    is_used BOOLEAN DEFAULT false,
    used_by_user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    used_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT now(),
    note TEXT
);

CREATE INDEX IF NOT EXISTS idx_promo_codes_code ON public.promo_codes (code);
CREATE INDEX IF NOT EXISTS idx_promo_codes_used ON public.promo_codes (is_used);

ALTER TABLE public.promo_codes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'users' AND policyname = 'Users can view and update their own profile') THEN
        CREATE POLICY "Users can view and update their own profile" ON public.users
            FOR ALL USING (auth.uid() = id);
    END IF;
END $$;

-- 7. Server-Side Redemption RPC: redeem_promo_code
CREATE OR REPLACE FUNCTION public.redeem_promo_code(input_code TEXT)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
    v_code TEXT;
    v_promo RECORD;
    v_user_id UUID;
    v_new_expires_at TIMESTAMPTZ;
BEGIN
    v_user_id := auth.uid();
    IF v_user_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'UNAUTHORIZED');
    END IF;

    v_code := UPPER(TRIM(input_code));
    IF v_code IS NULL OR v_code = '' THEN
        RETURN jsonb_build_object('success', false, 'error', 'EMPTY_CODE');
    END IF;

    SELECT * INTO v_promo
    FROM public.promo_codes
    WHERE UPPER(code) = v_code AND is_used = false
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'INVALID_OR_USED_CODE');
    END IF;

    UPDATE public.promo_codes
    SET is_used = true,
        used_by_user_id = v_user_id,
        used_at = now()
    WHERE id = v_promo.id;

    INSERT INTO public.users (id, subscription_tier, subscription_expires_at, updated_at)
    VALUES (
        v_user_id,
        COALESCE(v_promo.tier, 'pro'),
        GREATEST(now(), COALESCE(now(), now())) + (v_promo.duration_days || ' days')::INTERVAL,
        now()
    )
    ON CONFLICT (id) DO UPDATE SET
        subscription_tier = COALESCE(v_promo.tier, 'pro'),
        subscription_expires_at = GREATEST(now(), COALESCE(public.users.subscription_expires_at, now())) + (v_promo.duration_days || ' days')::INTERVAL,
        updated_at = now()
    RETURNING subscription_expires_at INTO v_new_expires_at;

    RETURN jsonb_build_object(
        'success', true,
        'code', v_code,
        'tier', COALESCE(v_promo.tier, 'pro'),
        'duration_days', v_promo.duration_days,
        'expires_at', v_new_expires_at
    );
END;
$$;

-- 8. Admin Code Generation RPC: admin_generate_promo_code
CREATE OR REPLACE FUNCTION public.admin_generate_promo_code(
    admin_pin TEXT,
    p_duration_days INTEGER DEFAULT 30,
    p_note TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
    v_expected_pin TEXT := '2026';
    v_code TEXT;
    v_chars TEXT := '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';
    v_random_suffix TEXT := '';
    v_i INT;
    v_new_id UUID;
BEGIN
    IF admin_pin IS NULL OR admin_pin <> v_expected_pin THEN
        RETURN jsonb_build_object('success', false, 'error', 'INVALID_ADMIN_PIN');
    END IF;

    LOOP
        v_random_suffix := '';
        FOR v_i IN 1..4 LOOP
            v_random_suffix := v_random_suffix || substr(v_chars, floor(random() * length(v_chars) + 1)::int, 1);
        END LOOP;
        v_code := 'FEKRA-' || v_random_suffix;

        EXIT WHEN NOT EXISTS (SELECT 1 FROM public.promo_codes WHERE code = v_code);
    END LOOP;

    INSERT INTO public.promo_codes (code, tier, duration_days, note, is_used, created_at)
    VALUES (v_code, 'pro', p_duration_days, p_note, false, now())
    RETURNING id INTO v_new_id;

    RETURN jsonb_build_object(
        'success', true,
        'id', v_new_id,
        'code', v_code,
        'duration_days', p_duration_days,
        'note', p_note,
        'created_at', now()
    );
END;
$$;

-- 9. Admin Dashboard Stats & Codes RPC: admin_get_dashboard_data
CREATE OR REPLACE FUNCTION public.admin_get_dashboard_data(admin_pin TEXT)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
    v_expected_pin TEXT := '2026';
    v_total_users INT;
    v_founder_count INT;
    v_active_pro_count INT;
    v_unused_codes INT;
    v_used_codes INT;
    v_codes_list JSONB;
BEGIN
    IF admin_pin IS NULL OR admin_pin <> v_expected_pin THEN
        RETURN jsonb_build_object('success', false, 'error', 'INVALID_ADMIN_PIN');
    END IF;

    SELECT count(*) INTO v_total_users FROM public.users;
    SELECT count(*) INTO v_founder_count FROM public.users WHERE subscription_tier = 'founder_pro';
    SELECT count(*) INTO v_active_pro_count FROM public.users 
        WHERE subscription_tier IN ('pro', 'founder_pro') 
          AND (subscription_expires_at IS NULL OR subscription_expires_at > now());
    SELECT count(*) INTO v_unused_codes FROM public.promo_codes WHERE is_used = false;
    SELECT count(*) INTO v_used_codes FROM public.promo_codes WHERE is_used = true;

    SELECT COALESCE(jsonb_agg(to_jsonb(c) ORDER BY c.created_at DESC), '[]'::jsonb)
    INTO v_codes_list
    FROM (
        SELECT p.id, p.code, p.tier, p.duration_days, p.is_used, p.note, p.created_at, p.used_at,
               u.full_name as used_by_name
        FROM public.promo_codes p
        LEFT JOIN public.users u ON p.used_by_user_id = u.id
        ORDER BY p.created_at DESC
        LIMIT 100
    ) c;

    RETURN jsonb_build_object(
        'success', true,
        'total_users', v_total_users,
        'founder_pro_count', v_founder_count,
        'active_pro_count', v_active_pro_count,
        'total_unused_codes', v_unused_codes,
        'total_used_codes', v_used_codes,
        'codes', v_codes_list
    );
END;
$$;

-- 10. Admin User Search & Manage RPC: admin_search_and_manage_users
CREATE OR REPLACE FUNCTION public.admin_search_and_manage_users(
    admin_pin TEXT,
    search_query TEXT DEFAULT '',
    action TEXT DEFAULT 'search',
    target_user_id UUID DEFAULT NULL,
    grant_days INT DEFAULT 30
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
    v_expected_pin TEXT := '2026';
    v_users_list JSONB;
BEGIN
    IF admin_pin IS NULL OR admin_pin <> v_expected_pin THEN
        RETURN jsonb_build_object('success', false, 'error', 'INVALID_ADMIN_PIN');
    END IF;

    IF action = 'grant_pro' AND target_user_id IS NOT NULL THEN
        UPDATE public.users
        SET subscription_tier = 'pro',
            subscription_expires_at = GREATEST(now(), COALESCE(subscription_expires_at, now())) + (grant_days || ' days')::INTERVAL,
            updated_at = now()
        WHERE id = target_user_id;
    END IF;

    SELECT COALESCE(jsonb_agg(to_jsonb(u) ORDER BY u.created_at DESC), '[]'::jsonb)
    INTO v_users_list
    FROM (
        SELECT u.id, u.full_name, u.usage_mode, u.subscription_tier, u.subscription_expires_at,
               u.daily_voice_count, u.user_number, u.created_at,
               au.email, au.phone
        FROM public.users u
        LEFT JOIN auth.users au ON u.id = au.id
        WHERE (search_query = '' OR u.full_name ILIKE '%' || search_query || '%' OR au.email ILIKE '%' || search_query || '%' OR au.phone ILIKE '%' || search_query || '%')
        ORDER BY u.created_at DESC
        LIMIT 50
    ) u;

    RETURN jsonb_build_object(
        'success', true,
        'users', v_users_list
    );
END;
$$;


-- ==============================================================================
-- Module: Skill Development & Learning Roadmaps (career_skill)
-- ==============================================================================

CREATE TABLE IF NOT EXISTS public.skill_roadmaps (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    skill_title TEXT NOT NULL,
    current_level TEXT NOT NULL DEFAULT 'beginner' CHECK (current_level IN ('beginner', 'intermediate', 'advanced')),
    daily_minutes INT NOT NULL DEFAULT 60,
    target_weeks INT NOT NULL DEFAULT 4,
    preferred_anchor TEXT NOT NULL DEFAULT 'evening',
    progress_percent REAL NOT NULL DEFAULT 0.0,
    created_at TIMESTAMPTZ DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.skill_steps (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    roadmap_id UUID NOT NULL REFERENCES public.skill_roadmaps(id) ON DELETE CASCADE,
    week_number INT NOT NULL,
    step_order INT NOT NULL,
    title TEXT NOT NULL,
    description TEXT NOT NULL,
    resource_platform TEXT NOT NULL DEFAULT 'YouTube',
    resource_search_query TEXT NOT NULL,
    custom_url TEXT,
    is_completed BOOLEAN NOT NULL DEFAULT false,
    scheduled_event_id UUID REFERENCES public.events(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_skill_roadmaps_user ON public.skill_roadmaps(user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_skill_steps_roadmap ON public.skill_steps(roadmap_id, week_number, step_order);
CREATE INDEX IF NOT EXISTS idx_skill_steps_scheduled_event ON public.skill_steps(scheduled_event_id);

ALTER TABLE public.skill_roadmaps ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.skill_steps ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'skill_roadmaps' AND policyname = 'Users can manage their roadmaps') THEN
        CREATE POLICY "Users can manage their roadmaps" ON public.skill_roadmaps
            FOR ALL USING (auth.uid() = user_id OR user_id IS NULL);
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'skill_steps' AND policyname = 'Users can manage their skill steps') THEN
        CREATE POLICY "Users can manage their skill steps" ON public.skill_steps
            FOR ALL USING (true);
    END IF;
END $$;
