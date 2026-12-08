#!/bin/bash
set -euo pipefail

project="$(cd "$(dirname "$0")/.." && pwd -P)"
output="$project/dist/ios"
configuration="$project/firebase.ios.local.json"
flutter_command="${DIA_FLUTTER_BIN:-}"
destination='generic/platform=iOS'
if [[ -n "${1:-}" ]]; then
  destination="id=$1"
fi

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
  echo 'Add firebase.ios.local.json with the registered iPhone Firebase build settings.' >&2
  exit 1
fi

# Swift package targets also need the team when signing is set for the build.
development_team="$(python3 - "$project/ios/Runner.xcodeproj/project.pbxproj" <<'PY'
import json
import subprocess
import sys

project = json.loads(subprocess.check_output([
    '/usr/bin/plutil', '-convert', 'json', '-o', '-', sys.argv[1],
]))
objects = project['objects']
runner = next(item for item in objects.values()
              if item.get('isa') == 'PBXNativeTarget' and item.get('name') == 'Runner')
configurations = objects[runner['buildConfigurationList']]['buildConfigurations']
release = next(objects[key] for key in configurations if objects[key]['name'] == 'Release')
print(release['buildSettings'].get('DEVELOPMENT_TEAM', ''))
PY
)"
if [[ -z "$development_team" ]]; then
  echo 'Select a development team for Runner in ios/Runner.xcworkspace.' >&2
  exit 1
fi

# Copy source without Finder metadata so it cannot invalidate app signing.
stage="$(mktemp -d "${TMPDIR:-/tmp}/dietograms-ios.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
rsync -rlt \
  --exclude '/build/' \
  --exclude 'node_modules/' \
  --exclude '/dist/' \
  --exclude '/.dart_tool/' \
  --exclude '/.git/' \
  --exclude '/.idea/' \
  --exclude '/.flutter-plugins-dependencies' \
  --exclude 'ephemeral/' \
  --exclude '._*' \
  --exclude '.DS_Store' \
  "$project/" "$stage/"

cd "$stage"
"$flutter_command" pub get
if [[ "${DIA_SKIP_CHECKS:-0}" != 1 ]]; then
  "$flutter_command" analyze --no-pub
  "$flutter_command" test --no-pub --concurrency=2
fi
"$flutter_command" build ios --release --config-only --no-pub \
  --dart-define-from-file="$configuration"

# Xcode can create or download the development profile for the configured team.
# Apply the configured team to the app and its Swift package resource targets.
xcrun xcodebuild \
  -workspace "$stage/ios/Runner.xcworkspace" \
  -scheme Runner \
  -configuration Release \
  -destination "$destination" \
  -sdk iphoneos \
  -derivedDataPath "$stage/build/ios" \
  -clonedSourcePackagesDirPath "$stage/build/ios/SourcePackages" \
  -allowProvisioningUpdates \
  -allowProvisioningDeviceRegistration \
  "OBJROOT=$stage/build/ios/Build/Intermediates.noindex" \
  "SYMROOT=$stage/build/ios/Build/Products" \
  CODE_SIGN_STYLE=Automatic \
  'CODE_SIGN_IDENTITY=Apple Development' \
  "DEVELOPMENT_TEAM=$development_team" \
  COMPILER_INDEX_STORE_ENABLE=NO \
  -quiet \
  build

app="$stage/build/ios/Build/Products/Release-iphoneos/Runner.app"
if [[ ! -d "$app" ]]; then
  echo 'The iPhone build did not produce Runner.app.' >&2
  exit 1
fi
codesign --verify --deep --strict "$app"
mkdir -p "$output"
if [[ -e "$output/Runner.app" ]]; then
  rm -rf "$output/Runner.app"
fi
ditto --norsrc --noextattr "$app" "$output/Runner.app"
codesign --verify --deep --strict "$output/Runner.app"
ditto -c -k --norsrc --noextattr --keepParent \
  "$output/Runner.app" "$output/Dietograms-iPhone-Release.zip"

echo "iPhone app saved to $output/Runner.app"
echo "Downloadable archive saved to $output/Dietograms-iPhone-Release.zip"
if [[ -n "${1:-}" ]]; then
  xcrun devicectl device install app --device "$1" "$output/Runner.app"
  xcrun devicectl device process launch --device "$1" com.dietograms.dietograms
else
  echo 'To install and launch on a connected iPhone, rerun with its device ID as the first argument.'
fi
