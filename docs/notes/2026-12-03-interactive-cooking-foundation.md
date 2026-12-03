# #52 — first cookware ownership slice (2026-12-03)

Base: merged #51 (`1f70ec796bab56dc7c3dbf52a184f071fb063e8b`, tree `e61c357013a63bd3caeaa9bf12bfb20de4bfe3a8`). Approved direction and remaining scope: GitHub issue #52.

## Implemented

- `CookwareBinding` is a candidate-only helper, not a second inventory or clock. The Alexandrian liver workflow now requires an independently owned `frying_pan`. A starter pan is stored in the kiosk, and another can be purchased at the cookware shop (price/stock provisional). Existing equipment is still the physical heat source.
- Recipe start selects a local, stored pan and atomically moves the existing item to a single, job-bound appliance slot. The existing batch record represents contents, linked to the pan by identity. The pan is unavailable to another appliance while attached. The return capacity is reserved in the original storage until the last serving or cancellation returns that same item. No utensil grant/deletion at serving time.
- Content validation intentionally limits the first slice to single-station, device-bound process-v2 workflows. Existing tea, ful, shawarma, pane and other recipes keep their existing behavior pending the subsequent cookware/transfer design. Current-version restore validates the active job, pan, slot and batch link; orphan slots are rejected. No historical migrations, game version bump, or new save-revision work in this slice.
- Existing localized recipe panels display cookware requirements and active cookware. Existing inventory and shop code handles ownership and transport. Automatic attach/return is a transitional UX decision: explicit mounting, free movement of empty/filled utensils, visual utensil placement and a dedicated workspace are still outstanding. Not a minigame or completed #52.

## Evidence

Godot 4.7.2 local native runtime; baseline source tree recovered and matched to GitHub. All 17 existing functional suites run individually: 83 cases / 1612 assertions / zero failures. The new `cookware_binding` suite: 3 cases / 65 assertions / zero failures (missing pan, packed pan, two appliances competing, invalid slot and move, cancellation, batch identity, same-version restore and serving, actual market purchase/return). The original aggregate invocation timed out; individual suites passed. Native Main startup and market smoke passed at 844x390, 640x540, 1280x720, plus both locales; 380 Ink localization references validated and release check passed. Existing ObjectDB/resource shutdown diagnostics remain. No browser/touch test, new artwork or measured performance claim.

## Next

Complete explicit utensil/device placement/transfer and general vessel contents (including reusable ful pot and tea kettle workspace), then build the reusable 2D direct manipulation framework and tea vertical slice. Preserve existing ItemStore, RecipeWorkflow, EquipmentService, FoodFreshness and MenuService authorities. Hot holding, prep-ahead, progressive rotisserie, player-technique quality, exact preference matching and customer reactions remain in the approved #52 scope. Do not hard-code the provisional recipe timings or quality weights from brainstorming.

## Second checkpoint: explicit empty-utensil handling

Supersedes the automatic attach/return UX in the first checkpoint. The player now chooses a stored pan and mounts it on a compatible griddle, via the existing recipe panel. Recipe start requires a mounted utensil; completion/cancellation unlocks but does not move it. Explicit removal returns the same item to its reserved storage slot. Empty mounted pans persist and can be moved between appliances via storage. Data-driven `cookware_hosts` validates mount compatibility; blocked/out-of-reach/occupied/forged operations reject. The reusable `CookingDragButton` supplies presentation-only drag payloads and accessible press alternatives; command authority remains with `RecipeWorkflow` and `ItemStore`. The UI checks item identity and current source on drop and uses localized distinct storage/mount errors. This is the first direct manipulation interaction, not a finished 2D food workspace. Moving filled cookware, the general multi-station vessel model, cooking gestures, and holding refinements are still future work.

Verification: all 18 functional suites separately, 86 cases / 1703 assertions, zero assertion failures; the changed cooking suite has 97 and cookware suite 90 assertions. Main startup smoke exercises actual recipe panel drop callbacks and press fallback in EN/AR, then market flow. Native rendered recipe management captures at 1280x720 in both languages. The drag callbacks are exercised programmatically, not a physical browser/touch gesture test. Existing resource teardown diagnostics remain. No version bump or historical migration.
