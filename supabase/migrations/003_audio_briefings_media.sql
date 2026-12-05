ALTER TABLE public.audio_briefings
  ADD COLUMN IF NOT EXISTS audio_url text,
  ADD COLUMN IF NOT EXISTS voice_name text NOT NULL DEFAULT 'en-US-AndrewNeural',
  ADD COLUMN IF NOT EXISTS word_timings jsonb NOT NULL DEFAULT '[]'::jsonb;

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'audio-briefings',
  'audio-briefings',
  true,
  10485760,
  ARRAY['audio/mpeg', 'audio/mp3']
)
ON CONFLICT (id) DO UPDATE SET public = true;

DROP POLICY IF EXISTS "Public can read audio briefings bucket" ON storage.objects;
CREATE POLICY "Public can read audio briefings bucket"
  ON storage.objects
  FOR SELECT
  TO anon, authenticated
  USING (bucket_id = 'audio-briefings');
