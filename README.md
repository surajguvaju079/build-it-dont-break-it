# Build It, Don't Break It

A standalone, playable 2D bridge-building puzzle prototype for **Godot 4.5 stable**, written in typed GDScript. Build a bridge across Sunny Gorge, then send a small delivery truck over it. Materials cost money; overloaded members turn red, deform, and snap. The first level includes an empty construction area, four fixed anchors, and an optional example truss.

![Sunny Gorge prototype](data/prototype-preview.png)

## Run in the editor

1. Open Godot **4.5** and import this folder's `project.godot`.
2. Allow the initial resource import to complete.
3. Press **F6** with `scenes/main/main.tscn` open, or **F5** to run the project.
4. Build a deck between the two upper gold anchors. Add triangles to brace it, then press **Test bridge**.
5. For an immediate crossing, press **Example bridge**, then **Test bridge**. The example costs **$502** of the **$1,150** budget.

No addons, external assets, accounts, network services, or autoloads are required. All current scenery and vehicle artwork is original vector drawing in GDScript; the SVG application icon is included. The current prototype is silent; optional sound cue hooks are available, but generated clips could not be transferred locally in this session. See [the quality-pass record](data/QUALITY_PASS.md).

From a terminal:

```bash
godot --editor --path .
godot --path .
```

Use `godot4` instead of `godot` if that is your installation's executable name. In the development container the Snap wrapper is unavailable, but the bundled executable works:

```bash
/snap/godot4/current/Godot_v4.5-stable_linux.x86_64 --editor --path .
```

## Gameplay quality improvements

Construction previews show price, span limits, endpoint targeting, and invalid-placement reasons before committing. A rejected endpoint keeps the starting joint selected for retry. Fixed anchors use square mounting plates; movable joints use circles. Selected materials show their maximum span and road/rope behavior, and a meter shows remaining budget.

During crossing, amber members carry heavier stress and red members with **!** markers are near/over capacity. The HUD shows crossing progress, stress ratio, and broken-member count. Cosmetic fragments, confetti, restart particles, and animated result panels improve feedback without changing collision behavior. Cancel and Restart clean up pending gestures and transitions.

## Controls

| Action | Mouse / keyboard | Touch |
| --- | --- | --- |
| Add a member | Click two grid points, or drag between them | Tap two points, or drag with one finger |
| Choose material | Wood, Steel, or Rope in the toolbar | Tap a material |
| Erase and refund | Toggle Erase, then click a member | Toggle Erase, then tap a member |
| Select and delete | Click a member, then Delete / Backspace | Use Erase |
| Cancel pending placement | Right click or Escape | Tap outside the construction area |
| Undo last member | Undo button or Z | Undo button |
| Test the bridge | Test bridge button or Space | Test bridge button |
| Restore bridge and truck | Restart button or R | Restart button |
| Load an example / start over | Example bridge / Clear | Same buttons |

Restart preserves the design, restores broken members, and returns to construction. Clear removes the design and refunds the full budget. Loading the example replaces the current design. Construction is disabled during and after simulation until Restart is pressed.

The dashed horizontal line is the road deck. Only wood and steel members whose **original endpoints both lie on this line** provide road collision surfaces. Diagonals and ropes carry structural forces but do not collide with the truck. Connect members at shared endpoints: intersections alone do not form joints. Placement rejects endpoints in the middle of an existing member; undo and split that member to add a joint there.

## Project structure

```text
build-it-dont-break-it/          # Standalone project root; no extra nested project
├── assets/
│   ├── sprites/                # Reserved for future imported art
│   ├── environments/
│   ├── vehicles/
│   ├── materials/
│   ├── ui/icon.svg
│   ├── particles/
│   └── audio/
├── scenes/
│   ├── main/main.tscn          # Project entry point, instances prototype level
│   ├── gameplay/prototype_level.tscn
│   ├── construction/bridge_workspace.tscn
│   ├── physics/               # Road collision bodies are built by the solver
│   ├── vehicles/truck.tscn
│   ├── environment/valley.tscn
│   └── ui/hud.tscn
├── scripts/
│   ├── construction/          # Material, graph model, rendering, input
│   ├── physics/               # Point, beam, structural solver
│   ├── vehicles/              # Vehicle motion, contacts, artwork
│   ├── gameplay/              # Level config, orchestration, valley, example
│   ├── managers/              # Local game state manager
│   ├── utilities/             # Reserved for shared helpers
│   └── ui/                    # Signal-driven HUD
├── resources/
│   ├── materials/             # wood.tres, steel.tres, rope.tres
│   └── levels/first_crossing.tres
├── data/                      # Preview and validation record
├── addons/                    # Reserved; no dependencies
├── tests/                     # Actual-scene integration tests and preview capture
├── project.godot
├── export_presets.cfg         # Android development preset
└── README.md
```

