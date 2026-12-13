-- Owner's numbers, Dec 10: free 30 a month, Pro (monthly and yearly) 200 a
-- month at 69 EGP. Voice still counts double, so 200 units = 200 typed turns
-- or 100 voice turns.
--
-- This file is the single source for those two numbers: test/companion_tools_test.dart
-- parses it and runs the cost ceiling against the same values the bill uses,
-- so the test and the bill cannot drift apart.
UPDATE public.plan_quotas
   SET monthly_messages = 30, updated_at = now()
 WHERE plan = 'free';

UPDATE public.plan_quotas
   SET monthly_messages = 200, updated_at = now()
 WHERE plan IN ('monthly', 'yearly');
