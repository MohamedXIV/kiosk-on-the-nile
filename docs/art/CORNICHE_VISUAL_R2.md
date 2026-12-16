# Corniche & Kiosk 3D Environment Batch R2 — #76

Updated 2026-12-16. Experimental live 3D candidate (`feat/3d-ground-space-foundation`, PR #70), not production cutover. `#75` remains deferred by owner decision; `#76` remains open pending physical Android device qualification and final owner sign-off.

## Summary of Changes

### 1. Blender 5.2.4 LTS Asset Pipeline (14 Metric GLB Assets)
- Deterministic Python/`bpy` generator (`assets/three_d/source/build_kiosk_assets.py` -> `assets/three_d/source/kiosk_environment_assets.blend` + shared 8x8 `kiosk_palette.png` -> `assets/three_d/kiosk/*.glb`).
- Metric scale (`1 unit = 1 m`, Y-up), 1–2 PBR material slots per asset for mobile GL Compatibility draw-call efficiency. `assets/three_d/source/.gdignore` prevents headless CI from invoking Blender on `.blend` sources.
- **Core kiosk & street assets (10 GLBs):**
  - `counter.glb` (168 tris, 1 mat), `fridge.glb` (744 tris, 2 mats), `tea_station.glb` (448 tris, 1 mat), `kebda_grill.glb` (196 tris, 1 mat), `cafe_table.glb` (144 tris, 1 mat), `cafe_stool.glb` (168 tris, 1 mat), `corniche_lamp.glb` (224 tris, 2 mats), `kiosk_door.glb` (168 tris, 1 mat), `kiosk_roof_shell.glb` (696 tris, 1 mat), `kiosk_back_details.glb` (552 tris, 1 mat).
- **Cairo Corniche environmental life micro-props (4 GLBs):**
  - `corniche_ficus_tree.glb` (220 tris, 1 mat) — 2 faceted Ficus trees in cream limestone planters flanking the promenade (`x = -9.8` and `x = 9.6`), with soil recessed cleanly above the planter lip.
  - `corniche_bench.glb` (192 tris, 1 mat) — wooden promenade bench facing the Nile (`x = -5.85`).
  - `corniche_trash_bin.glb` (200 tris, 1 mat) — municipal green bin beside the right street lamp (`x = 6.65`).
  - `soda_crate.glb` (456 tris, 1 mat) — 2 stacked red soda crates beside the right kiosk wall (`x = 2.84, z = -1.45`).

### 2. Aseprite Pixel-Art Textures (`16 px/m`) & Configurable PSX Post-Processing
- Clean, quiet-cluster Aseprite pixel-art textures at uniform `16 px/m` texel density (zero baked per-pixel noise) across the limestone promenade, asphalt road, retaining wall, and kiosk surfaces.
- Tunable PSX Bayer 2x2 / 4x4 dithering post-process shader (`assets/shaders/psx_dither.gdshader`, zero vertex wobbling) controlled by `tests/qualification/psx_post_fx.gd` and persisted via `tests/qualification/psx_visual_config.json`.
- **Day / Maghrib Dusk / Cairo Night Atmosphere & Live Equipment FX** (`tests/qualification/kiosk_atmosphere_3d.gd`, `tests/qualification/kiosk_live_3d.gd`):
  - Driven by authoritative `session.clock.minutes` and `session.workflow.active_at` (presentation-only).
  - Shadowless warm corniche street lamps + kiosk overhang lighting at dusk/night, and live cooking state indicators on active equipment.

### 3. Stylized GL Compatibility Nile River Shader (`assets/shaders/nile_water.gdshader`)
- Single-draw-call GL Compatibility spatial shader replacing the 3 static river boxes.
- **Locked Default:** **Hybrid (`16 px/m`)** — pixel-cel ripples, shoreline lap, sun/moon glints, and warm Cairo night street-lamp reflections on the water surface.
- **End-User Configurable:** Full water controls (`water_style`, `water_speed`, `water_foam`, `water_glint`, `water_reflections`) exposed in the live **Visuals & Nile Water** drawer and `psx_visual_config.json`.

### 4. Kiosk Architecture & Presentation-Only Contract
- Strictly presentation-only (`tests/qualification/kiosk_visual_3d.gd`, `tests/qualification/kiosk_live_3d.gd`, `tests/qualification/corniche_visual_r1.gd`); reads authoritative `SpaceService`, `GridPlacementRules.structure_solids`, `door_states`, and `LocationGeometry3D` (zero parallel gameplay or collision authority, unchanged 2D default and save schema).
- Batched wall panels in a single `MultiMeshInstance3D`, pivoted louvered door synced to `door_states["kiosk_door"]`, clean camera-facing cutaway, and automatic roof/awning/signboard cutaway toggle.

## Verification & Comparable Frame Probe
Environment: Godot `4.7.2.stable.mono.official.ed1daf0bf`, **GL Compatibility**, Mesa `llvmpipe` under `Xvfb`, `640x315` world SubViewport inside `1280x720` window. Software-renderer timings are regression comparisons only, not mobile device FPS guarantees.

| Scenario | Baseline R1 (`7dbcf2ab`) | R2 Initial (10 GLBs) | Current R2 Full (Aseprite V2 + PSX + Atmosphere + Nile Shader + 14 GLBs) | Delta vs R1 |
| --- | --- | --- | --- | --- |
| 0 NPCs (1 actor) | 154 DC, p50 53.3 ms | 167 DC, p50 56.1 ms | **169 DC**, p50 53.08 ms (p95 57.81 ms) | +15 DC |
| 1 NPC (2 actors) | 166 DC, p50 45.9 ms | 179 DC, p50 58.7 ms | **181 DC**, p50 51.13 ms (p95 56.04 ms) | +15 DC |
| 3 NPCs (4 actors) | 186 DC, p50 45.1 ms | 199 DC, p50 57.4 ms | **197 DC**, p50 54.26 ms (p95 58.90 ms) | +11 DC |

- **Live 3D Smoke:** `LIVE_3D_SMOKE_PASS`, `LIVE_3D_MODAL_SAVE_PASS`, `LIVE_3D_DIALOGUE_PAYMENT_PASS`.
- **Door & Automatic Cutaway Probe:** `DOOR_CUTAWAY_PASS`.
- **Full Native Qualification Suite:** 200 cases, 5,816 assertions, 0 failures.
- **Visual Milestones (Google Drive Vault):**
  - [Day — Hybrid Nile Water + Corniche Life (`26_corniche_life_day_hybrid.png`)](https://drive.google.com/file/d/1FERE5sGlyOPYLXVeUlXooYog7jCIJ1Ug/view?usp=drivesdk)
  - [Night — Hybrid Nile Water + Warm Lamp Reflections (`27_corniche_life_night_hybrid.png`)](https://drive.google.com/file/d/1itFKn6h5yh0dOAV9taTZgGFUdweQc2lw/view?usp=drivesdk)

## Locked Decisions & Remaining Work for `#76`
- **Locked with Owner:** Hybrid `16 px/m` Nile water default + end-user water/PSX sliders; clean `16 px/m` Aseprite textures + Bayer 2x2/4x4 dithering (no vertex wobble); Day/Maghrib/Night cycle with warm lamps.
- **Future `#75` Note (Still Deferred):** When `#75` is resumed by owner approval, prototype 1 test character via VRoid + automated Blender cleanup/PSX-ify script first (MPFB2/MakeHuman excluded due to uncanny valley; custom low-poly PSX rig as fallback).
- **Remaining for `#76`:** Physical Android device qualification (FPS, thermal, touch readability), optional Nile felucca/boat pass, and Arabic calligraphy signboard texture once typography is finalized.
