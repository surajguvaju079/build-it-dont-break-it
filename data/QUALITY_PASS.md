# Gameplay and mobile UX pass — 2026-12-24

## Audit before implementation

The unmodified prototype passed its existing 76 assertions. Its main usability gaps were unvalidated previews, no preview cost/span display, loss of the starting joint on rejection, stale initial cursor position, world-space drag thresholds, small anchor/joint differentiation, color-only stress feedback, no crossing progress, abrupt result panels, and no safe-area handling. Every graph edit rebuilt collision bodies, braces/ropes had unnecessary collision shapes, fixed material/point data was repeatedly queried in the constraint loop, and static art redrew continuously.

## Changes

- Added pure `BridgeModel.placement_error()`, used by both previews and committed placement. A preview never mutates the graph/budget or emits rejection signals.
- Added magnetic targeting of existing joints, a screen-space drag threshold, captured gesture releases over UI, explicit primary-touch ownership, secondary-finger rejection, and canceled-touch cleanup.
- Placement shows cost and current/maximum span above the finger, a green/red dashed member, a target ring, and a white cross for invalid endpoints. Rejected placement retains the starting joint; cancel clears stale errors.
- Fixed anchors now use a square mounting plate, halo, and ground hatching; movable joints remain small circles.
- Material selection uses an exclusive button group, two-line prices, and a material-limit/behavior label. Budget remaining has a meter and a low-budget color.
- Stress feedback transitions from material color through amber to red, with an exclamation marker at high stress. Breaks emit bounded cosmetic fragments; success emits confetti, falling emits splash particles, and restart highlights restored anchors.
- Added crossing percentage, current maximum stress ratio, and broken-member count at a throttled 10 Hz. Result panels fade/scale in over a dimmed background. Restart kills result tweens, resets erase mode even when already building, and preserves the design, material, and budget.
- Failure text distinguishes falling from timing out/getting stuck.
- Added `SafeAreaLayout`: physical safe rectangles are mapped through the aspect-preserving letterbox transform before fitting HUD content. Android/iOS recheck the safe area on resize and once per second. The world and physics geometry are unchanged.
- Controls use a minimum 64 design pixels, increasing toward a 48-dp physical target according to mobile screen density and stretch. The target is capped at 96 design pixels to keep the fixed toolbar within the level layout; very small/high-density screens still need device review.
- Cached point references, inverse masses, material capacities, and alternating constraint traversal lists. Broken and fully fixed members leave the active constraint list. The original equations, 60 Hz tick rate, four substeps, eighteen iterations, damping, strain thresholds, and material tuning are preserved.
- Road bodies are reused across edits; only driveable deck members receive collision shapes. Indexed body slots remain available for compatibility, including empty non-road bodies. Existing deck shapes can remain allocated when their slot is reused for a brace, with collision disabled.
- Bridge rendering sleeps while construction is idle or results are displayed. Static valley art no longer redraws continuously; only the water overlay updates at 30 Hz. Vehicle drawing styles are cached. Particle count is capped at 120 and effects stop processing when empty.
- Added an optional four-voice `AudioFeedback` component with missing-cue handling, enable/disable, stop/reset, and fracture cue rate limiting. Sound effects generation completed through Sound, but this session exposes neither a supported local downloader nor a nonterminal transfer pipe. The generated WAV and continuation could not be saved locally, so **no audio clips are bundled and the game remains silent**. No replacement audio was synthesized. To add local clips later, assign AudioStream resources to the AudioFeedback node's `cues` dictionary under `place`, `invalid`, `break`, `start`, `success`, `failure`, and `restart`.

## Regression and UX validation

Commands (use the installed Godot executable name on your system):

```bash
godot --headless --path . --editor --import --quit
godot --headless --path . --quit-after 120
godot --headless --path . --fixed-fps 60 --script tests/prototype_test.gd
godot --headless --path . --fixed-fps 60 --script tests/quality_test.gd
godot --headless --path . --script tests/performance_test.gd
```

- Existing suite: **76 assertions**. Empty gap fails, four unbraced wooden deck members break, the example truss completes, and 12× vehicle weight breaks the truss. The normal crossing retains a maximum stress ratio of approximately 0.7702. Original tests were preserved unchanged.
- New quality suite: **47 assertions** covering pure validation, preview cost/errors, joint targeting, invalid-placement retry, mouse emulation isolation, native touch drag/cancel, gesture capture, collision reuse, brace collision exclusion, idle rendering, effect bounds/cleanup, optional audio, progress, state transitions, restart, and layout.
- Layout math checks cover **1280×720, 1920×1080, 2340×1080, 1024×768, 720×1280, and 640×360**, including asymmetric synthetic safe-area insets. Portrait remains a letterboxed fallback; Android is still landscape.
- Actual Mobile Vulkan rendering was checked on the desktop software device, including invalid preview, synthetic cutouts, a requested ultrawide window, a real successful crossing, and the result transition. Captures are in `data/ux-*.png`. Captures record the rendered content viewport; letterbox bands outside that viewport may be omitted.
- No new modes, progression, advertisements, network services, or autoloads were added.

## Performance measurements

Godot 4.5 stable, Linux desktop debug build; 30 warm-up steps and 180 timed physics steps at 60 Hz. Identical synthetic networks and high-capacity materials were used before/after so members remained active throughout measurement. These networks deliberately exceed the ordinary level budget at larger counts, and small samples include unanchored portions; real truck crossings are validated separately by the regression suite. Timings exclude rendering, vehicle processing, and fixture construction. System load and debug overhead affect these measurements.

| Members | Before mean | After mean | After p95 |
| ---: | ---: | ---: | ---: |
| 15 | 5.220 ms | 2.573 ms | 4.068 ms |
| 60 | 23.345 ms | 10.497 ms | 15.073 ms |
| 120 | 45.767 ms | 22.286 ms | 31.591 ms |
| 240 | 99.688 ms | 47.564 ms | 68.134 ms |

The measured solver time dropped by roughly **51–55%**. All sampled positions stayed finite and fixed anchors remained fixed. Maximum observed final-constraint strain stayed below 0.006 across these fixtures. `data/performance.json` contains the machine-readable results and is refreshed when the benchmark is run.

The 120- and 240-member stress fixtures still exceed a 16.7 ms physics budget in this environment. Do not interpret this as a 60-fps guarantee on phones. The playable 15-member example and typical smaller designs are the current target; larger editable levels would need separate profiling and possibly a tuned member limit or a lower-level solver implementation. Solver iteration counts were not reduced to inflate performance results.

## Remaining limitations

- Android SDK/build tools, APK packaging, physical touch latency, display cutouts, actual dp measurements, thermals, battery use, and GPU performance need real device validation.
- Dense graphs remain too expensive for 60 fps on this desktop debug setup; no broad mobile performance claim is made.
- Physical safe-area APIs may vary by device/window mode. The safe HUD fit is validated synthetically, not against Android hardware. Extreme insets and extreme density can shrink targets or bring the toolbar close to the construction area.
- Native construction uses one finger; no pinch zoom or pan is introduced.
- Audio assets remain unavailable locally. Optional playback hooks are tested, but audible cue quality, timing, volume balance, and device output have not been validated.
- Vehicle motion, structural approximations, deck-line restrictions, and lack of between-launch design saves remain as described in the README.
