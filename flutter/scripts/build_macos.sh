#!/bin/bash
set -euo pipefail

project="$(cd "$(dirname "$0")/.." && pwd -P)"
output="$project/dist/macos"
configuration="$project/firebase.macos.local.json"
flutter_command="${DIA_FLUTTER_BIN:-}"

if [[ -z "$flutter_command" ]]; then
  flutter_command="$(command -v flutter || true)"
fi
if [[ -z "$flutter_command" && -x /Users/swethajaganmohan/Documents/Codex/.tools/dietograms/bin/flutter ]]; then
  flutter_command=/Users/swethajaganmohan/Documents/Codex/.tools/dietograms/bin/flutter
fi
if [[ -z "$flutter_command" && -x /tmp/dia-flutter-bin/run-flutter ]]; then
  flutter_command=/tmp/dia-flutter-bin/run-flutter
fi
if [[ -z "$flutter_command" ]]; then
  echo 'Install Flutter and add its bin folder to PATH, or set DIA_FLUTTER_BIN.' >&2
  exit 1
fi
if [[ ! -f "$configuration" ]]; then
  echo 'Add firebase.macos.local.json with the registered Mac Firebase build settings.' >&2
  exit 1
fi

# Swift package targets also need the team when signing is set for the build.
development_team="$(python3 - "$project/macos/Runner.xcodeproj/project.pbxproj" <<'PY'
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
  echo 'Select a development team for Runner in macos/Runner.xcworkspace.' >&2
  exit 1
fi

# Copy source without Finder metadata so it cannot invalidate app signing.
stage="$(mktemp -d "${TMPDIR:-/tmp}/dietograms-mac.XXXXXX")"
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
"$flutter_command" build macos --release --config-only --no-pub \
  --dart-define-from-file="$configuration"

# Xcode can create or download the development profile for the configured team.
# Flutter's macOS build command does not forward provisioning permission flags.
xcrun xcodebuild \
  -workspace "$stage/macos/Runner.xcworkspace" \
  -scheme Runner \
  -configuration Release \
  -destination 'platform=macOS' \
  -derivedDataPath "$stage/build/macos" \
  -clonedSourcePackagesDirPath "$stage/build/macos/SourcePackages" \
  -allowProvisioningUpdates \
  -allowProvisioningDeviceRegistration \
  "OBJROOT=$stage/build/macos/Build/Intermediates.noindex" \
  "SYMROOT=$stage/build/macos/Build/Products" \
  CODE_SIGN_STYLE=Automatic \
  'CODE_SIGN_IDENTITY=Apple Development' \
  "DEVELOPMENT_TEAM=$development_team" \
  COMPILER_INDEX_STORE_ENABLE=NO \
  -quiet \
  build

app="$stage/build/macos/Build/Products/Release/Dietograms.app"
if [[ ! -d "$app" ]]; then
  echo 'The Mac build did not produce Dietograms.app.' >&2
  exit 1
fi
# Refuse to package a stale app under the latest release name.
python3 - "$project/pubspec.yaml" "$app/Contents/Info.plist" <<'VERIFY_VERSION'
from pathlib import Path
import plistlib
import sys
source = Path(sys.argv[1]).read_text()
version = next(line.split(':', 1)[1].strip() for line in source.splitlines() if line.startswith('version:'))
name, number = version.split('+', 1)
with open(sys.argv[2], 'rb') as file:
    built = plistlib.load(file)
if built.get('CFBundleShortVersionString') != name or str(built.get('CFBundleVersion')) != number:
    raise SystemExit('The Mac build version does not match the current source. Packaging stopped.')
print('Verified Mac release ' + version)
VERIFY_VERSION
codesign --verify --deep --strict "$app"
mkdir -p "$output"
if [[ -e "$output/Dietograms.app" ]]; then
  rm -rf "$output/Dietograms.app"
fi
ditto --norsrc --noextattr "$app" "$output/Dietograms.app"
codesign --verify --deep --strict "$output/Dietograms.app"
ditto -c -k --norsrc --noextattr --keepParent \
  "$output/Dietograms.app" "$output/Dietograms-Mac.zip"

echo "Mac app saved to $output/Dietograms.app"
echo "Downloadable archive saved to $output/Dietograms-Mac.zip"
if [[ "${DIA_LAUNCH_APP:-0}" == 1 ]]; then
  open "$output/Dietograms.app"
fi
