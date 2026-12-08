-- Pro split: the assistant allowance per plan.
--
-- Before this, plan_quotas.monthly_messages was NULL for every plan, so the
-- companion-chat quota block was skipped entirely and no monthly limit existed
-- for anyone. Numbers approved by the owner on Dec 8: free 60 a month,
-- Pro (monthly and yearly) 500 a month. Voice counts double.
--
-- The per-plan DAILY cap is not a column: it lives in DAILY_CAP_BY_PLAN in
-- supabase/functions/companion-chat/index.ts (free 5, Pro 40), so a missing
-- plan row can never silently disable the cap.
UPDATE public.plan_quotas
   SET monthly_messages = 60, updated_at = now()
 WHERE plan = 'free';

UPDATE public.plan_quotas
   SET monthly_messages = 500, updated_at = now()
 WHERE plan IN ('monthly', 'yearly');
