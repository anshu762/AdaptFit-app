#!/usr/bin/env bash
# One-time setup: generates the android/ios/web runner folders around the existing lib/ code
# and applies the two Android settings AdaptFit needs. Safe to re-run.
set -euo pipefail
cd "$(dirname "$0")/.."

flutter create --platforms=android,ios,web --project-name adaptfit --org com.adaptfit .
flutter pub get

MANIFEST=android/app/src/main/AndroidManifest.xml
if [ -f "$MANIFEST" ] && ! grep -q "android.permission.INTERNET" "$MANIFEST"; then
  # Release builds need the INTERNET permission to reach the API.
  sed -i 's#<manifest xmlns:android="http://schemas.android.com/apk/res/android">#&\n    <uses-permission android:name="android.permission.INTERNET"/>#' "$MANIFEST"
  echo "Added INTERNET permission to AndroidManifest.xml"
fi

# flutter_secure_storage requires minSdk 23.
for f in android/app/build.gradle android/app/build.gradle.kts; do
  if [ -f "$f" ]; then
    sed -i -E 's/minSdk(Version)? ?=? ?flutter\.minSdkVersion/minSdk = 23/' "$f"
    echo "Set minSdk 23 in $f"
  fi
done

echo
echo "Done. Run the API (cd ../backend && npm run dev), then:"
echo "  flutter run                                    # Android emulator talks to 10.0.2.2:4000"
echo "  flutter run -d chrome                          # web, API at localhost:4000"
echo "  flutter run --dart-define=API_BASE_URL=https://your-api.example.com"
