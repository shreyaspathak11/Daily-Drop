-- Daily Drop — Local Development Seed Data
-- Run after 001_init.sql in Supabase SQL Editor or `supabase db reset`.

-- 1. Seed Auth Users & Profiles (Deterministic UUIDs)
insert into auth.users (
  id, instance_id, aud, role, email, encrypted_password,
  email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at
) values
  (
    '11111111-1111-4111-8111-111111111101', '00000000-0000-0000-0000-000000000000',
    'authenticated', 'authenticated', 'admin@dailydrop.dev', '',
    now(), '{"provider":"email","providers":["email"]}', '{"display_name":"Shrey"}', now(), now()
  ),
  (
    '11111111-1111-4111-8111-111111111102', '00000000-0000-0000-0000-000000000000',
    'authenticated', 'authenticated', 'alex@dailydrop.dev', '',
    now(), '{"provider":"email","providers":["email"]}', '{"display_name":"Alex"}', now(), now()
  ),
  (
    '11111111-1111-4111-8111-111111111103', '00000000-0000-0000-0000-000000000000',
    'authenticated', 'authenticated', 'sam@dailydrop.dev', '',
    now(), '{"provider":"email","providers":["email"]}', '{"display_name":"Sam"}', now(), now()
  ),
  (
    '11111111-1111-4111-8111-111111111104', '00000000-0000-0000-0000-000000000000',
    'authenticated', 'authenticated', 'priya@dailydrop.dev', '',
    now(), '{"provider":"email","providers":["email"]}', '{"display_name":"Priya"}', now(), now()
  )
on conflict (id) do nothing;

insert into public.profiles (id, email, display_name, avatar_url, role) values
  ('11111111-1111-4111-8111-111111111101', 'admin@dailydrop.dev', 'Shrey', 'https://api.dicebear.com/9.x/avataaars/svg?seed=Shrey', 'admin'),
  ('11111111-1111-4111-8111-111111111102', 'alex@dailydrop.dev', 'Alex', 'https://api.dicebear.com/9.x/avataaars/svg?seed=Alex', 'member'),
  ('11111111-1111-4111-8111-111111111103', 'sam@dailydrop.dev', 'Sam', 'https://api.dicebear.com/9.x/avataaars/svg?seed=Sam', 'member'),
  ('11111111-1111-4111-8111-111111111104', 'priya@dailydrop.dev', 'Priya', 'https://api.dicebear.com/9.x/avataaars/svg?seed=Priya', 'member')
on conflict (id) do update set
  display_name = excluded.display_name,
  avatar_url = excluded.avatar_url,
  role = excluded.role;

