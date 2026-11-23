-- ==============================================================================
-- Fix RLS policies on request_reporters for joining existing requests
-- ==============================================================================

DROP POLICY IF EXISTS "Users can join a request as reporter" ON public.request_reporters;
DROP POLICY IF EXISTS "Authenticated users can view reporters" ON public.request_reporters;
DROP POLICY IF EXISTS "Users can update their reporter record" ON public.request_reporters;
DROP POLICY IF EXISTS "Admins can manage reporters" ON public.request_reporters;
DROP POLICY IF EXISTS "Admins can delete reporters" ON public.request_reporters;

ALTER TABLE public.request_reporters ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Authenticated users can view reporters"
  ON public.request_reporters FOR SELECT
  TO authenticated USING (true);

CREATE POLICY "Users can join a request as reporter"
  ON public.request_reporters FOR INSERT
  TO authenticated WITH CHECK (
    auth.uid() = reporter_id
    OR public.is_admin()
  );

CREATE POLICY "Users can update their reporter record"
  ON public.request_reporters FOR UPDATE
  TO authenticated USING (
    auth.uid() = reporter_id
    OR public.is_admin()
  ) WITH CHECK (
    auth.uid() = reporter_id
    OR public.is_admin()
  );

CREATE POLICY "Admins can delete reporters"
  ON public.request_reporters FOR DELETE
  TO authenticated USING (public.is_admin());

