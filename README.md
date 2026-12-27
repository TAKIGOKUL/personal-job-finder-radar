# Personal Job Finder Radar

A self-updating radar of **fresher / entry-level tech jobs** (software, AI/ML, data, web, mobile, cloud): Kerala (Kochi, Trivandrum), Chennai, Bangalore, the rest of India and remote, big-tech internships, walk-in drives, and visa-sponsored roles in Germany.

It runs entirely on free GitHub features. No paid AI subscription is needed.

- **Collector**: `scraper/radar.py` runs every day at 07:00 IST in GitHub Actions and writes `docs/data/jobs.json`.
- **Website**: `docs/` is served by GitHub Pages. It shows tabs (Kochi, Trivandrum, Bangalore, Rest of India and remote, Walk-in drives, MNC India tracker, Germany visa, Referrals), search, sorting, and **Applied** / **Delete** marks saved in your browser.

## Sources

| Source | What it gives | How |
|---|---|---|
| LinkedIn | Entry-level and internship jobs, past week, per city, plus remote and walk-ins | Public guest job search (no login) |
| Google, Amazon, Microsoft | Early-career, intern and level-I roles in India | Their public careers search |
| Adobe, NVIDIA, Intel, Salesforce, Red Hat, HPE, IQVIA, Thales | India intern, graduate and associate roles | Workday careers API |
| IBM | Entry-level and internship roles in India | Its careers search |
| Company job boards | Junior roles in India at Stripe, MongoDB, Rubrik, Hevo Data, CRED, Meesho, Bosch and others (`boards` in `config/sources.json`) | Greenhouse, Lever and SmartRecruiters public feeds |
| Hand-checked picks | Jobs found in Gmail alerts and web searches (`config/picks.json`) | Edited by hand; expire like other posts |
| Telegram | Fresher drives posted in public channels (`config/sources.json`) | `t.me/s/<channel>` web preview |
| OffCampusJobs4u, Freshershunt | Off-campus drives and internships | RSS |
| Infopark, Technopark | Kerala IT park openings, including walk-ins and deadlines | Official job boards |
| Unstop | Open jobs and internships for freshers and students, with pay and deadlines | Public listing API |
| Foundit | Fresher, trainee, junior and intern tech roles from the last 14 days in the cities in `config/sources.json` | Its public job sitemaps; title and company are read from the job link |
| Shine | Walk-in drives in Chennai, Bengaluru, Kochi, Thiruvananthapuram and Coimbatore | Its public walk-in search pages |
| Arbeitnow | Germany jobs with visa sponsorship | Public API |
| Remotive | Remote junior roles open to India | Public API |
| Gmail (optional) | Your job-alert emails (Indeed, LinkedIn, Naukri, Wellfound…) | Gmail API + Gemini free tier, see below |

Each source is independent: if one is blocked on a given day, the rest still update. The site's "Sources checked" panel shows each one's status.

Jobs disappear the day after their deadline. Deadlines come from the job boards, or from lines like “Last date: 10th Dec” in Telegram, blog and email posts. Posts with no deadline disappear 30 days after they were posted, and other jobs after 21 days without being seen again. Non-tech roles and roles that are clearly senior are filtered out.

Kochi roles are listed first in every tab; the sort you pick applies within the Kochi part and the rest.

## App

A Flutter app for Android and the web lives in [`app/`](app/README.md). Every push builds a signed APK on the Releases page, and the app updates itself from there.

## Refresh

- **Automatic**: daily at 07:00 IST.
- **On demand**: press **Refresh now** on the site (or Actions → *Refresh jobs* → **Run workflow**). New data is live in about 5 minutes.

## Change what it searches

Edit `config/sources.json`: LinkedIn keywords and cities, Telegram channels, RSS feeds, Workday companies, Amazon and Microsoft queries. Commit the change; the next run uses it.

## Optional: Gmail job alerts

Add four repository secrets (Settings → Secrets and variables → Actions):

1. `GEMINI_API_KEY`: a free key from https://aistudio.google.com/apikey
2. `GMAIL_CLIENT_ID` and `GMAIL_CLIENT_SECRET`: in Google Cloud Console, create an OAuth client of type *Desktop app* with the Gmail API enabled.
3. `GMAIL_REFRESH_TOKEN`: run `python scraper/gmail_token.py` locally once and paste the token it prints.

Only the extracted job fields and their original apply links are saved. Email text and Gmail links never reach the repository.

## Moving your Applied / Deleted marks

Marks are stored in the browser. Use **Export marks** on one device and **Import marks** on another.

## Referrals tab (private)

Paste posts from a private referral group, or load a Telegram Desktop export (`result.json`), in the **Referrals** tab. They are read by `docs/referrals.js` and stored only in that browser. This repo and site are public, so never commit the posts. Each device needs its own paste.

## Sync across devices (optional)

Sign in with Google from **Your marks** to keep Applied, Deleted and Referrals the same on every device. It uses a free Supabase project:

1. Create a project at supabase.com and run `supabase/schema.sql` in its SQL editor.
2. In Google Cloud, create an OAuth client (Web application) with the redirect URI `https://<project>.supabase.co/auth/v1/callback`. Add its client ID and secret under Supabase → Authentication → Sign In / Providers → Google.
3. In Supabase → Authentication → URL Configuration, set the Site URL to this site's address, for example `https://<user>.github.io/personal-job-finder-radar/`, and add it as a redirect URL.
4. Put the project URL and its anon (publishable) key in `docs/sync-config.js`. Both are public by design; row-level security means each Google account can only read its own rows.

Without these settings the site works as before, with everything kept in the browser.

## Keep it running

GitHub pauses scheduled workflows in a repository with no activity for 60 days. The daily data commit normally counts as activity. If the site ever says the refresh looks late, open the Actions tab and re-enable the workflow.
