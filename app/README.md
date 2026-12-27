# Job Radar app

Flutter app for Android and the web. It reads the same `docs/data/jobs.json` as the website and applies the same rules.

- `lib/site_rules.g.dart` is generated from `docs/app.js`: `node tool/site_logic.js rules > lib/site_rules.g.dart`. `test/parity_test.dart` fails if the app and website disagree.
- `lib/scraper_rules.g.dart` is generated from `scraper/radar.py`: `python3 tool/scraper_rules.py > lib/scraper_rules.g.dart`. Email jobs use these rules.
- `lib/mail.dart` reads extra Gmail accounts over IMAP with a Google app password: Android only, read-only, on the device. Passwords are kept in Android's encrypted storage.
- `lib/alerts.dart` plans the daily job alerts and refreshes jobs in the background.
- Google sign-in needs `jobradar://login-callback` in Supabase under Authentication > URL Configuration > Redirect URLs. Without it, sign-in ends on the website.
- `lib/theme.dart` holds every colour and shape.
- `tool/build.sh apk <build number>` needs `JOB_RADAR_KEY` (path to `key.properties`); `tool/build.sh web` builds the web app.
- Every push to `main` publishes a signed APK on GitHub Releases. The app checks there and updates itself.
- Keep the signing key safe. Android refuses updates signed with any other key.
