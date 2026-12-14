# Corniche visual pilot R1 — #76
2026-12-06. Experimental live 3D candidate, not production cutover.

## Baseline inspected
Exact PR #70 head afddcda59417444bf4f282b204938fcd853888f5, synthetic merge 5771b51 into #66. Native run [47690821802](https://github.com/MohamedXIV/kiosk-on-the-nile/actions/runs/47690821802), artifact 16004429532, `build-logs/kiosk-live-3d.png` was downloaded and visually inspected (1280x720; low-resolution world with native UI). Godot 4.7.2 GL Compatibility/llvmpipe. The existing corniche was a flat unbroken light surface, featureless road, thin railing and a flat background color in place of visible water geometry. Compact room and open promenade composition are retained; the empty space is deliberate. Native 200 cases / 5816 assertions / zero failures, all three live 3D markers passed; Android and Web build workflows also passed on the baseline. These do not imply physical device or Web runtime acceptance.

## First implementation increment
- Presentation-only R1 in the existing live candidate, sourced from location floor and railing anchors; no second layout or collision/interaction authority.
- Actual lower water surface, retaining edge and coping, subdued stone pavement with staggered joints, curb and road marking geometry, iron posts and intermediate bars. Repeated shapes use MultiMesh batches and a local deterministic seed for the still-water study.
- Fixed existing camera, footprint, path bounds, kiosk floor/roof, gameplay, saves and original 2D production scene. No new items or population, no character changes (#75 remains deferred). Colors, material treatment and detail spacing are provisional artistic decisions.
- Existing native graphical smoke capture remains the first actual render evidence path; run `bash tools/check-kiosk-3d.sh` after import. Compare at the same viewport, renderer and staged population before accepting the result. Run the existing opt-in frame probe for comparable performance; report actual results separately. No R1 render or runtime qualification was available locally at authoring time.

## Visual target and next gates
Keep a quiet, readable Egyptian early-2000s promenade rather than a generic city park or dense decorative set. Refine the water/lighting after the actual R1 capture. Then build a coherent kiosk shell with readable exterior/roof and interior cutaway, followed by real-sized movable counters and equipment using existing prop transforms. Horizon, animated water, day/night, local lamps, equipment states and the full bilingual/playable slice are outstanding. Final populated visual acceptance depends on #75; #76 remains open. No release or save-format change.
