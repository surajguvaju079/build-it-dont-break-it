# Prototype validation — 2026-12-24

Engine: **Godot 4.5.stable.official.876b29033**, bundled Linux x86_64 binary from `/snap/godot4/current/`.

## Completed checks

- Headless editor import: no GDScript parsing errors or missing resources after fixes.
- Headless main-scene startup: 120 frames, no runtime errors.
- Integration suite: **76 assertions passed, zero failures** with `--fixed-fps 60`.
- Mouse two-click construction, drag construction, native primary touch events, erase, undo/refund, invalid spans, duplicate rejection, budget limits, orphan pruning, and middle-of-member endpoint rejection.
- Real-scene simulation: fixed anchors remain fixed, point positions remain finite, vehicle wheel probes transfer loads, and the following outcomes occur using Godot collisions:

| Scenario | Outcome | Broken members | Vehicle final position (approx.) |
| --- | --- | ---: | --- |
| Empty gap | LEVEL_FAILED: truck falls | 0 | (518, 655) |
| Four unbraced wooden deck members | LEVEL_FAILED: bridge breaks, truck falls | 2 | (547, 659) |
| Example wooden truss, normal truck | LEVEL_COMPLETED | 0 | (1092, 393) |
| Same truss, 12× vehicle weight | LEVEL_FAILED: bridge breaks, truck falls | 6 | (542, 653) |

- Example placement creates all 15 members at a total cost of **$502**; budget remaining **$648**.
- Normal-truck truss peak smoothed stress/capacity ratio: approximately **0.77**.
- Restart restores the editable bridge, broken members, truck spawn, budget, and state.
- Construction is locked during simulation; UI signals invoke the correct model/controller actions.
- Rope creates no drivable road and applies no constraint force under compression.
- HUD test button fits within the 1280 × 720 design viewport and retains its 48-design-pixel minimum target height.
- Visual launch and screenshot with the configured **Mobile Vulkan renderer**, software Vulkan device **llvmpipe (LLVM 20.1.2)**. Preview inspected for layout, material buttons, budget, road, anchors, vehicle, and finish marker.

## Environment notes

The Snap launcher is blocked by container permissions; direct execution of the bundled binary succeeds. Headless editor import reports blocked debug/listen sockets inside the sandbox, unrelated to resource import or game logic. Writable XDG directories were redirected to `/tmp/bridge-godot/`. Rendering required local-display access outside the filesystem sandbox. The container has no audio device; the final visual check passed cleanly with the Dummy audio driver. The editor also reports an unavailable Android build-tools directory, so APK export requires SDK setup.

## Not yet verified

Android export templates/SDK configuration, APK packaging, real Android hardware, physical multi-device touch behavior, cutout margins, battery use, or Vulkan performance on a phone. The preset is configured for Android development, but no APK or device result is claimed. Other frame rates, different geometry, and larger graphs need their own balancing and performance checks.
