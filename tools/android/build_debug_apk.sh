#!/usr/bin/env bash
# Run from any directory after configuring Godot's Android editor settings.
set -euo pipefail
project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
godot_bin="${GODOT_BIN:-godot}"
sdk_dir="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
if ! command -v "$godot_bin" >/dev/null 2>&1; then
  printf 'Godot executable missing. Set GODOT_BIN to the Godot 4.5 stable executable.\n' >&2
  exit 2
fi
version_output="$("$godot_bin" --headless --version)"
case "$version_output" in
  4.5.stable|4.5.stable.*) ;;
  *) printf 'Expected Godot 4.5 stable; found %s\n' "$version_output" >&2; exit 2 ;;
esac
if [[ -z "$sdk_dir" || ! -x "$sdk_dir/build-tools/35.0.0/apksigner" || ! -x "$sdk_dir/build-tools/35.0.0/aapt" ]]; then
  printf 'Set ANDROID_HOME to an SDK with Build-Tools 35.0.0 (apksigner and aapt). See docs/ANDROID_PLAYTEST.md.\n' >&2
  exit 2
fi
if [[ -z "${JAVA_HOME:-}" || ! -x "$JAVA_HOME/bin/java" ]]; then
  printf 'Set JAVA_HOME to a JDK (17 recommended). Also configure this path in Godot Editor Settings.\n' >&2
  exit 2
fi
output_dir="$project_dir/build/android"
mkdir -p "$output_dir"
candidate="$(mktemp "$output_dir/.debug-XXXXXXXX.apk")"
trap 'rm -f -- "$candidate"' EXIT
"$godot_bin" --headless --path "$project_dir" --editor --import --quit 2>&1 | tee "$output_dir/import.log"
"$godot_bin" --headless --path "$project_dir" --export-debug "Android Debug" "$candidate" 2>&1 | tee "$output_dir/debug-export.log"
if [[ ! -s "$candidate" ]]; then
  printf 'Export produced no APK. Read build/android/debug-export.log.\n' >&2
  exit 1
fi
"$sdk_dir/build-tools/35.0.0/apksigner" verify --verbose --print-certs "$candidate" 2>&1 | tee "$output_dir/debug-signature.log"
badging="$("$sdk_dir/build-tools/35.0.0/aapt" dump badging "$candidate")"
printf '%s\n' "$badging" > "$output_dir/debug-manifest.txt"
if [[ "$badging" != *"package: name='com.builditdontbreakit.game'"* || "$badging" != *"application-debuggable"* || "$badging" != *"'arm64-v8a'"* ]]; then
  printf 'APK manifest does not match the debug playtest package/ABI. Read build/android/debug-manifest.txt.\n' >&2
  exit 1
fi
final_apk="$output_dir/build-it-dont-break-it.apk"
mv -f -- "$candidate" "$final_apk"
sha256sum "$final_apk" | tee "$output_dir/build-it-dont-break-it.apk.sha256"
printf 'Verified debug APK: %s\n' "$final_apk"
