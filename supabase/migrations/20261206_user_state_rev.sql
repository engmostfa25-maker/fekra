-- Server-side version for the per-account state row.
--
-- The app already guards every write with the updated_at it read, so it works
-- without this. With this column and trigger the guard is a real version
-- number and updated_at is the server's clock, not the phone's.
--
-- Not applied yet: waiting for approval.
ALTER TABLE public.user_state
  ADD COLUMN IF NOT EXISTS rev bigint NOT NULL DEFAULT 0;

CREATE OR REPLACE FUNCTION public.user_state_touch()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = now();
  NEW.rev = COALESCE(OLD.rev, 0) + 1;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS user_state_touch ON public.user_state;
CREATE TRIGGER user_state_touch
  BEFORE UPDATE ON public.user_state
  FOR EACH ROW EXECUTE FUNCTION public.user_state_touch();
