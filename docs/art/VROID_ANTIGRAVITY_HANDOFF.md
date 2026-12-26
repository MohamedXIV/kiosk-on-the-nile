# Issue #75 — Local VRoid Studio & Antigravity Handoff Guide

This guide hands off the local VRoid Studio character authoring & visual inspection steps to **Mohamed + Antigravity** on the local machine. All Godot 4.7 runtime plumbing, humanoid animation retargeting, RightHand cup attachment, GI probe lighting, and mobile draw-call checks are already wired on branch `feat/3d-character-pipeline-75`.

## 1. What Is Already Built & Ready
- **`game/world/three_d/character_visual_3d.gd` (`CharacterVisual3D`)**:
  - Automatically loads drop-in `.glb` characters from `res://assets/three_d/characters/`:
    - `player.glb` (or `pilot.glb`) -> Player avatar (Kiosk, Rooftop, and Lower Apartment floor)
    - `visitor_a.glb`, `visitor_b.glb`, `visitor_c.glb` -> Kiosk & Rooftop visitors
  - Applies `TEXTURE_FILTER_NEAREST` and matte roughness (`>= 0.88`) so VRoid textures match the `640×315` Cairo PSX aesthetic.
  - Maps standard Godot Humanoid, VRoid (`J_Bip_*`), VRM 1.0, and Mixamo bone names automatically and drives **`idle`, `walk`, `sit`, `drink`, `carry`** clips + **`RightHand` tea-glass `BoneAttachment3D`**.
  - Hooks into `InteriorGIProbes3D` day/dusk/night lighting automatically in `World3DBridge`.
- **`tools/optimize_vroid_character.py`**:
  - Zero-addon Blender CLI pipeline that imports `.vrm` or `.glb`, strips spring-bone collider bloat & shape keys, decimates to mobile budget (`~3,600` tris), normalizes materials to matte Principled BSDF, remaps VRoid bones to Godot Humanoid names, normalizes height (`1.72 m`, soles at `y = 0`), and exports a clean `.glb`.
- **`tests/qualification/character_pipeline_3d_probe.gd`**:
  - Automated qualification test + Day/Night screenshot capture verifying bone mapping, clips, cup attachment, and `<= 200` draw calls on GL Compatibility.

## 2. Step-by-Step Local Workflow (VRoid Studio -> Blender -> Godot)

### Step A — Export 1 Pilot Character from VRoid Studio
1. Design **1 Egyptian early-2000s pilot character** (non-chibi, realistic-stylized ~6.5–7 heads tall; simple shirt + trousers or galabeya; avoid heavy dangling accessories for R1).
2. In VRoid Studio: **Export as VRM** (VRM 0.0 or VRM 1.0 both work; enable *"Combine Meshes"* / *"Delete Transparent Meshes"* if available to minimize draw calls).
3. Save the raw file outside `assets/` (e.g., `~/vroid_raw/pilot_raw.vrm`).

### Step B — Optimize for Mobile-First Godot via Blender CLI
Run from the repository root:
```bash
blender --background --python tools/optimize_vroid_character.py -- \
  ~/vroid_raw/pilot_raw.vrm \
  assets/three_d/characters/player.glb \
  --target-tris 3600 \
  --height 1.72
```
*(Optional: adjust `--target-tris` between `2800` and `4500`, or `--height 1.65` for a second shorter visitor variant `visitor_a.glb`.)*

### Step C — Import & Visually Verify in Godot 4.7.2
1. Re-import assets:
   ```bash
   godot --headless --import --path .
   ```
2. Run the Character Pipeline probe + capture Day/Night screenshots:
   ```bash
   godot --rendering-method gl_compatibility --path . \
     --script tests/qualification/character_pipeline_3d_probe.gd \
     -- --world-3d --out=./artifacts_char_check
   ```
   Confirm `uses_external_glb=true`, `CHARACTER_PIPELINE_3D_PASS`, and `draw_calls <= 200`.
3. Launch the live 3D game to playtest walking, sitting, stairs, and day/night lighting:
   ```bash
   godot --rendering-method gl_compatibility --path . -- --world-3d
   ```

## 3. Checklist for Mohamed + Antigravity Before Returning
- [ ] **Scale & Soles**: Feet rest cleanly on the Kiosk terrazzo and Rooftop concrete (`y = 0`), height feels natural next to the Kiosk counter (`~1.0 m`) and doors (`2.12 m`).
- [ ] **Facing & Animation**: Character faces movement direction (`+Z` forward; if VRoid exports facing `-Z`, rotate `VRoidModel` `180°` in `CharacterVisual3D._prepare_external_model` or adjust `optimize_vroid_character.py`).
- [ ] **Seated Pose & Cup**: Sitting in a Kiosk stool aligns hips cleanly without clipping; `RightHand` tea cup sits naturally in the hand.
- [ ] **Mobile Draw-Call Budget**: Run `tests/qualification/perf_budget_3d_probe.gd` and verify Kiosk, Rooftop, and Market all stay **`<= 200` draw calls** with the VRoid `.glb` loaded!
- [ ] **Push / Return**: Commit the verified `assets/three_d/characters/player.glb` (and optional `visitor_a.glb`) + any tweak on `feat/3d-character-pipeline-75`, push, and ping `@Repopilot` to verify CI, merge, and update Issue `#75`!
