#!/bin/bash
set -euo pipefail
project="$(cd "$(dirname "$0")/.." && pwd -P)"
python3 - "$project/pubspec.yaml" <<'VERSION'
from pathlib import Path
import sys
version=next(line.split(':',1)[1].strip() for line in Path(sys.argv[1]).read_text().splitlines() if line.startswith('version:'))
print('Building Dietograms ' + version + ' for macOS (signed release).')
VERSION
DIA_LAUNCH_APP=1 bash "$project/scripts/build_macos.sh"
