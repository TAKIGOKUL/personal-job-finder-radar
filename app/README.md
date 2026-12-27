# Job Radar app

Flutter app for Android and the web. It reads `docs/data/jobs.json`, which the daily GitHub Action writes.

- `lib/site_rules.dart` holds the tabs, companies and patterns; `lib/rules.dart` uses them.
- **Refresh now** (`watchSearch` in `lib/store.dart`) opens the workflow on GitHub, follows its run and loads the new jobs when it is done.
- `lib/scraper_rules.g.dart` is generated from `scraper/radar.py`: `python3 tool/scraper_rules.py > lib/scraper_rules.g.dart`. Email jobs use these rules.
- `lib/mail.dart` reads extra Gmail accounts with Google's own sign-in: Android only, read-only, on the device. It needs this one-time setup in Google Cloud:
  1. Turn on the Gmail API.
  2. In Google Auth Platform > Data access, add the scope `https://www.googleapis.com/auth/gmail.readonly`.
  3. In Audience, add each Gmail address as a test user. In testing mode Google asks again every 7 days; publishing the app stops that, and Google then shows an "unverified app" warning.
  4. In Clients, create an Android client: package `com.takigokul.job_radar`, SHA-1 `6A:F4:19:B1:34:53:24:B9:41:93:D9:FA:65:16:B9:3B:60:66:E9:4F`.
- `lib/kit.dart` writes the email, cover letter and resume from a private kit file that you import under Me. Never commit a kit.
- Sync (`syncNow` in `lib/store.dart`): jobs, referrals and settings, one row each, newest change wins. Needs the current `supabase/schema.sql`.
- `lib/ask_ai.dart` hands a job to Claude or Gemini: shared into their Android apps, or through their sites. Gemini's site can't be prefilled, so the message is copied.
- `lib/compose.dart` opens a new Gmail message from the email saved under Me.
- `lib/home_widgets.dart` saves the numbers for the home screen widgets; `JobWidgets.kt` draws them.
- `lib/cv_parse.dart` finds details in a CV's text; `lib/cv_text.dart` reads the PDF with pdfrx (PDFium).
- `lib/alerts.dart` plans the daily job alerts and refreshes jobs in the background.
- `lib/signin.dart`: Google sign-in for sync returns to a temporary `127.0.0.1` address on the phone, so Supabase needs no extra redirect URL.
- `lib/theme.dart` holds every colour and shape.
- `tool/build.sh apk <build number>` needs `JOB_RADAR_KEY` (path to `key.properties`); `tool/build.sh web` builds the web app.
- Every push to `main` publishes a signed APK on GitHub Releases. The app checks there and updates itself.
- Keep the signing key safe. Android refuses updates signed with any other key.
