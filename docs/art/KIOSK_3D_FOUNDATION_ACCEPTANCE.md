# 3D-01 experimental native foundation qualification

2026-12-06. Runtime evidence head 07fb7ed3de11da0339a00389c18a5c6dd17dff94 (draft PR #70, stacked on #66). This is an engineering foundation, not a production 3D cutover, release, or physical device qualification.

## Exact-head CI
Native run 47685839846 / job 146197034350, checkout synthetic merge 022773f of 07fb7ed into 8a5841e: 198 cases, 5792 assertions, zero failures; no strict runner diagnostic matches. Retail, referral, simulated mobile and all three graphical 3D markers passed, including native disk restore and paid tea service. Android build 47685839835 completed successfully. Web run 47685839755 was still running at verification; do not claim Web pass for this head. Native-first policy in AGENTS.md permits native development to continue while Web-only qualification remains outstanding; shared runtime and persistence failures are not waived. #55 remains open.

## Repeatable short frame probe
Run on a graphical desktop (here Xvfb):
```sh
timeout 45s xvfb-run -a bash tools/godot.sh --audio-driver Dummy --path . --resolution 1280x720 --script res://tests/qualification/kiosk_3d_frame_probe.gd -- --verify-door
```
Godot 4.7.2, GL Compatibility, Mesa 25.0.7-2 / llvmpipe, AMD EPYC 9V74, 5 visible CPUs, no physical GPU. Actual 1280x720 window, 640x315 subviewport (toolbar/status consume height), fixed dimetric camera, same provisional geometry, English UI, 20 warmup and 60 measured frames per population, manual fixed-step 3D motion with staged NPC goals, stationary player, no active modal/dialogue and no full simulation clock. Timings are frame-post-draw intervals including CPU/presentation overhead, not isolated GPU timing. Driver did not support changing VSync mode. No thresholds or always-on telemetry. Comparison swapped only the previous live scene script (blob 73a322c27587368e390d29261de9e890281cdd8f, 7d1a701) against current (2816387023a58d4079c4962f97dd95455cfb13d4, 07fb7ed), in the same local project. Relevant runtime/content blob hashes checked against remote; not a full clean checkout or full local regression.

| NPCs + player | Previous p50/p95 ms | Current p50/p95 ms | Current repeat p50/p95 ms | Median draw calls, all runs |
| --- | --- | --- | --- | --- |
| 0 + 1 | 19.004 / 23.447 | 20.768 / 27.012 | 19.439 / 22.880 | 187 |
| 1 + 1 | 22.019 / 24.928 | 19.573 / 23.048 | 20.434 / 24.176 | 199 |
| 3 + 1 | 21.208 / 24.653 | 21.325 / 24.310 | 21.623 / 25.491 | 219 |

No obvious repeatable added frame cost from idle dialogue projection in this short comparison. Not a statistically rigorous benchmark, 60 FPS target, final art budget or guarantee for Android; retest with rigs/materials in #75/#76 and on hardware in #78. The final probe also moves the real player out through the open door using camera-relative motion, verifies automatic roof visibility, closes door via authoritative SpaceService and verifies collision stops return, reopens and moves back inside with roof hidden. Actual log: DOOR_CUTAWAY_PASS outside=(-3.050001, -0.5) blocked=(-2.688129, -0.5) inside=(-0.963128, -0.5). All three probe runs exited 0; no script/engine/leak error; driver/root warnings as noted.

## Acceptance boundary and handoff
#73 accepts R2 as an opt-in metric candidate with provisional dimensions; no final art/layout approval implied. #74 / #69 accept the bounded native experimental foundation and allow #75 to begin: actual authoritative GameSession/ActorPose, metric placement, stable smart slots, shared navigation and avoidance, real 3D movement, ray picking and touch handlers, door/roof, bilingual existing sheet/dialogue interfaces, native isolated disk save/restore, and representative paid-service workflow verified. Keyboard bindings exist; OS keyboard event injection, physical touch/device acceptance, arbitrary crowd deadlocks and all user interactions are not qualified. Full production 2D scene remains untouched. No duplicate gameplay authority, save schema change, merge or release.

Next #75: one editable non-chibi metric human rig plus second proportion/appearance variant, idle/walk/sit/drink, cup attachment, clothing/hair variants, real ActorMotor3D integration and slot anchor/facing/height; compare 640x360/480x270 readability and day/night shadows, owner visual acceptance before mass asset production. #76: representative kiosk art and full HUD/ambient spatial captions, real cooking UI and retail/service/social/build parity, supplier handling and sound; consolidate temporary presentation orchestration before cutover. #77: rooftop/market/remaining locations, travel/sleep/transition and feature inventory parity. #78/#55: actual physical devices and Web persistence/input qualification; verify remaining Web run and any failures. #79: integration/cutover only after accepted gates. Keep #66/#68/#70 unmerged and draft state as applicable; check exact integration order and CI before merge. New probe/docs-only head has no changed runtime; its own CI is not claimed before completion.
