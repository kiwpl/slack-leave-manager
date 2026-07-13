-- Enforce the "1 flexible time request per calendar quarter" rule server-side.
-- The browser already blocks a second request, but that check can be bypassed,
-- so we add a BEFORE INSERT trigger as the real source of truth.
--
-- Calendar quarters (not fiscal): Q1 Jan–Mar, Q2 Apr–Jun, Q3 Jul–Sep, Q4 Oct–Dec.
-- date_trunc('quarter', ...) handles the Q4 -> January rollover automatically.

CREATE OR REPLACE FUNCTION public.enforce_flexible_time_quarterly_limit()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  existing_count integer;
BEGIN
  SELECT count(*)
  INTO existing_count
  FROM public.flexible_time_requests
  WHERE employee_id = NEW.employee_id
    AND status NOT IN ('cancelled', 'rejected')
    AND date_trunc('quarter', submitted_at) = date_trunc('quarter', NEW.submitted_at);

  IF existing_count >= 1 THEN
    RAISE EXCEPTION 'You have already used your flexible time request this quarter.';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS enforce_flexible_time_quarterly_limit ON public.flexible_time_requests;

CREATE TRIGGER enforce_flexible_time_quarterly_limit
  BEFORE INSERT ON public.flexible_time_requests
  FOR EACH ROW
  EXECUTE FUNCTION public.enforce_flexible_time_quarterly_limit();
