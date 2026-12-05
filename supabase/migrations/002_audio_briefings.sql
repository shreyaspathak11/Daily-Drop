CREATE TABLE IF NOT EXISTS public.audio_briefings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  briefing_type text NOT NULL DEFAULT 'top_news' CHECK (briefing_type IN ('top_news')),
  script_text text NOT NULL,
  drop_ids uuid[] NOT NULL DEFAULT '{}',
  source_hash text NOT NULL,
  provider_used text NOT NULL DEFAULT 'groq',
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_audio_briefings_type_created
  ON public.audio_briefings (briefing_type, created_at DESC);

ALTER TABLE public.audio_briefings ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public can read audio briefings" ON public.audio_briefings;
CREATE POLICY "Public can read audio briefings"
  ON public.audio_briefings
  FOR SELECT
  TO anon, authenticated
  USING (true);
