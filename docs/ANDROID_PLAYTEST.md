# First physical Android playtest

Local-toolchain audit prepared **2026-12-25** for **Godot 4.5.stable.official.876b29033**, updated **2026-12-26** for the separate **Android Debug** preset and stable `.game` package. This is the optional local-build/device runbook, not an Android compatibility certificate.

**ShipThis is now the primary APK/AAB build workflow; local SDK setup below is optional for cloud builds.** See [SHIPTHIS.md](SHIPTHIS.md). The primary `Android` preset now uses Gradle/AAB/API 36; `Android Debug` preserves this guide's local prebuilt-template APK workflow. The stable package was selected before any APK was built.

**Current result: the real debug export attempt failed with exit code 1; no APK was created. No physical device installation or playtest has been completed.** Desktop checks and a mocked build-helper test do not establish Android compatibility.

## 1. Existing preset and host audit

| Item | Configuration / observed state |
| --- | --- |
| Local preset | `Android Debug`, signed debug APK, prebuilt templates (`use_gradle_build=false`) |
| Package | `com.builditdontbreakit.game`, version `0.1.0`, code `1` |
| Architecture | ARM64 only (`arm64-v8a`); ARMv7 and x86 are disabled |
| Output | `build/android/build-it-dont-break-it.apk` |
| Rendering | Mobile, including the mobile-platform renderer override |
| Networking | Internet permission disabled; no network gameplay dependencies |
| Export exclusions | Tests, validation data/images, documentation, and host tooling |
| Engine | Godot **4.5 stable** bundled binary available; the Snap wrapper is unusable in this container |
| Java | OpenJDK **21.0.13.1** installed, including `javac` and `keytool`; Java SDK path was not configured in the temporary Godot editor profile |
| Recommended Java | OpenJDK **17** is the Godot 4.5 recommendation; it is not installed here. Higher versions are supported, so installed Java 21 is not itself a missing-JDK blocker |
| SDK | `/usr/lib/android-sdk/` has only distribution Platform-Tools **34.0.4**; no complete SDK found at the usual user/opt paths |
| Missing SDK tools | Command-line Tools / `sdkmanager`, Build-Tools **35.0.0** (`apksigner`, `aapt`, `zipalign`), Android SDK Platform **35** |
| Export templates | No matching `4.5.stable/android_debug.apk` or `android_release.apk` found in the normal or temporary template locations checked |
| Debug signing | No usable debug keystore configured in the tested editor profile/preset |

Godot's exporter also reported unconfigured/invalid Java and Android SDK editor paths. Having `java` or `adb` on `PATH` alone did not satisfy its validation. The attempt used a writable temporary editor profile at `/tmp/bridge-godot`; do not confuse that profile with a developer's normal editor settings.

The preset, renderer, orientation, safe-area implementation, touch implementation, solver, materials, level data, and game-state architecture were inspected. This preparation adds only a debug HUD component, host build tooling/tests, documentation, and broader export exclusions. Solver equations, material tuning, levels, and construction behavior are unchanged.

## 2. Install and configure the toolchain

These commands target **Linux / Bash**. On WSL, build in WSL but connect the phone through working USB forwarding, or install/use ADB on the Windows host. A working ADB connection is a separate prerequisite from producing an APK.

