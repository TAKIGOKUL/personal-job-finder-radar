#!/usr/bin/env bash
# tool/build.sh apk <build number> | web     Uses the same Supabase settings as the website (docs/sync-config.js).
set -euo pipefail
cd "$(dirname "$0")/.."
cfg() { sed -nE "s/^ *$1: *\"([^\"]*)\".*/\1/p" ../docs/sync-config.js; }
defs=(--dart-define="SUPABASE_URL=$(cfg url)" --dart-define="SUPABASE_KEY=$(cfg anonKey)")
case "$1" in
  apk)
    : "${JOB_RADAR_KEY:?Set JOB_RADAR_KEY to the path of key.properties}"
    flutter build apk --release --target-platform android-arm64,android-arm --build-name "1.0.$2" --build-number "$2" "${defs[@]}" ;;
  web) flutter build web --release --no-web-resources-cdn --base-href /personal-job-finder-radar/app/ "${defs[@]}" ;;
  *) echo "usage: build.sh apk <build number> | web" >&2; exit 2 ;;
esac