Reserved directories have `.gitkeep` files. The functional prototype lives in the scripts, resources, and reusable scenes above; the reserved asset directories are not missing dependencies. Commit Godot's generated `.gd.uid` files and SVG `.import` sidecar, but not `.godot/`.

## Architecture

`BridgeGame` wires scene-local components using signals. `GameStateManager` owns the transitions **BUILDING → SIMULATING → LEVEL_COMPLETED / LEVEL_FAILED**, with Restart returning to BUILDING. The HUD emits action signals; it does not modify collision bodies or solve structural forces.

`BridgeModel` stores the shared point/member graph, fixed anchors, placement validation, grid snapping, costs, refunds, duplicate detection, orphan cleanup, and pure placement validation shared with previews. `ConstructionInput` converts viewport pointer coordinates to world coordinates and sends validated edits to the model. Native primary touch uses the same construction handlers as mouse input; emulated mouse events are ignored by construction to prevent double placement, while UI buttons retain Godot's touch-to-mouse emulation.

`StructuralSolver` uses a bounded Verlet / position-based constraint solver at **60 physics ticks per second**, with four substeps and eighteen alternating-direction constraint iterations. Shared points are the structural joints. Member mass comes from length and material density. Gravity and truck contact loads act on movable points; fixed anchors have zero inverse mass. Axial constraints resist tension/compression; rope resists tension only. Triangulated graphs retain their shape, while unbraced chains can sag and fold.

Each member records a force proxy derived from its constraint correction and substep duration, plus axial strain. Cached material tension/compression capacities, a span-length penalty (stronger for compression), smoothed stress, and an overload timer determine breakage. Stress coloring gives feedback before a member snaps. Damping, displacement limits, multiple substeps, and anchored constraints bound the simulation. This is a tunable gameplay model, not engineering analysis; values use gameplay kg·pixels/s² rather than SI newtons.

Godot **AnimatableBody2D** road surfaces follow intact deck members. Bodies are reused during edits and only driveable deck members receive collision shapes. A rounded **CharacterBody2D** truck uses Godot collision detection, gravity, floor snapping, and a driven horizontal velocity. Two downward wheel probes identify deck contacts and distribute `vehicle_mass × gravity` between member endpoints by contact position. Changing the exported vehicle `weight_scale` changes the transferred load. Solver physics runs before vehicle motion. This hybrid avoids a large rigid-body joint network and gives repeatable failure behavior.

`BridgeRenderer` draws the graph, stress, joints, and construction grid independently of the solver. `Valley` draws the background and constructs cliff colliders from the level config. Vehicle success requires reaching the goal on a floor; falling below the configured boundary or exceeding the time limit fails the crossing. Structural breakage removes the affected road immediately; the crossing can still succeed if enough bridge survives.

## Materials

All properties live in `BridgeMaterial` resources:

| Material | Cost / 100 px | Maximum span | Behavior |
| --- | ---: | ---: | --- |
| Wood | $25 | 180 px | Light, inexpensive, moderate strength; can form road deck |
| Steel | $65 | 240 px | Heavier and stronger; can form road deck |
| Rope | $16 | 280 px | Tension only, flexible when slack; cannot form road deck |

Prices round **up per member**. “m” in the HUD is a gameplay display unit equal to 100 pixels.

To add a material, duplicate a `.tres` in `resources/materials/`, set its unique `id`, name, color, price, maximum length, stiffness, density, tension/compression strength, allowed strain, and overload delay. Set `tension_only` and `driveable` as appropriate. Add the resource to the `materials` export on the prototype level's `BridgeGame` root (or its default array in `game.gd`). The HUD builds material buttons from this array. Keep stiffness between 0 and 1 and use positive length, density, strain, and delay values. Additional toolbar entries may require a scrolling selector as the initial layout is sized for three materials.

## Additional levels

1. Duplicate `resources/levels/first_crossing.tres` and edit it in Godot's Inspector. The initial resource intentionally uses the defaults declared in `LevelConfig`.
2. Adjust budget, grid size, construction rectangle, fixed anchors, gap edges, road height, vehicle spawn, vehicle mass/speed, goal, failure boundary, and timeout.
3. Duplicate `scenes/gameplay/prototype_level.tscn`, assign the new `level` resource on its root, and run it with F6 or instance it from the entry scene.
4. Keep the gap inside the 1280 × 720 design space, provide at least one anchor (the first sets the snapping origin), align anchors to the grid, and keep the truck spawn/goal on the cliffs. Keep build bounds clear of the HUD.
5. `ExampleBridge` is a teaching design specific to Sunny Gorge. Adapt its coordinates or hide the example button for different geometry. Level progression is outside this prototype's scope.

## Android APK and Play Store builds with ShipThis

ShipThis is the primary build workflow, matching Pocket Workshop. This game has a separate project (`44b19b03-b5bf-4e79-8a07-1d5b52ff6e33`), stable package **`com.builditdontbreakit.game`**, and a dedicated upload-signing key in ShipThis. The primary **Android** preset builds a Gradle AAB for ARM64 / API 36, with an installable APK generated by ShipThis. Demo signing is disabled.

