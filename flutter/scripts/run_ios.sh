#!/bin/bash
set -euo pipefail

project="$(cd "$(dirname "$0")/.." && pwd -P)"
flutter_command="${DIA_FLUTTER_BIN:-}"
if [[ -z "$flutter_command" ]]; then
  flutter_command="$(command -v flutter || true)"
fi
if [[ -z "$flutter_command" && -x /Users/swethajaganmohan/Documents/Codex/.tools/dietograms/bin/flutter ]]; then
  flutter_command=/Users/swethajaganmohan/Documents/Codex/.tools/dietograms/bin/flutter
fi
if [[ -z "$flutter_command" ]]; then
  echo 'Install Flutter or set DIA_FLUTTER_BIN to its executable.' >&2
  exit 1
fi

cd "$project"
python3 - <<'VERSION'
from pathlib import Path
version=next(line.split(':',1)[1].strip() for line in Path('pubspec.yaml').read_text().splitlines() if line.startswith('version:'))
print('Preparing Dietograms ' + version + ' for iPhone (release mode).')
VERSION
devices="$(mktemp "${TMPDIR:-/tmp}/dietograms-phones.XXXXXX")"
trap 'rm -f "$devices"' EXIT
echo 'Checking for your unlocked iPhone. Accept Trust on the phone if asked.'
"$flutter_command" devices --machine --device-timeout 20 > "$devices"
phone="$(python3 - "$devices" "${1:-}" <<'PY'
import json
import sys
with open(sys.argv[1]) as source:
    phones = [d for d in json.load(source)
              if d.get('targetPlatform') == 'ios' and not d.get('emulator')]
requested = sys.argv[2]
if requested:
    phones = [d for d in phones if d.get('id') == requested]
if len(phones) != 1:
    if not phones:
        print('No connected iPhone found. Connect it by USB, unlock it, tap Trust, and enable Developer Mode in Settings > Privacy & Security.', file=sys.stderr)
    else:
        print('More than one iPhone is connected. Run this script with the desired device ID:', file=sys.stderr)
        for phone in phones:
            print(phone['name'] + ': ' + phone['id'], file=sys.stderr)
    sys.exit(1)
print(phones[0]['id'])
PY
)"
DIA_FLUTTER_BIN="$flutter_command" bash "$project/scripts/build_ios.sh" "$phone"
