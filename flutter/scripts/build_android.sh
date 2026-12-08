#!/bin/bash
set -euo pipefail

project="$(cd "$(dirname "$0")/.." && pwd -P)"
configuration="$project/firebase.android.local.json"
flutter_command="${DIA_FLUTTER_BIN:-}"
if [[ -z "$flutter_command" ]]; then
  flutter_command="$(command -v flutter || true)"
fi
if [[ -z "$flutter_command" && -x /tmp/dia-flutter-bin/run-flutter ]]; then
  flutter_command=/tmp/dia-flutter-bin/run-flutter
fi
if [[ -z "$flutter_command" ]]; then
  echo 'Install Flutter and add its bin folder to PATH, or set DIA_FLUTTER_BIN.' >&2
  exit 1
fi
if [[ ! -f "$configuration" ]]; then
  echo 'Add firebase.android.local.json with the registered Android Firebase build settings.' >&2
  exit 1
fi

cd "$project"
"$flutter_command" pub get
if [[ "${DIA_SKIP_CHECKS:-0}" != 1 ]]; then
  "$flutter_command" analyze
  "$flutter_command" test
fi
"$flutter_command" build apk --release --dart-define-from-file="$configuration"
mkdir -p "$project/dist/android"
cp "$project/build/app/outputs/flutter-apk/app-release.apk" "$project/dist/android/Dietograms.apk"
echo "Android test APK saved to $project/dist/android/Dietograms.apk"