-- 2. Seed Drops (3 Published, 1 Scheduled, 3 Bot Drafts, 2 Friend Submissions)
insert into public.drops (
  id, title, url, source, tags, summary_bullets, ai_priority_score,
  status, submitted_by, squad_note, og_image_url, notify_instantly, view_count, published_at, created_at
) values
  (
    '22222222-2222-4222-8222-222222222201',
    'OpenAI Launches Sora Turbo API',
    'https://openai.com/index/sora-turbo-api',
    'friend',
    array['AI', 'API'],
    '["Fast 1080p video generation in seconds with streaming frame previews.", "API inference pricing cut by 50% for batch and real-time developer tiers.", "Supports structured camera motion prompts and deterministic seed replay."]'::jsonb,
    94,
    'published',
    '11111111-1111-4111-8111-111111111102',
    'Should we use this for our hackathon?',
    null,
    true,
    142,
    now() - interval '2 hours',
    now() - interval '4 hours'
  ),
  (
    '22222222-2222-4222-8222-222222222202',
    'GitHub Copilot Workspace is now GA',
    'https://github.blog/news-insights/product-news/copilot-workspace-ga',
    'friend',
    array['DEVTOOLS', 'AI'],
    '["End-to-end issue-to-PR planning environment now generally available for all repos.", "Adds integrated sandboxed terminal validation before opening pull requests.", "Supports multi-file diffs with team review checkpoints at spec and plan stages."]'::jsonb,
    91,
    'published',
    '11111111-1111-4111-8111-111111111103',
    'Workspace is finally generally available — worth testing on our monorepo.',
    null,
    false,
    118,
    now() - interval '2 hours',
    now() - interval '5 hours'
  ),
  (
    '22222222-2222-4222-8222-222222222203',
    'SQLite 3.48 Ships Native Vector Search Extensions',
    'https://sqlite.org/releaselog/3_48_0.html',
    'hackernews',
    array['SYSTEMS', 'DATABASES'],
    '["Adds built-in quantized cosine similarity indexing with zero external dependencies.", "Benchmarks show sub-5ms top-k lookup across 500k 768-dim embeddings on laptop NVMe.", "Ideal for local-first AI agents and embedded edge retrieval pipelines."]'::jsonb,
    89,
    'published',
    null,
    null,
    null,
    false,
    96,
    now() - interval '2 hours',
    now() - interval '6 hours'
  ),
  (
    '22222222-2222-4222-8222-222222222204',
    'vLLM 0.6.0 Cuts Time-to-First-Token by 2.7x',
    'https://blog.vllm.ai/2026/vllm-0-6-0-release',
    'github',
    array['LLM', 'INFRA', 'PYTHON'],
    '["Multi-step scheduling eliminates CPU overhead between decode iterations.", "Up to 2.7x higher throughput on Llama-3-70B across 4xH100 nodes.", "Drop-in OpenAI-compatible server with automatic prefix caching enabled by default."]'::jsonb,
    88,
    'draft',
    '11111111-1111-4111-8111-111111111102',
    'Suggested by Alex',
    null,
    false,
    0,
    null,
    now() - interval '1 hour'
  ),
  (
    '22222222-2222-4222-8222-222222222205',
    'Rust 1.83 Released with Const Mut References',
    'https://blog.rust-lang.org/2026/rust-1-83-0',
    'hackernews',
    array['RUST', 'SYSTEMS'],
    '["Stabilizes mutable references to static and local state inside const fn contexts.", "Cargo resolver improves MSRV-aware dependency selection for workspace builds.", "Diagnostics now suggest exact trait bounds for async closure lifetime mismatches."]'::jsonb,
    78,
    'draft',
    null,
    null,
    null,
    false,
    0,
    null,
    now() - interval '90 minutes'
  ),
  (
    '22222222-2222-4222-8222-222222222206',
    'Sparse Attention at 1M Context Without KV Cache Blowup',
    'https://arxiv.org/abs/2612.01492',
    'arxiv',
    array['ARXIV', 'ML', 'ATTENTION'],
    '["Introduces dynamic block-level KV eviction retaining 99.1% needle-in-a-haystack accuracy.", "Reduces GPU VRAM footprint by 68% on 1M-token code repository benchmarks.", "Releases Triton kernels compatible with PyTorch 2.6 and FlashAttention-3."]'::jsonb,
    85,
    'scheduled',
    null,
    null,
    null,
    false,
    0,
    null,
    now() - interval '3 hours'
  ),
  (
    '22222222-2222-4222-8222-222222222207',
    'FastAPI 0.120 Native Background Task Queues',
    'https://github.com/fastapi/fastapi/releases/tag/0.120.0',
    'friend',
    array['PYTHON', 'API'],
    '["Pending AI summarization — submitted by Sam."]'::jsonb,
    0,
    'draft',
    '11111111-1111-4111-8111-111111111103',
    'can use for side project',
    null,
    true,
    0,
    null,
    now() - interval '25 minutes'
  ),
  (
    '22222222-2222-4222-8222-222222222208',
    'Cloudflare Workers Adds Stateful SQLite Durable Objects GA',
    'https://blog.cloudflare.com/sqlite-durable-objects-ga',
    'friend',
    array['EDGE', 'DATABASES'],
    '["Pending AI summarization — submitted by Priya."]'::jsonb,
    0,
    'draft',
    '11111111-1111-4111-8111-111111111104',
    'Zero cold-start SQLite at the edge looks wild for realtime rooms.',
    null,
    false,
    0,
    null,
    now() - interval '40 minutes'
  )
on conflict (id) do nothing;

