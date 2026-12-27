# ShipThis APK and Play Store AAB configuration

Configured **2026-12-26**, using the existing Pocket Workshop build workflow as a reference. This game has its own project, package, and signing key. No Pocket Workshop gameplay, ad integrations, analytics, project ID, or signing credentials were copied.

## Current setup

| Setting | Value |
| --- | --- |
| ShipThis game | Build It, Don't Break It |
| Project ID | `44b19b03-b5bf-4e79-8a07-1d5b52ff6e33` |
| Android package | `com.builditdontbreakit.game` |
| Engine family | Godot `4.5`; check the job log for the exact patch/template used by ShipThis |
| Source version / initial remote build counter | `0.1.0` / `1` |
| Primary preset | `Android`: Gradle, AAB, API **36**, ARM64 |
| Signing | A dedicated real upload keystore has been created and stored in ShipThis; demo credentials disabled |
| Publication | The supplied build wrapper always passes `--skipPublish` |
| Artifacts | Retained in ShipThis by default, matching Pocket Workshop's workflow |
| Google Play API key | **Not configured**; credential creation requires explicit owner approval |
| Cloud builds | **None started for this game during configuration** |

The stable `.game` package replaces the prototype-only `.prototype` identifier used during the previous local-export preparation. The earlier local attempt produced no APK. All current presets, host scripts, tests, and installation instructions use the stable package.

A successful ShipThis dry run selected **60 runtime files** and confirmed that builds can be requested with `--skipPublish` while the Google Play API key is absent. That dry run did not upload source or create a job. A signed APK/AAB has **not** yet been produced or inspected for this game; Android/device and Play acceptance remain unverified.

## Build APK and AAB in the cloud

The CLI is already installed and authenticated on this workstation (`shipthis 0.1.62`). No local Android SDK, JDK, Gradle installation, or export-template installation is needed for the ShipThis cloud workflow. If the Android build template directory is absent, ShipThis installs it on the builder. See [ShipThis's Android export methods](https://shipth.is/docs/guides/android-export-methods).

From this project root, inspect the source selection and current version first:

```bash
shipthis game details
bash tools/shipthis/build_android.sh --dry-run
```

When a build is wanted, run:

```bash
bash tools/shipthis/build_android.sh
```

The wrapper runs:

```bash
shipthis game ship --platform android --follow --skipPublish
```

It retains the signed AAB and generated installable APK in ShipThis, without downloading or sending them to Google Play, and saves the job log under `build/android/shipthis-TIMESTAMP.log`. This is a release export: the debug-only FPS overlay is intentionally disabled. Keep `--skipPublish` on direct commands too; the CLI's default shipping command can include publishing.

If both artifacts should be downloaded as part of a future build instead:

```bash
mkdir -p build/android
shipthis game ship --platform android --follow --skipPublish \
  --download build/android/build-it-dont-break-it.aab \
  --downloadAPK build/android/build-it-dont-break-it.apk
```

Use real signing for artifacts intended for this app's Play entry. Do not use `--useDemoCredentials`, reset the remote counter, or replace the upload key for later versions. Check `shipthis game details` before each build and record the actual version/code in the job log; the initial source values do not establish what a future job's incremented counter will be.

## Source selection

`shipthis.json` includes only:

- `project.godot` and `export_presets.cfg`.
- Runtime assets, scenes, scripts (including `.uid` files), resources, and addons.

It excludes caches, repository/editor/agent/AWS configuration, local Android build outputs/templates, documentation, test code, tooling, screenshots/validation data, environment files, and private-key/keystore formats. Godot's own export exclusions are separate from ShipThis's source-upload rules. If a future native integration needs custom `android/` source, review the allowlist before enabling that integration; the present game has no such dependency.

No release passwords, keystores, Google service-account JSON, or CLI access tokens are stored in the repository. The local export preset's release-signing fields are blank; ShipThis supplies the game-specific signing configuration on the builder.

## Google Play connection and publication

The build/signing configuration is separate from automated Play publishing. The new project has a signing key, but **no Google Play Service Account API Key**. The attempted credential-creation action was rejected by automatic approval review because persistent Google Cloud/Play account access needed explicit authorization. No alternate credential path was used. Creating/connecting those Google credentials remains pending owner approval.

This does not require publishing the game: ShipThis's dry run explicitly offered `--skipPublish` for building without the Google Play API key. An owner can later upload a signed AAB manually in Play Console, or authorize the service-account connection for automated uploads. The Play Console app, app-signing enrollment, store listing, declarations, and release track still need their own setup. No Play Console app or release was created in this pass.

API **36** is selected to match the current [Google Play target API policy](https://developer.android.com/google/play/requirements/target-sdk). A configured target SDK alone does not prove acceptance: inspect the actual bundle's manifest, signature, native-library/page-size compatibility, and Play Console validation after the first successful build.

## Optional local debug APK

The previous local workflow remains under a separate **`Android Debug`** preset. It produces an APK using prebuilt templates and requires the local SDK/JDK/template setup described in [ANDROID_PLAYTEST.md](ANDROID_PLAYTEST.md). Its helper now selects that preset explicitly:

```bash
bash tools/android/build_debug_apk.sh
```

The primary cloud `Android` preset is an AAB preset and must not be used as the local helper's debug-APK target. The debug preset uses local debug signing; the cloud APK uses this game's ShipThis upload key. Android will not install one over the other with `-r` if their certificates differ. Choose one source for a test sequence or explicitly handle the installed app's data/signature mismatch.

The existing [device checklist](ANDROID_PLAYTEST.md#6-on-device-checks) still applies to the cloud APK, except that a ShipThis release APK will not show the debug overlay. Cloud compilation does not replace physical-device validation.

## Validation

Completed during configuration:

- New ShipThis game created with the stable package, Godot 4.5 family, version `0.1.0`, demo signing disabled.
- Dedicated upload keystore created in ShipThis without exporting its private material locally.
- Real CLI dry run selected 60 runtime files, including resource sidecars and GDScript UIDs; no build/upload/publish steps ran.
- Cloud AAB / API 36 and optional local APK presets checked by Godot preparation tests.
- Local helper adjusted to select `Android Debug`, with stable package verification.
- Build-wrapper tests confirm the default includes `--skipPublish`, dry-run mode does not request a build, unknown publishing options are rejected, and CLI failures survive log capture.

Re-run local checks:

```bash
python3 tests/test_shipthis_configuration.py
python3 tests/test_android_build_helper.py
bash -n tools/shipthis/build_android.sh
bash -n tools/android/build_debug_apk.sh
godot --headless --path . --editor --import --quit
godot --headless --path . --fixed-fps 60 --script tests/android_playtest_test.gd
```

These tests do not submit cloud jobs. Cloud compilation, artifact inspection, Android runtime testing, Google credential creation, and store publication are not claimed as complete.
