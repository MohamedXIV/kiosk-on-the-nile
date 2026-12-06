# Corniche & Kiosk 3D Environment Batch R2 — #76

2026-12-06. Experimental live 3D candidate (`feat/3d-ground-space-foundation`), not production cutover. `#75` remains deferred; `#76` remains open pending owner visual review and physical mobile qualification.

## Summary of Changes
- **Blender 5.2.4 LTS Asset Pipeline** (`assets/three_d/source/build_kiosk_assets.py` -> `assets/three_d/source/kiosk_environment_assets.blend` + `kiosk_palette.png` -> `assets/three_d/kiosk/*.glb`):
  - Deterministic Python/`bpy` generator producing 10 metric-scale (`1 unit = 1 m`, Y-up) GLB assets using a shared 8x8 palette texture atlas (1-2 PBR material slots per asset for mobile GL Compatibility draw-call efficiency):
    - `counter.glb` (168 tris, 1 mat), `fridge.glb` (744 tris, 2 mats), `tea_station.glb` (448 tris, 1 mat), `kebda_grill.glb` (196 tris, 1 mat), `cafe_table.glb` (144 tris, 1 mat), `cafe_stool.glb` (168 tris, 1 mat), `corniche_lamp.glb` (224 tris, 2 mats), `kiosk_door.glb` (168 tris, 1 mat), `kiosk_roof_shell.glb` (696 tris, 1 mat), `kiosk_back_details.glb` (552 tris, 1 mat).
  - `assets/three_d/source/.gdignore` prevents headless CI from invoking Blender on `.blend` sources.
- **Corniche Visual Refinement** (`tests/qualification/corniche_visual_r1.gd`):
  - Replaced bright `#a29a86` pavement and noisy `0.025 m` dark joints with subdued warm Cairo limestone `1.5 m` staggered flagstones rendered in a single colored `MultiMeshInstance3D` (zero dark gaps, eliminating 640x315 moire).
  - Layered Nile water (deep/mid/nearshore depth bands + cool and warm golden-hour shimmer batches), damp retaining-wall waterline band, beveled sandstone coping, periodic limestone balustrade piers, and Blender cast-iron corniche street lamps.
- **Kiosk Architecture & Equipment Integration** (`tests/qualification/kiosk_visual_3d.gd`, `tests/qualification/kiosk_live_3d.gd`):
  - Strictly presentation-only; reads authoritative `GridPlacementRules.structure_solids`, `door_states`, and `LocationGeometry3D` prop records (no parallel gameplay or collision authority).
  - Batched wall panels into a single `MultiMeshInstance3D`; full-height back/left walls with interior shelves, pivoted louvered door synced to `door_states["kiosk_door"]`, clean low cutaway on camera-facing front sill/right wall, and full corrugated roof + ochre/teal striped awning + framed signboard on automatic cutaway toggle.
  - Tuned lighting to warm late-afternoon Cairo golden hour (`#fff0d4` directional sun + `#c9d6d8` sky fill ambient).

## Verification & Comparable Frame Probe
Environment: Godot `4.7.2.stable.mono.official.ed1daf0bf`, GL Compatibility, Mesa `llvmpipe` under `Xvfb`, `640x315` world viewport inside `1280x720` window. Software-renderer timings are regression comparisons only, not mobile device FPS guarantees.

| Scenario | Baseline R1 (`7dbcf2ab`) | R2 Batch (Batched + 10 GLBs) | Delta |
| --- | --- | --- | --- |
| 0 NPCs (1 actor) | 154 draw calls, p50 53.3 ms | 167 draw calls, p50 56.1 ms | +13 draw calls |
| 1 NPC (2 actors) | 166 draw calls, p50 45.9 ms | 179 draw calls, p50 58.7 ms | +13 draw calls |
| 3 NPCs (4 actors) | 186 draw calls, p50 45.1 ms | 199 draw calls, p50 57.4 ms | +13 draw calls |

- Live 3D smoke: `LIVE_3D_SMOKE_PASS`, `LIVE_3D_MODAL_SAVE_PASS`, `LIVE_3D_DIALOGUE_PAYMENT_PASS`.
- Door & automatic cutaway probe: `DOOR_CUTAWAY_PASS`.
- 3D unit test suites (`ground_space_3d`, `compact_metric_kiosk`, `compact_runtime_layout`, `kiosk_actors_3d`, `kiosk_3d_passages`, `kiosk_3d_simulation`, `3d_interaction_router`): 16 cases / 423 assertions / 0 failures.

## Provisional Artistic Decisions for Owner Review
- Kiosk palette (muted Nile teal + cream plaster + dark timber + ochre/teal striped awning).
- Late-afternoon golden-hour lighting direction and contrast.
- Signboard graphic treatment (currently geometric color bands; Arabic calligraphy texture can be added once typography direction is approved).
- Day/dusk/night cycle, animated water/boat, live cooking equipment state visuals, and physical Android device qualification remain outstanding for `#76`.