-- 3. Seed Reactions
insert into public.reactions (drop_id, user_id, emoji) values
  ('22222222-2222-4222-8222-222222222201', '11111111-1111-4111-8111-111111111101', '🔥'),
  ('22222222-2222-4222-8222-222222222201', '11111111-1111-4111-8111-111111111102', '🔥'),
  ('22222222-2222-4222-8222-222222222201', '11111111-1111-4111-8111-111111111103', '🔥'),
  ('22222222-2222-4222-8222-222222222201', '11111111-1111-4111-8111-111111111102', '🚀'),
  ('22222222-2222-4222-8222-222222222201', '11111111-1111-4111-8111-111111111104', '🚀'),
  ('22222222-2222-4222-8222-222222222201', '11111111-1111-4111-8111-111111111104', '🤯'),
  ('22222222-2222-4222-8222-222222222202', '11111111-1111-4111-8111-111111111101', '🚀'),
  ('22222222-2222-4222-8222-222222222202', '11111111-1111-4111-8111-111111111103', '🔥'),
  ('22222222-2222-4222-8222-222222222203', '11111111-1111-4111-8111-111111111102', '👀'),
  ('22222222-2222-4222-8222-222222222203', '11111111-1111-4111-8111-111111111104', '🤯')
on conflict (drop_id, user_id, emoji) do nothing;

-- 4. Seed Comments (Squad Chat)
insert into public.comments (id, drop_id, user_id, content, created_at) values
  (
    '33333333-3333-4333-8333-333333333301',
    '22222222-2222-4222-8222-222222222201',
    '11111111-1111-4111-8111-111111111102',
    'Need this for our side project ASAP! 🙌',
    now() - interval '45 minutes'
  ),
  (
    '33333333-3333-4333-8333-333333333302',
    '22222222-2222-4222-8222-222222222201',
    '11111111-1111-4111-8111-111111111103',
    '@Priya, check the API rate limits before we pivot.',
    now() - interval '32 minutes'
  ),
  (
    '33333333-3333-4333-8333-333333333303',
    '22222222-2222-4222-8222-222222222201',
    '11111111-1111-4111-8111-111111111104',
    'It says 50% cheaper, but high-res batch jobs might still rack up costs?',
    now() - interval '18 minutes'
  ),
  (
    '33333333-3333-4333-8333-333333333304',
    '22222222-2222-4222-8222-222222222202',
    '11111111-1111-4111-8111-111111111103',
    'Sandboxed terminal checks before PR creation saves so much review churn.',
    now() - interval '25 minutes'
  )
on conflict (id) do nothing;

-- 5. Seed Agent Runs
insert into public.agent_runs (id, agent_name, status, stories_fetched, tokens_used, logs, started_at, finished_at) values
  (
    '44444444-4444-4444-8444-444444444401',
    'hackernews',
    'idle',
    38,
    18400,
    '[
      {"timestamp": "09:41:03", "level": "info", "message": "Agent '\''HN'\'' fetched 38 new candidates matching AI/Systems keywords."},
      {"timestamp": "09:41:12", "level": "info", "message": "Deduplicated 12 existing URLs; queued 26 fresh stories for scoring."}
    ]'::jsonb,
    now() - interval '35 minutes',
    now() - interval '33 minutes'
  ),
  (
    '44444444-4444-4444-8444-444444444402',
    'arxiv',
    'success',
    21,
    12900,
    '[
      {"timestamp": "09:41:18", "level": "info", "message": "Agent '\''ArXiv'\'' parsed cs.AI, cs.LG, cs.SE feeds (21 papers)."},
      {"timestamp": "09:41:27", "level": "success", "message": "Scored top 5 papers with structured Groq JSON summaries."}
    ]'::jsonb,
    now() - interval '28 minutes',
    now() - interval '26 minutes'
  ),
  (
    '44444444-4444-4444-8444-444444444403',
    'gitradar',
    'success',
    28,
    10700,
    '[
      {"timestamp": "09:41:35", "level": "info", "message": "Agent '\''Git'\'' analyzing repository velocity and release notes..."},
      {"timestamp": "09:41:44", "level": "success", "message": "Indexed 28 trending repos; top match vLLM 0.6.0 (AI Rating: 88%)."}
    ]'::jsonb,
    now() - interval '15 minutes',
    now() - interval '13 minutes'
  )
on conflict (id) do nothing;

