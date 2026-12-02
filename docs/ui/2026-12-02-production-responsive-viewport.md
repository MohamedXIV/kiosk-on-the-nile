# Production responsive viewport — first integration

## Evidence and problem
Workflow 46868162180, exact head 7be15c3, passed all 72 bilingual visual fixture cases and STARTUP_SMOKE_PASS. The retained startup log still records 48 ObjectDB instances and 22 resources at exit. The fixture explicitly sets content_scale_size, so it never proved that the real window selected compact or tight density on its own.

A separate local Godot 4.7.2 native headless probe with the shipping stretch settings (canvas_items, 1280x720 reference) changed Window.size to 844x390 and 640x540. In both cases get_visible_rect remained 1280x720. Setting content_scale_size to the actual window extent produced the expected logical size. A second native camera probe verified that zoom = logical_height / 720 with camera offset based on the reference height preserved a vertical player-anchor ratio of 0.6 at all three dimensions.

## Policy
- Install AdaptiveViewport only in production Main, after debug fixture routing. No debug fixture has to fake the production resize policy.
- Use the native window extent; on Web sample the canvas CSS client extent on resize, rather than treating high-DPI backing pixels as logical screen size.
- Landscape minimum 600x360; smaller or portrait windows retain reference fallback and are explicitly not qualified. Above the reference height, scale the logical resolution to height 720, preserving aspect ratio. These limits are provisional UI design decisions.
- Recompute on window size_changed, with deferred/coalesced updates and equality guard. The normal scene uses existing canvas_items stretch; no project-wide setting change.
- Keep the reference world-space vertical field of view independently of UI layout. Horizontal field of view follows aspect ratio. Do not alter world coordinates, gameplay, simulation, saves or camera smoothing.
- Existing shared Theme density profiles and panel resize handlers continue to select actual logical extent. The 25% gameplay overlay cap is unchanged.

## Verification
Extend the existing isolated Main startup smoke: resize the actual window at title and during an active session while inventory is open, assert real logical sizes, title and inventory bounds, retained modal, HUD density and camera vertical field of view, then restore desktop. Never set content_scale_size in this integration test. Existing 72-case matrix is retained; it remains separate from this real-scene resize gate.

Source implementation is committed, pending exact-head CI. Local probes verify isolated Godot API and camera behavior, not full project integration. Production Web resize events, CSS canvas sizing and device-pixel ratios, camera composition and interaction projection in an actual browser, safe areas, touch and physical mobile performance require end-to-end verification. No portrait support claim, no merge or version change.

## Landscape-only scope and exact-head result — 2026-12-02

The user explicitly confirmed landscape-only support for now, including mobile. Portrait is deferred, not a supported layout or acceptance target. Do not build a second portrait UI or change existing gameplay for it. The current 600x360 minimum is a provisional policy, not a qualification claim; tested logical sizes are 1280x720, 640x540 and 844x390. Outside that supported direction the current reference fallback remains; no forced orientation lock or rotate prompt was implemented here.

Workflow 46871345417 at eeed1c0 completed successfully. Downloaded diagnostic ZIP confirms all 72 visual matrix rows pass and STARTUP_SMOKE_PASS. Actual production Main resize markers: title logical extent equals native window at 844x390, 640x540, 1280x720; live inventory remains open and selects tight/compact/regular respectively; camera zoom 0.541667, 0.75, 1.0 preserves reference vertical field of view. The native startup still reports 48 ObjectDB instances and 22 resources at shutdown. This is real native integration evidence, not actual Web/mobile touch or physical-device qualification. Browser verification and camera composition review remain open.