```bash
shipthis game details
bash tools/shipthis/build_android.sh --dry-run
bash tools/shipthis/build_android.sh
```

The last command explicitly starts a cloud build and always passes `--skipPublish`; artifacts stay in ShipThis by default. No cloud build or Play publication was started during configuration. The Google Play service-account connection remains pending explicit approval; signed unpublished builds can be requested without that connection. See [docs/SHIPTHIS.md](docs/SHIPTHIS.md) for configuration, APK/AAB download commands, signing, and current status.

The **Android Debug** preset retains the optional local debug-APK workflow. It requires local SDK/JDK/templates and is selected by `bash tools/android/build_debug_apk.sh`. Debug builds show the FPS/frame-time overlay; ShipThis release builds disable it. Read [the physical-device playtest guide](docs/ANDROID_PLAYTEST.md) for installation, log capture, safe-area/touch auditing, and the device checklist. **No Android artifact/device compatibility result is claimed until a successful build and device testing.**

## Display and Android

`project.godot` selects the **Mobile** renderer, **landscape** orientation, and a **1280 × 720** base viewport. Canvas-item stretching with aspect **keep** scales the scene and UI uniformly, preserving the construction geometry and keeping the whole interface visible across aspect ratios. Ultrawide and portrait-shaped windows use letterboxing. The HUD uses containers for rows and bottom anchors for its toolbar; it does not depend on the device's native pixel resolution. Buttons have a minimum height of 64 design pixels. On Android/iOS, density and viewport scaling increase this toward a 48-dp physical target, capped at 96 design pixels. Physical display safe bounds are mapped through letterboxing to keep the HUD inside cutouts and system insets. Extreme densities/insets still need device testing. See [Godot 4.5 multiple-resolution settings](https://docs.godotengine.org/en/4.5/tutorials/rendering/multiple_resolutions.html).

The primary **Android** export preset targets a signed AAB at `build/android/build-it-dont-break-it.aab`; ShipThis supplies the cloud build environment and signing. The separate **Android Debug** preset targets `build/android/build-it-dont-break-it.apk` for optional local debug use. Both use package ID `com.builditdontbreakit.game`. The earlier local build attempt failed due to incomplete local tooling; that is not a prerequisite for using ShipThis.

## Validation

Run the import/parser check, a startup smoke test, and integration tests:

```bash
godot --headless --path . --editor --import --quit
godot --headless --path . --quit-after 120
godot --headless --path . --fixed-fps 60 --script tests/prototype_test.gd
godot --headless --path . --fixed-fps 60 --script tests/quality_test.gd
godot --headless --path . --fixed-fps 60 --script tests/android_playtest_test.gd
python3 tests/test_android_build_helper.py
python3 tests/test_shipthis_configuration.py
godot --headless --path . --script tests/performance_test.gd
```

The integration suite instantiates the real game scene and exercises input, construction validation and costs, state transitions, the actual structural solver, Godot vehicle collisions, four crossing scenarios, restart, and rope behavior. It prints `VALIDATION COMPLETE: 0 failure(s)` on success and requests a nonzero exit code on failure. See `data/VALIDATION.md` for original outcomes, and [data/QUALITY_PASS.md](data/QUALITY_PASS.md) for the gameplay/mobile pass, new tests, and before/after performance measurements.

To regenerate the preview on a machine with a display:

```bash
godot --path . --audio-driver Dummy --script tests/capture_preview.gd
```

In a restricted container, redirect Godot's writable user directories before running commands:

```bash
mkdir -p /tmp/bridge-godot/{data,config,cache}
export XDG_DATA_HOME=/tmp/bridge-godot/data
export XDG_CONFIG_HOME=/tmp/bridge-godot/config
export XDG_CACHE_HOME=/tmp/bridge-godot/cache
```

The container's headless editor may report a blocked editor debug socket; the tests themselves run without networking.

## Known limitations and next work

- One prototype level; designs persist through Restart but are not saved to disk between launches.
- The vehicle is a driven character body with wheel load probes, not a suspension/wheel rigid-body simulation. It does not pitch with deck slope.
- Beams are straight members in a deformable graph, with tension/compression failure; there is no engineering-grade moment solver, fracture debris, or material plasticity.
- Intersections do not connect automatically. To create an intermediate joint, build shorter members meeting at that point.
- Driveable surfaces are restricted to the original deck line; arbitrary ramps and multi-height road designs need explicit road-member tagging.
- Only primary-finger construction is supported. Real device touch, Vulkan performance, screen cutouts, and Android lifecycle behavior still need testing.
- Art is procedural and the prototype is silent. Optional sound cue hooks and visual effects are implemented; importing and reviewing local sound clips remains outstanding.
- The first follow-up should be Android device testing, transferring and reviewing sound effects, and larger-graph profiling, then road tagging and local design persistence. Broader progression and monetization remain outside scope.
