# Daily Drop

Open, mobile-first AI & tech news Progressive Web App (PWA) paired with an Admin Control Center and an autonomous Python AI Agent curation service.

## Monorepo Structure

- `/supabase` — PostgreSQL schema & RLS migration (`migrations/001_init.sql`) and seed data (`seed.sql`).
- `/agent-service` — Python 3.11+ FastAPI service for fetching (HackerNews, arXiv, GitHub), LLM curation (Groq default, OpenAI & Gemini supported), and scheduled publishing.
- `/web` — Next.js 15 App Router (TypeScript, Tailwind CSS, Lucide Icons, Recharts) serving both the Mobile Squad PWA (`/`, `/drop/[id]`, `/submit`, `/activity`) and the Desktop Admin Control Center (`/admin`).
- `/.github/workflows/daily-drop-cron.yml` — Scheduled triggers for 8:00 AM IST fetch and 9:00 AM IST publish.

## Quick Start (Local Development)

### 1. Python AI Agent Service (`/agent-service`)

```powershell
cd agent-service
python -m venv .venv
.\.venv\Scripts\pip install -r requirements.txt
copy .env.example .env
.\.venv\Scripts\uvicorn app.main:app --reload --port 8000
```

Run tests:

```powershell
.\.venv\Scripts\pytest
```

### 2. Next.js Web App (`/web`)

```powershell
cd web
npm install
copy .env.example .env.local
npm run dev
```

With `NEXT_PUBLIC_DEMO_MODE=true` (default in `.env.example`), both the Mobile PWA (`http://localhost:3000`) and Admin Control Center (`http://localhost:3000/admin`) load realistic seed data immediately so you can test every flow before connecting Supabase and Groq keys.

### 3. Supabase Setup

1. Run `supabase/migrations/001_init.sql` in the Supabase SQL Editor.
2. Optionally run `supabase/seed.sql` for sample data.
3. Promote your admin account:
   ```sql
   update public.profiles set role = 'admin' where email = 'you@example.com';
   ```
4. Set `NEXT_PUBLIC_DEMO_MODE=false` and fill in your Supabase, Groq, and VAPID keys in `/web/.env.local` and `/agent-service/.env`.

