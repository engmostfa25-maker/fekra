-- ==============================================================================
-- FEKRA (فكرة) - Module: Skill Development & Learning Roadmaps (career_skill)
-- Synced with Local Drift SQLite & Supabase PostgreSQL
-- ==============================================================================

-- 1. Skill Roadmaps Table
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

-- 2. Skill Steps Table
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

-- Indices for rapid queries
CREATE INDEX IF NOT EXISTS idx_skill_roadmaps_user ON public.skill_roadmaps(user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_skill_steps_roadmap ON public.skill_steps(roadmap_id, week_number, step_order);
CREATE INDEX IF NOT EXISTS idx_skill_steps_scheduled_event ON public.skill_steps(scheduled_event_id);

-- Enable Row Level Security (RLS)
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