Install OpenJDK 17 if using the recommended baseline, and install Android Studio or Google's Android Command-line Tools. Avoid treating the distribution's partial `/usr/lib/android-sdk` as a complete setup. See the [Godot 4.5 Android export guide](https://docs.godotengine.org/en/4.5/tutorials/export/exporting_for_android.html).

Set paths for your installed tools. The following JDK 17 path is the usual Ubuntu/Debian path; if deliberately using this host's installed JDK 21, use `/usr/lib/jvm/java-21-openjdk-amd64` instead.

```bash
export GODOT_BIN=/snap/godot4/current/Godot_v4.5-stable_linux.x86_64
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
export ANDROID_HOME="$HOME/Android/Sdk"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export PATH="$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/cmdline-tools/latest/bin:$PATH"

"$GODOT_BIN" --headless --version
"$JAVA_HOME/bin/java" -version
"$JAVA_HOME/bin/javac" -version
```

Place Android Command-line Tools so that `"$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager"` exists. Install the SDK packages specified for Godot 4.5, accepting licenses interactively:

```bash
"$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$ANDROID_HOME" --licenses
"$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$ANDROID_HOME" \
  "platform-tools" "build-tools;35.0.0" "platforms;android-35" \
  "cmdline-tools;latest" "cmake;3.10.2.4988404" "ndk;28.1.13356709"

"$ANDROID_HOME/platform-tools/adb" version
"$ANDROID_HOME/build-tools/35.0.0/apksigner" version
```

The CMake/NDK entries are part of the documented full toolchain. This preset packages precompiled templates rather than compiling native code with Gradle; do not enable Gradle merely for this playtest.

Install the export templates for **exactly 4.5 stable** using **Editor → Manage Export Templates**. Download/install the matching `.tpz` from the [official 4.5-stable release](https://github.com/godotengine/godot-builds/releases/tag/4.5-stable), not templates for another patch version. On Linux, the default destination is:

```text
${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/4.5.stable/
    android_debug.apk
    android_release.apk
```

Both files were required by the exporter's configuration check, even for the debug attempt. If you redirect `XDG_DATA_HOME`, install templates into that profile too, or use the preset's custom-template paths in the editor. Keep the same editor profile/environment when configuring and exporting.

Create a local **debug-only** keystore if you do not already have one. Reuse the existing debug key for subsequent installs over the same package. This does not create or configure release signing:

```bash
mkdir -p "$HOME/.android"
export GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$HOME/.android/build-it-debug.keystore"
export GODOT_ANDROID_KEYSTORE_DEBUG_USER=androiddebugkey
export GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD=android

if [ ! -f "$GODOT_ANDROID_KEYSTORE_DEBUG_PATH" ]; then
  "$JAVA_HOME/bin/keytool" -genkeypair \
    -keystore "$GODOT_ANDROID_KEYSTORE_DEBUG_PATH" \
    -storetype JKS -storepass android -keypass android \
    -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 \
    -dname "CN=Android Debug,O=Android,C=US"
fi
```

Open the project with the same environment:

```bash
"$GODOT_BIN" --editor --path .
```

Set **Editor → Editor Settings → Export → Android**:

- **Java SDK Path**: the actual `JAVA_HOME` directory.
- **Android SDK Path**: the actual `ANDROID_HOME` directory.
- If not using the three keystore environment variables above, configure the same debug keystore, alias, and password in Editor Settings.

The SDK/JDK environment variables are used by the tools, but they do **not** replace these Godot editor settings. The debug-keystore environment overrides are supported by the [Android export platform](https://docs.godotengine.org/en/4.5/classes/class_editorexportplatformandroid.html). Close the editor before running a headless export.

## 3. Generate and verify a debug APK

Run from the project root, after the setup above:

```bash
bash tools/android/build_debug_apk.sh
```

The helper checks the engine version and basic host tools, imports resources, exports to a unique temporary APK, verifies its signature, checks its package/ARM64/debug manifest properties, and only then replaces the final APK. It saves import/export/signature logs, manifest badging, and a SHA-256 digest under `build/android/`. Failed attempts remove their temporary candidate and do not promote it over a previous artifact. A previous APK remaining after a failure is **not** evidence of a new successful build.

The equivalent underlying Godot export commands are:

```bash
mkdir -p build/android
"$GODOT_BIN" --headless --path . --editor --import --quit
"$GODOT_BIN" --headless --path . --export-debug "Android Debug" \
  build/android/build-it-dont-break-it.apk

"$ANDROID_HOME/build-tools/35.0.0/apksigner" verify --verbose --print-certs \
  build/android/build-it-dont-break-it.apk
"$ANDROID_HOME/build-tools/35.0.0/aapt" dump badging \
  build/android/build-it-dont-break-it.apk
```

Check the command exit codes. Badging must identify `com.builditdontbreakit.game`, `arm64-v8a`, and `application-debuggable`; also record the actual `sdkVersion` / `targetSdkVersion`. The current non-Gradle preset does not explicitly override the template's SDK manifest levels. No network permission is requested by the preset; the built APK manifest is the final authority.

Do not use `--export-release` for this first playtest. The debug overlay is intentionally unavailable in release exports. Its release guard is covered by desktop logic tests; a release APK has not been built or run here.

## 4. Install and launch on one physical phone

Use a phone that advertises **arm64-v8a** and meets the Mobile renderer baseline. Godot documents Android 9.0+ and Vulkan support for Mobile exports; choose a known Vulkan-capable device, then verify the actual renderer/driver in the launch log. These engine requirements are not a claim that this APK has been validated. See [Godot's exported-project system requirements](https://docs.godotengine.org/en/4.5/about/system_requirements.html#exported-godot-project).

Enable Developer Options and USB debugging, connect/unlock the phone, and accept the computer's RSA authorization prompt on the phone. Commands below use `-d` to target exactly one USB device; for multiple physical devices, replace `-d` with `-s YOUR_DEVICE_SERIAL`.

```bash
adb devices -l
adb -d shell getprop ro.product.model
adb -d shell getprop ro.build.version.release
adb -d shell getprop ro.product.cpu.abilist
adb -d shell wm size
adb -d shell wm density
adb -d shell getconf PAGE_SIZE

adb -d install -r build/android/build-it-dont-break-it.apk
adb -d shell am start -W \
  -a android.intent.action.MAIN \
  -c android.intent.category.LAUNCHER \
  -p com.builditdontbreakit.game
```

`-r` retains app data when the installed package was signed by the same key. If installation reports a signature mismatch, use the original debug keystore or explicitly remove the old installation after deciding its data may be discarded. The helper does not uninstall anything. An `unauthorized` or `offline` device has not passed installation readiness. A 32-bit-only phone cannot install this ARM64 preset.

## 5. Collect evidence during the playtest

After the app launches, collect logs for its process in another terminal; stop capture with Ctrl+C:

```bash
playtest_pid="$(adb -d shell pidof -s com.builditdontbreakit.game | tr -d '\r')"
test -n "$playtest_pid"
adb -d logcat --pid="$playtest_pid" -v threadtime > build/android/device-logcat.txt
```

If startup crashes before a PID can be captured, save the Godot/Android runtime error buffer:

```bash
adb -d logcat -d -v threadtime 'godot:V' 'AndroidRuntime:E' '*:S' \
  > build/android/device-startup-errors.txt
```

Capture a screen showing the safe-area layout and debug timing:

```bash
adb -d exec-out screencap -p > build/android/device-playtest.png
adb -d shell dumpsys gfxinfo com.builditdontbreakit.game framestats \
  > build/android/device-gfxinfo.txt
```

`gfxinfo` is supplementary: Vulkan/SurfaceView rendering may not be fully represented there. The overlay's FPS is process frames divided by accumulated process delta; average/peak milliseconds describe the current roughly half-second window, including frame pacing. They are **not GPU execution time or solver-only time**. Fixed-FPS test runs and time scaling can affect these readings; use an ordinary APK launch for measurements. Record phone model, OS, screen refresh rate, orientation, battery/thermal condition, APK digest, and the scenario alongside the numbers.

## 6. On-device checks

| Area | Procedure / evidence to record |
| --- | --- |
| Cold start | Launch normally, confirm readable text, original scene/icon, no shader/resource errors, and an updating DEBUG overlay. Record renderer/device from logs. |
| Orientation | Rotate the phone to portrait and 180°. Setting `0` is default locked landscape, not sensor landscape; the app should remain in the chosen landscape orientation. Multi-window/OS overrides need observation rather than an assumed result. |
| Viewport | Confirm circles stay round, the full construction gap/HUD are visible, and extra aspect-ratio space is letterboxed. No stretch to portrait is expected. |
| Cutouts | On a cutout device check header, budget, toolbar, overlay, and result button against the notch/camera hole and gesture bar. Optionally use the device's developer cutout simulation; restore its previous setting afterward. |
| System UI | Reveal/hide navigation/status bars; allow up to one second for safe-area refresh. Check controls remain reachable when immersive mode resumes. |
| Construction | Tap endpoints and drag both directions. Check preview and committed endpoints agree. Retry an invalid endpoint and cancel by tapping outside. |
| UI isolation | Drag from the construction area onto Test bridge, Steel, Clear, Undo, and Restart, then release. None should activate from that drag. A fresh intentional tap should activate once. Repeat with a second finger and with rapid taps. |
| Interruption | During a drag, open the notification shade, switch apps, lock/unlock, and resume. Check for stuck gestures or an unintended pending placement. Existing canceled-touch cleanup is implemented; actual OS delivery/focus behavior remains unverified. |
| Crossing | Load Example bridge → Test bridge. Confirm success; Restart must restore the editable design. Clear and test the empty gap; verify falling feedback. |
| Frame pacing | Record overlay averages/peaks while idle, building, crossing, breaking a weak deck, and restarting. Repeat several crossings and after 10 minutes for thermal effects. Record the phone's refresh rate; a single shader-startup spike is different from persistent stutter. |
| Touch size | Check fingers can reliably hit toolbar/result buttons without neighbors. Existing density sizing targets 48 dp but caps at 96 design pixels; very small/high-DPI screens or extreme safe insets may undershoot. |
| Audio | This prototype remains silent; optional cue hooks contain no bundled audio. Silence is not an Android audio regression. |
| Exit/resume | Check Android Back, Home, and cold relaunch. No persistence between launches is promised; record lifecycle problems without changing gameplay or orientation settings during diagnosis. |

Do not tune the solver, materials, or level to hide a device problem during this pass. Record reproducible cases for a later change.

## 7. Audit findings and desktop verification

- **Orientation/scaling:** unchanged, verified by configuration tests: landscape `0`, 1280×720, `canvas_items` + `keep`.
- **Safe areas:** `DisplayServer.get_display_safe_area()` supplies physical safe bounds; existing code intersects these with the letterboxed content and maps to design coordinates before fitting the HUD. Resize and one-second polling already exist. New tests cover shifted window origins, cutouts inside letterbox bands, and cutouts intruding into content. The [Godot DisplayServer reference](https://docs.godotengine.org/en/4.5/classes/class_displayserver.html#class-displayserver-method-get-display-safe-area) describes the Android/iOS API; headless values cannot validate a real notch.
- **Safe-area limitations:** invalid/nonintersecting platform rectangles fall back to a full design viewport. A transient bar/cutout change can precede the next poll. Extreme insets can bring the fitted toolbar toward the construction area, and the touch-size cap may undershoot physical targets. These are playtest observations to collect, not compatibility guarantees.
- **Touch routing:** no production input change was needed. Construction captures native releases after world-origin gestures, ignores emulated mouse events for placement, and ignores secondary fingers. New tests inject native and emulated sequences over UI controls in both release orders. Physical Android event ordering, OS edge gestures, and interruptions still need the phone test.
- **Overlay:** added under the existing safe HUD container, ignoring mouse/touch. A [desktop-only Mobile Vulkan capture](../data/android-debug-overlay-desktop.png) was inspected for readable timing text and placement outside the construction area. It updates at about 2 Hz using constant-size counters. Release builds hide it, disable processing, and create no metric label. No autoload, game state, or physics dependency was added.
- **Rendering/resources:** the project uses GDScript, normal Godot 2D drawing/controls, `.tscn`/`.tres` resources, and an imported SVG. No C#, native extensions, external addons, custom shaders, or host-only runtime paths were found. Desktop import/resource loading and Mobile Vulkan rendering can check these paths, but not Android driver behavior. The source SVG launcher icon is 128×128; final launcher scaling/adaptive appearance is still a cosmetic device check. Debug tooling/data are excluded from exports.
- **Historical local export attempt (2026-12-25, when the legacy preset was still named `Android`):** `--headless --path . --export-debug Android build/android/build-it-dont-break-it.apk` returned **1**, citing missing debug/release templates, no configured debug key, invalid Java path, and missing SDK/build-tools paths. **No APK was produced.** The build helper also stopped with **2** on the actual partial SDK because Build-Tools 35.0.0 were absent.
- **Scope:** no gameplay mechanics, solver equations, material values, level geometry, game modes, progression, advertisements, analytics, or backend changes.

Recorded desktop results: **76** existing prototype assertions, **47** existing quality assertions, and **34** Android-preparation assertions passed after the cloud/local preset split (**157 total**). All **7** mocked build-helper test cases passed. The 120-frame headless startup check was clean. A desktop Mobile Vulkan launch on llvmpipe rendered the overlay without runtime errors; its timing values are desktop software-renderer measurements, not phone results. Android build/installation remains blocked as described above.

Re-run preparation checks:

```bash
"$GODOT_BIN" --headless --path . --editor --import --quit
"$GODOT_BIN" --headless --path . --quit-after 120
"$GODOT_BIN" --headless --path . --fixed-fps 60 --script tests/prototype_test.gd
"$GODOT_BIN" --headless --path . --fixed-fps 60 --script tests/quality_test.gd
"$GODOT_BIN" --headless --path . --fixed-fps 60 --script tests/android_playtest_test.gd
python3 tests/test_android_build_helper.py
bash -n tools/android/build_debug_apk.sh
```

The Python suite mocks command success/failure to check candidate cleanup and artifact promotion; its payloads are explicitly **not APKs**. No Android build or installation is implied by those tests passing. Headless import in the container also reports unavailable editor debug sockets; these are separate from resource parsing and the actual export blockers.
