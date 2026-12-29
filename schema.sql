# SV University Smart Campus — Netlify + Supabase

A Netlify-hosted version of the SV University, Dharwad Smart Campus starter project. It keeps the emerald-green, forest-green, gold and ivory design and the 10 modules: AI Chatbot, Academic Assistance, Performance Analysis, Attendance Analysis, Feedback Analysis, Event Management, Career Guidance, Resource Management, Content Generation and Responsible AI.

## Architecture
- Netlify: static frontend and serverless API function.
- Supabase Auth: email/password authentication.
- Supabase PostgreSQL: profiles, marks, attendance, feedback, events, registrations and resources.
- Netlify environment variables: server-only Supabase service-role key and optional AI provider key.

## Setup
1. Create a Supabase project at https://supabase.com.
2. In Supabase, open **SQL Editor**, paste and run `supabase/schema.sql`.
3. Open **Project Settings → API**. Copy the Project URL and `anon`/publishable key.
4. Edit `config.js` and replace `YOUR-PROJECT-REF` and `YOUR_SUPABASE_ANON_KEY` with those values. These are public browser settings; never paste the service-role key here.
5. In Supabase **Authentication → URL Configuration**, set the Site URL to your future Netlify URL. Add that URL to Redirect URLs.
6. Create a GitHub repository and upload all files in this folder, including `netlify.toml`, `netlify/functions/`, and `supabase/`.
7. In Netlify, choose **Add new site → Import an existing project**, connect the repository, and deploy. Build command: `npm run build`. Publish directory: `.`. Functions directory: `netlify/functions` (already configured in `netlify.toml`).
8. In Netlify **Site configuration → Environment variables**, add:
   - `SUPABASE_URL` = your Supabase Project URL
   - `SUPABASE_SERVICE_ROLE_KEY` = the Supabase service_role key (server-side only)
   - Optional: `OPENAI_API_KEY`, `OPENAI_BASE_URL` (default `https://api.openai.com/v1`), `OPENAI_MODEL` (default `gpt-4o-mini`)
9. Redeploy after setting environment variables.
10. Open the Netlify URL and create a Student or Faculty account. If Supabase email confirmation is enabled, confirm the email before signing in.
11. To create the first Administrator, use Supabase SQL Editor and run (replace the email):

```sql
update public.profiles
set role = 'Administrator'
where email = 'your-admin-email@example.com';
```

Sign out and sign back in. Public registration cannot create Administrator accounts.

## Local development
Requires Node.js 20+. Run `npm install`, then `npx netlify dev`. The same environment variables are required; put local values in a `.env` file (never commit it). `config.js` still needs the public Supabase URL and anon key.

## Important
- The app is a development foundation, not a certified university production system.
- Do not enter real student records until university approval, privacy/security review, backups, and role/ownership rules have been completed.
- The first version uses the service-role key inside the Netlify Function, so all database operations must remain server-side. Never expose that key in browser code or GitHub.
- AI output is not an official source. Verify academic content and all institutional decisions.
- Keep Supabase Auth email confirmation enabled for public use. Add rate limiting, audit logs, password reset and more granular faculty-to-student permissions before production.
