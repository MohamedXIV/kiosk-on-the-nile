# Real-time 3D world and pixelated art — accepted direction
Owner decision: 2026-12-06 (Africa/Cairo). Tracking: [#67](https://github.com/MohamedXIV/kiosk-on-the-nile/issues/67).
Status: **accepted direction, implementation and production acceptance pending**. Supersedes conflicting 2D presentation choices, not [GAME_VISION](../GAME_VISION.md), simulation contracts or [release policy](../RELEASING.md).

## Decision
- Godot 4.7.2, real-time 3D world, fixed orthographic 2:1 dimetric camera (45° yaw relative to world axes, 30° elevation; projected ground slope 1:2). Detailed pixelated art with real editable geometry/materials. No generative concept images as proof of geometry, render consistency or asset readiness. Blender/procedural meshes and Aseprite textures/decals; non-chibi stylized rigged humans.
- Low-resolution world SubViewport with nearest upscaling and separate native-resolution UI; 640×360 initial reference, 480×270 and 320×180 candidates. Preserve Arabic/English and touch usability, no fixed screen-resolution assumption. GL Compatibility initial portable renderer, not final quality tier. Mobile (Android), desktop, Web in that order.
- Actual dynamic sunlight/local lamps and shadows, time-dependent warmth and length, credible contact shadows and material AO. Do not bake changing directional shadows into albedo. Author material normals/roughness/AO/emission where useful; not every prop needs every map. Review against real scene, not only isolated assets. Cutaway for roofs/walls with collision and interaction consistency. Keep camera composition, horizon/river and quiet negative space.
- Keep authoritative ground Vector2 and heights; map (x,y,h) to Vector3(x,h,y). AStarGrid2D remains initial routing strategy, 3D collisions and actor motor replace canvas physics. No separate gameplay truth in render nodes; preserve space placements, route intent, occupancy, clearances, interactions, facing, schedules, dialogue, cooking, stock/lot/receipt, economy, knowledge, social, saves, audio, UI. Do not infer a need for NavigationRegion3D merely from 3D visuals; multi-level navigation is a separate decision.
- Retain current 2D source and tests as reference during migration, not two long-term products. Port via isolated adapter and feature gate; cut over only after parity. Do not change gameplay balance or save schema by implication.

## Evidence and boundaries
Prior conversation recorded Nile Art Labs 01 (material maps), 02 (same-geometry projection/density), 03 (Godot 3D proof with A* and cutaway), and 03B (shadow correction, owner visually accepted). These are standalone prototypes, not production code or device proof. Reported 03B camera far 4000→40 and directional shadow map 1024→2048 are reference-scene tuning, not universal constants; test camera bounds, shadow distance/bias/filter, contact and ambient response against furniture and characters. Software OpenGL timing is not Android GPU evidence. Preserve lab archives and exact provenance separately; no invented binary commits or test evidence. Character rig quality, mobile performance, river/horizon composition and complete runtime parity remain open.

## Gates
1. Preserve main and PR #66 exact source baseline, resolve #55 mobile integration independently; do not silently merge draft #66 or discard it.
2. Isolated adapter using actual location data: same positions/footprints/paths and interaction IDs; test inverse projection/ray picks, joystick direction, collision/slide, dynamic placement, doors, route recovery, transitions and cutaway. Keep production default intact.
3. Rigged character pilot: idle/walk/sit/drink/cup attachments and clothing/hair variants, feet and proportions versus furniture, real camera pixel density. No bulk production.
4. Corniche/kiosk representative slice: actual cooking/equipment/stock states, furniture placement, cutaway, quiet day/dusk/night, zero/one/three people and EN/ar-EG. Then rooftop and market with existing domain services.
5. Full native regression, save integrity and real user scenarios; actual Android device profiling (frame-time/memory/thermal/touch/shadows), desktop and Web. Quality tiers and budgets based on evidence. Preserve meaningful audio and silence. No release or version bump until coherent qualified milestone under release policy.
6. Retire replaced 2D presentation only after migration acceptance. Preserve history and explicit save impact.

## Baseline
main: `d301632a28cbacf229f4ac5b00ab5a69166d603b`; draft PR #66: `8a5841ef1238d16cbcc1e947cc61d664699d9113`. Both checked on 2026-12-06. This document records direction only; no runtime, version, save or release change.
