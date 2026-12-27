#!/usr/bin/env bash
# Explicit cloud build entry point: retain APK/AAB in ShipThis, never publish.
set -euo pipefail
project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$project_dir"
shipthis_bin="${SHIPTHIS_BIN:-shipthis}"
if [[ "$#" == 1 && "$1" == --dry-run ]]; then
  exec "$shipthis_bin" game ship --platform android --dryRun
fi
if [[ "$#" != 0 ]]; then
  printf 'Usage: bash tools/shipthis/build_android.sh [--dry-run]\n' >&2
  exit 2
fi
mkdir -p build/android
log_file="build/android/shipthis-$(date -u +%Y%m%dT%H%M%SZ).log"
"$shipthis_bin" game ship --platform android --follow --skipPublish 2>&1 | tee "$log_file"
