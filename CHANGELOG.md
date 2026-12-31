# Changelog

Notable changes are recorded here for people, following [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
Project versions follow [Semantic Versioning](https://semver.org/spec/v2.0.0.html), with the pre-alpha conventions in [the release policy](docs/RELEASING.md).

## [Unreleased]

### Added — 16-character Wadjet Eye pixel-art portraits, Ink `# mood` tags & 3D passer wardrobe sync

- Added the complete 16-character Wadjet Eye lineless VGA painterly pixel-art portrait pack (`assets/ui/portraits/`, 96 PNGs + 16 layered `.aseprite` sources + `MANIFEST.txt`) covering all 13 main cast members (`amgad`, `nour`, `dina`, `farid`, `salma`, `youssef`, `hassan`, `nadia`, `mahmoud`, `samir`, `mona`, `passer`, `player`) plus 3 Corniche passerby variants (`passer_02`, `passer_03`, `passer_04`), each with 4 mood poses (neutral, `_warm`, `_thoughtful`, `_tired`) and independent 2-frame `_blink` and `_talk` overlay strips.
- Added Ink `# mood:<name>` tag parsing (`InkRuntime`, `NarrativeTypes`) and animated blink/lip-sync portrait overlays in `DialoguePanel`.
- Linked 3D Corniche passerby wardrobe variants (`PASSER_VARIANTS` in `CharacterVisual3D`) 1-to-1 with their matching 2D portrait variants (`NotebookView.register_actor_portrait_variant()` / `resolve_portrait_id()` with deterministic 2D fallback).
- Locked portrait art direction (`docs/PORTRAIT_ART_DIRECTION.md`) and added the FFT pixel-grid restoration tool (`tools/pixel_snap_portrait.py`).
- **Save compatibility:** No save format change.

### Changed — Stitch tactile UI overhaul, Cozy Tactile Juice, Android haptics & polyphonic Cairo audio

- Overhauled all 12 core UI screens (HUD & Sun-and-Nile clock dial, Shop, Market Street, Bag & Inventory, Kashkool notebook, Menu & Prices board, Cooking & Prep + all 8 workspaces, Dual-Speaker Dialogue stage, End-of-Day Sleep recap, Title Screen, 3D Build Dock & Floating Bar, Checkout & Bills) and all 16 system surfaces under a unified zero-shader `StyleBoxFlat` Deep Corniche Dusk & Warm Papyrus visual language (`2px` `#201B0C` Espresso Ink borders, `4px` pressable bottom bevels, `>=48dp` mobile touch targets, safe-area insets, and contrast-verified Terracotta/Amber/Nile accents).
- Bundled SIL OFL **Readex Pro** (display/labels) and **Space Mono** (tabular numerals) alongside **Noto Sans Arabic** and **Cairo**, with live persistent font switching in `PauseMenu -> Settings`.
- Added a free-standing **Dual-Speaker Pop-Out Dialogue Stage** (`DialoguePanel`, `<=25%` viewport bar area, pixel-art portrait support with clean enamel silhouette fallback, active highlight vs dimmed listener, skewed nameplate ribbons, RTL-safe typewriter reveal), a real read-only **End-of-Day Daily Recap** in `SleepPanel`, and a tactile **Relationship Warmth Meter** in Kashkool's People tab.
- Added centralized **Cozy Tactile Juice & Android Haptics** (`UiJuice`, `Haptics`, modal scrim transitions, rolling EGP counter + delta pills, rubber receipt stamps, calm ready-dish pulses, `permissions/vibrate=true`) with persisted **Reduced Motion**, **Haptic Vibration**, and **Dialogue Voice Blips** toggles in `PauseMenu -> Settings`.
- Upgraded `Soundscape` to a 5-bus hierarchy (`Master`, `Ambience` with modal low-pass ducking, `Radio`, `SFX`, `UI`, `Voice`) with an 8-voice polyphonic SFX/UI pool and expanded deterministic Cairo DSP sound cues (`tools/generate_audio.py`, including warm oud hospitality chimes, character-pitched voice blips, tactile UI taps/stamps/page turns, cooking/build SFX, and Market/Apartment ambient beds).
- **Save compatibility:** No save format change.

### Added — unified Sims-4 3D Build & Decor mode and clamped 3D Camera Rig

- Integrated `CameraRig3D` (per-location safe envelopes for Kiosk, Rooftop, Apartments, and Market Alley; orthographic zoom/orbit/pan clamping; Front/Iso camera anchors; `near = 1.0`, `far = 95.0`; automatic interior cutaway when zoomed inside `size < 7.2`; dynamic wall cutaway direction from `camera_rig.camera_direction()`).
- Replaced the 4 separate top-right floating 3D buttons with the unified warm Cairo `CameraHudBar` (Build/Shop, Walls Auto/Full/Cut, Floor Roof/Apt, Anchor Iso/Front, Recenter, Zoom `-`/`+`; all `>=44x44` touch targets, localized `ar_EG`/`en`, RTL/LTR aware).
- Wired `UnifiedBuildDock3D` and world-anchored `BuildFloatingBar` into `World3DBridge` and `Main` (`_begin_arrange()` routes 3D locations straight to unified build while keeping `BuildPanel` untouched for `--world-2d`; Escape/Back cancels active selection before closing the dock; WASD/joystick pans the build camera instead of walking; added desktop mouse wheel/middle/right tap-vs-drag orbit & pan, `R`/`Enter`/`Ctrl+Z`/`Home` shortcuts, and mobile 2-finger pinch zoom & pan).
- Added bilingual `camera_hud.*` and `ui3d.*` locale strings in `content/locales/ar_EG.json` and `content/locales/en.json`.
- **Save compatibility:** No save schema change (`schema 4 / revision 30`; `DecorPersistence3D` compatibility preserved).

### Added — Aseprite true pixel art UI kit, Loading Screen, Pause Menu, tactile cooking & Cozy Mastery

- Added a reproducible Aseprite true-pixel-art UI kit (`assets/ui/pixel/source/build_ui_pixel_art.lua`) generating `.aseprite` sources, `.png` atlases (`TEXTURE_FILTER_NEAREST`), and `pixel_atlas_manifest.json` with **72 unique item & dish sprites** (64 non-prepared items at `24x24` + 8 cooked Egyptian dishes at `32x32`), 40 HUD/cooking/UI icons, 30 warm Cairo 9-slice frames, 32 cooking station sprites, and an 8-frame steaming Nile tea loading animation.
- Added `LoadingScreen` (animated Nile tea glass, pixel progress bar, cozy flavor lines) for boot, session/3D start, and location transitions.
- Added `PauseMenu` (`Esc`, HUD pause button, Android Back `NOTIFICATION_WM_GO_BACK_REQUEST`) with clean simulation pause, Save Now, Settings (Language, `Master`/`Ambience`/`SFX` audio sliders, Mute, Fatigue Visual FX, embedded 3D Visuals controls), Controls guide, Return to Title with confirmation, and Quit (desktop only).
- Added `UserSettings` (`user://settings.cfg`) with automatic migration from legacy `user://language.cfg` and programmatic `Ambience`/`SFX` audio bus routing in `Soundscape`.
- Added positive-only **Cozy Mastery ("نَفَس حلو")** bonus (`game/cooking/cozy_mastery.gd`) awarding optional quality bonuses (+4 per sweet-spot up to +12), sparkles, and badge without any stress or penalty on normal play.

### Changed — compact HUD, drag-and-drop inventory, tactile cooking workbenches & unified 3D UI

- Redesigned `StatusStrip` into a sleek single-row pixel top bar (`~54–60px` tall), shrunk the interaction prompt to a floating `InteractionPill`, moved active cooking/cleaning timers to compact `MiniStatusChip` badges, and rebuilt `ToastStack` into an animated multi-pill stack (up to 3 concurrent pills with fixed RTL/LTR centering).
- Redesigned `InventoryPanel` into an icon-first `56–64px` pixel grid with corner quantity badges, freshness pips, mastery sparkle dots, container tabs acting as real Drag-and-Drop targets, category icon filter pills, and a single shared Inspector drawer; compacted `ProductCard` and switched `PaymentPanel`, `VisitorPanel`, `SleepPanel`, and `JourneyPanel` to content-adaptive `SheetControls.dialog()`.
- Upgraded `RecipePanel` with a persistent Order Ticket Rail, Visual Station Strip, natural Prep Flow (`Chopping → Pan → controls`), and upgraded all 8 cooking station art canvases (`tea`, `chopping`, `pan`, `serving`, `pot`, `fryer`, `oven`, `shawarma`) to extend `CookingFeedbackSurface` with pixel animation, flames, drop-zone highlights, sparkles, and extended audio cues.
- Unified `World3DBridge` overlays and `SimsDecorDock3D` into the warm Cairo `CozyTheme` (`>=44px` touch targets, localized `ar_EG`/`en`, registered in `ModalCoordinator`, routed 3D toasts/prompts into `Hud`, moved 3D Visuals into `PauseMenu -> Settings`).

### Fixed

- Fixed the `prepared_food` blank-plate bug in `InventoryPanel` by loading `ItemGlyph` sprites via `attributes.food_id`, so all 8 cooked Egyptian dishes display distinct icons.
- Fixed `UiText.refresh_tree()` resetting horizontal centering on centered labels and `ToastStack` pills.
- Fixed `_unhandled_input` modal priority in `Main` so `Escape`/Back cannot dismiss active `PaymentPanel` settlements.
- **Save compatibility:** No reset required; Cozy Mastery stores optional backward-compatible fields (`craft_mastery` on active jobs and prepared items) while preserving save schema 4 / revision 30.

### Changed — playtest polish: crisp 32x32 items, restored Nile clock & icons, full-bleed loading screen, visual stovetop

- Upgraded all 64 non-prepared items in `items_pixel_atlas.png` to solid native `32x32` pixel art (total `256x288` with the 8 dishes) and removed the centered red pin from 9-slice cell `23` (`OrderTicket` / `RecipePaper`) so wide cards display a clean, uniform terracotta top stripe.
- Restored the circular brass Nile clock dial (`assets/ui/nile/clock.svg`) in `StatusStrip` and switched the 9 core HUD icons back to crisp `48x48` illustrated regions from `assets/ui/nile/icons.svg`; enlarged `InventoryPanel` slots (`72x72` regular / `60x60` compact) and inspector glyphs (`72x72`).
- Replaced the small loading card with a full-bleed animated twilight Nile Corniche scene (`NileLoadingScenery`: dusk sky gradient, crescent moon, stars, Cairo domes/minaret/palms skyline, shimmering ripples, drifting felucca, flickering lantern, steaming tea glass) across both `LoadingScreen` and `LocationTransition`.
- Replaced cookware text buttons in `RecipePanel` with an interactive visual `StovetopStage` (brushed-stainless burner grate, pulsing drop ring, real drag-and-drop cookware mount/unmount with clink pulse, grounded mounted pan/pot glyph, and visual cookware shelf); collapsed mismatched recipes into a compact muted strip.
- Shortened simulated travel durations in `content/travel.json` to `2.5–3.5` game minutes and transition fades in `content/ui.json` (`0.25s` out / `0.18s` in).
- Fixed `InteractionPill` vertical 1-letter-per-line Arabic wrapping by measuring single-line width before enabling `AUTOWRAP_WORD_SMART`, suppressed floating 3D overlay buttons under blocking modals, cleared stale rooftop stair prompts when inside Kiosk/Market/deactivated, and normalized pre-existing mixed tabs in `game/app/main.gd`.
- Replaced blocky pixel icons with a unified Nile Storybook SVG icon system (`tools/build_nile_svg_icons.py` generating `assets/ui/nile/items_atlas_v2.svg` with all 64 items + 8 Egyptian dishes at `64x64`, `items_svg_manifest.json`, and `assets/ui/nile/ui_icons_extra.svg` with 31 UI icons at `48x48`, rendered with `TEXTURE_FILTER_LINEAR` in `CozyTheme` and `ItemGlyph`).
- Fixed vertical 1-letter-per-line wrapping on shrink-wrapped `MasteryBadge` pills (`"جاهز على العين: طاسة"` and `"نَفَس حلو"`) by introducing `SheetControls.badge_label()` (`AUTOWRAP_OFF`) and enforcing `AUTOWRAP_OFF` on `OrderTicket` / `MiniStatusChip` labels.
- Redesigned `TitleScreen` around a live 3D golden-dusk Kiosk & Nile Corniche diorama (`TitleScenery3D`, smooth dusk gradient vignette, masthead diamond flourish, icon-equipped actions, integrated 3D/2D switch, Sound/Quit row, and `VERSION` stamp) and enabled 3D Kiosk mode by default in `Main` (`--world-2d` opt-out; existing 3D saves preserved).
- Balanced typography sizes across `CozyTheme` (`regular`/`compact`/`tight`) and `SleepPanel` (removed oversized Heading styling on sleep preview text).
- Added official OFL `NotoSansArabic.ttf` + `NotoSans.ttf` fallback fonts alongside `Cairo.ttf` with a live persistent Font switcher (`PauseMenu -> Settings -> Font`, stored in `user://settings.cfg`).
- Fixed hover/hover_pressed styling and font colors across `CheckButton`, `CheckBox`, `Button`, `OptionButton`, `PrimaryButton`, `QuietButton`, `DangerButton`, `NileButton`, `StationTab*`, and `PopupMenu` (zero white-on-cream text on hover).
- Upgraded `TitleScenery3D` to render the player's **actual saved 3D Kiosk** (layout, paint, placed furniture, and saved time of day) read-only from disk when a save exists.
- Eliminated coplanar Z-fighting across the 3D Kiosk walls, corner posts, top fascia beams, door header, front service sill, cutaway corners, and floor border/tiles in `kiosk_visual_3d.gd`, and raised orthographic camera `near` to `1.0` in `title_scenery_3d.gd` and `world_3d_bridge.gd`.
- Replaced all 4-pointed AI sparkle icons across `items_atlas_v2.svg`, `ui_icons_extra.svg`, `hud_ui_pixel_atlas.png`, and `cooking_stations_pixel.png` with authentic Nile motifs (brass merchant wax seals, golden chef award ribbon medallion, warm golden hearts, crescent moon dots), switched `TitleScreen` `"يوم جديد"` to `"morning"` (sunrise), and switched the HUD cleaning chip to `"check"`.
- Fixed mixed tab/space indentation in `game/app/main.gd` flagged by Godot import.
- **Save compatibility:** No save schema change (`schema 4 / revision 30`).

### Added — offline CNE free-chat, romance progression & proactive social AI

- Wired the offline Character Narrative Engine (`CNEDialogueRuntime`, `CharacterMind`, `IntentResolver`, `StoryletDirector`) into `GameSession`, `NarrativeDirector`, `VisitorPanel`, and `DialoguePanel` for bilingual Egyptian Arabic and English free-chat ("دردشة حرة / Free chat") with any visiting resident, responding to live mood, needs, time of day, tasted kiosk food memory, and bystander privacy within `hearing_radius`, plus optional CNE ambient and counter reactions when no authored Ink encounter is queued.
- Added the directional `affection` relationship axis, hidden-until-spark romance stages, exclusive mutual commitment without friend penalties, Notebook affection progress bars, generalized proactive visitor meetings, multi-pair peer encounters, and `CharacterLife.satisfy_social()` refresh on completed personal talks, CNE free-chat turns, and peer encounters.
- Validated `cne_profiles.json` and `cne_intents.json` (including EN/AR `{slot}` parity) automatically during content validation.
- **Save compatibility:** Save schema 4 / revision 30 adds the `affection` axis, romance commitment, and CNE rolling dialogue memory (`cne_memory`); earlier unpublished saves, including revision 29, are preserved and require a new game, with no migration.

### Added — 3D VRoid cast, dynamic wardrobe variations & character pipeline

- Added the optimized VRoid Studio player character (`assets/three_d/characters/player.glb`, ~2k polygons, 2 matte Nearest-filtered materials, 20 standardized Godot Humanoid bones, 1.72 m height with soles grounded at `y=0`) along with automatic T-pose arm/elbow retargeting in `CharacterVisual3D` for natural idle, walk, sit, drink, and carry poses on GL Compatibility.
- Added dedicated optimized VRoid `.glb` models for all 10 named Cairo visitors (`amgad`, `mahmoud`, `samir`, `hassan`, `farid`, `youssef`, `passer`, `nadia`, `salma`, `mona`; ~1.3k–2.9k polygons each, varied natural heights `1.62 m`–`1.77 m`), renamed `salma` display name to `سلمى` / `Salma`, added zero-extra-draw-call dynamic wardrobe/appearance tinting for `salma` (dress & shoes), `mona` (outfit), and `passer` (outfit, skin & hair), and disabled redundant shadow passes on VRoid `Face`/`Hair` sub-meshes so Kiosk stays `<= 185` draw calls even with 5 active VRoid characters at night. No save-format or version change.

- Fixed VRoid character scale (`1.61 m–1.77 m`), exact `y=0` sole grounding, real lit matte PBR shading (converting VRoid `KHR_materials_unlit` to per-pixel lit Principled BSDF), and skin/clothing layer poking across all 13 GLBs via connected-island BVH occlusion culling (skin + inner cloth layers), hem/cuff seam tucking, and UV/material-delimited decimation.
- Added shared retargeted Mixamo Humanoid animation library (`assets/three_d/animations/humanoid_mixamo.glb`) with velocity-synced playback (zero foot sliding), natural walking speeds (`1.65 m/s`, `Shift` brisk walk `2.35 m/s`, NPC `1.25 m/s`), Godot 4.7 `SkeletonModifier3D` procedural/IK overlays (Look-At, Carry, Drink, Pick), and wall-safe LOS interaction reach (including exact rooftop and apartment interior bathroom triggers) across `World3DBridge` and `InteractionRouter`. No save-format or version change.

### Fixed — movable furniture and visitor destinations

- Reserved chairs and table destinations follow committed placement and rotation; unreachable reservations are released, occupied chairs cannot be moved, and storing a table redirects waiting visitors to its authored service-window fallback without changing their pending order. Mounted equipment keeps its host and follows host rotation. No save-format or version change.

### Added — native mobile playtest controls

- Native mobile uses a left touch pad and independent A/B/close actions wired into the existing motor and interaction router. Input is cleared on focus loss, application pause, transitions and modal panels; world prompts use the touch keys and a separate central lane. Desktop keyboard controls remain unchanged (desktop test opt-in: `--touch-controls`). Bilingual compact native synthetic touch qualification is part of CI. An independent ARM64 debug APK export pipeline uses the pinned Android template and checks packaged content and signing; actual Android hardware acceptance remains open. Enable ETC2/ASTC texture imports required by the Android export preset. No save-format or game version change.
- Correct the Amgad referral and learned notebook note in both locales to describe traveling to the shop, not ordering a delivery by phone. Pinned-compiler output and stable localization IDs are synchronized; effect semantics are unchanged. Active unpublished saves using an older story graph are not guaranteed compatible and are never silently reset.

### Changed — source-qualified merchant referrals

- Uncle Amgad’s existing one-time used-fan offer now requires the actual heard conversation and applied knowledge effect. The phone shortcut and shop use the same source check; the price comes from the authored offer and the purchase receipt records its exact source. No stacking, global relationship discount or new stock/prices. Save revision29 preserves referral evidence; earlier unpublished saves are retained and require a new game.

### Added — stock-backed visitor retail sales

- Existing visitor purchase choices can include displayed sealed snacks and drinks, subject to the same optional-buying intent, budget and hospitality constraints. At the existing service destination an eligible visitor buys one real unit; the ServiceSystem records the actual display, acquisition lot, buyer, time and payment and commits stock, receipt and wallet before notifying the UI. One retail sale per visit; no recurring passive income, fabricated prepared-food order or taste event. Closed/suspended kiosk, unavailable display stock and duplicate actions cannot grant income. Bilingual inventory shows unit selling prices and the latest sale for each display. Provisional prices; the customer uses the existing service destination, not a new shelf-picking animation. Save revision28 carries retail intentions and receipts; earlier unpublished saves are preserved and require a new game.

### Added — physical retail stock foundation

- Buy wholesale sealed snacks and drinks, and buy/place a snack shelf or display cooler. Displays have a real 24-unit capacity, accept only their authored product type, and preserve acquisition lot/cost evidence when restocked from local storage or a purchase bag. A filled display cannot be moved or stored. Existing inventory UI shows actual stock and nearby compatible restock actions. Retail sale settlement, visitor choice, and cooler temperature simulation are not part of this first slice; prices and prototype art are provisional. New stock keys require save revision27; older unpublished saves are preserved and require a new game.

### Fixed — loading and basket layout

- Keep the bilingual loading status on the same viewport-sized UI canvas as the title screen, so slow Web content loading no longer compresses the status into a narrow vertical strip. No save or gameplay contract change.
- Keep the short Remove action in the market basket on one line in both languages, rather than splitting the word across lines.

### Added — stovetop tea pot

- Buy an owned tea pot from the cookware shop, mount it on a gas burner, electric hotplate or range burner, and prepare the same measured cup of tea with the existing pouring and stirring workbench. Both steps reserve that real burner; a second range slot can run independently. The utensil remains owned after serving or cancellation. Frozen tea step structure, heat source and utensil are checked on restoration without rewriting frozen durations; earlier market snapshots may be incompatible with the expanded stock. Same cup recipe, doses and brewing timing; provisional price and schematic art, no separate loose-leaf pot batch, new recipe, clock or save revision.

### Added — microwave reheating

- Buy an owned, mountable microwave at the appliance shop and reheat the same eligible plated meals in three game minutes instead of eight in an oven. Its reheating-only capability cannot start baking or raw cooking; the real device is occupied until retrieval, with early retrieval and mid-cycle save/restore supported by the existing prepared-temperature contract. Thermal evidence distinguishes microwave and oven cycles, and the actual equipment must match that evidence on restoration. Reheating never resets exposure, lost texture or cooking damage. Localized controls describe an empty microwave and display its actual cycle duration. Price and timings are provisional; previous oven evidence stays unchanged, but earlier market snapshots may be incompatible with the expanded catalogue. No save deletion, migration, version bump or new recipe.

### Added — live pan additions

- Start kebda or sausage with their core ingredients, then add the reserved peppers (and kebda seasoning) during cooking using the existing drag/drop or press actions. Starting consumes only the staged ingredients; subsequent additions debit their actual measured reserved amounts once. The nominal cook target extends when an addition needs more heat. If ingredients are still missing at the nominal endpoint, the burner pauses automatically; add the remainder and turn the heat back on. No reaction-speed challenge, refund of used ingredients or new inventory/clock owner. The workbench and station status expose waiting/resume state; save validation reconciles consumed and reserved inputs and addition evidence. Earlier pan jobs without the new frozen contract are rejected without deleting the save. Timings and automatic pause are provisional gameplay abstractions.

### Changed — batch sizing and physical capacity

- The seven existing measured batch workflows freeze authored size-specific input amounts, preparation and cooking times, and applicable cut/stir targets. New options are one/three/six sausage portions, two/four ful portions and one/two/four baked potato portions; existing defaults are unchanged. Actual mounted pans and pots, fryer and oven endpoints enforce a portion capacity before reservations or ingredient consumption. The baladi oven holds four baked portions, conventional ovens and range oven slots hold two. The picker previews cooking time, and food art reflects the selected and remaining amount relative to capacity. Prior frozen batch jobs without the new process contract are rejected without deleting the save. Gameplay values are provisional; no new cookware SKU, dynamic volume simulation or recipe.

### Fixed — session resource lifetime

- Release the old cooking, inventory, hygiene, customer-experience and related service graph when a game session is replaced or closed. Named callbacks avoid reference cycles while preserving the existing signals and sugar-selection behavior. Regression tests cover save replacement and concurrent cooking, delivery and personal consumption on the shared simulation clock. No gameplay balance or save contract change.

### Added — prepared meal reheating

- Newly prepared portions retain their own lazy normalized warmth separately from freshness, texture and cooking damage. Eligible plated meals can occupy an actual available oven slot for an eight-game-minute reheating cycle and be retrieved early or after completion; the oven remains occupied until retrieval. Cooling follows storage context, and neither reheating nor refrigeration renews freshness or restores lost texture or quality. Localized station controls expose the real item and cycle progress. Older portions without temperature evidence remain servable but cannot be reheated. Timings and automatic transfer to the oven tray are provisional; no microwave or new recipe.

### Added — chilled liver preparation

- Prepare 100g or 200g of actual raw liver with measured seasoning at a preparation surface, returning the marked lot to usable cold storage. Marination requires 15 accumulated chilled game minutes, preserves acquisition age and exposure, and retains the actual grade, seasoning quality and source receipt. Select the prepared-liver route to withdraw the required amount for the existing breaded-liver coat/fry workflow; the direct route remains available and seasoning is not charged twice. Preparation receipts reconcile all live, consumed and discarded quantities on restore. Localized lot readiness and preparation controls use the existing inventory and cooking owners. Timings, amounts and instant surface preparation are provisional gameplay choices; no new dish or version bump.

### Added — raw liver freshness

- Raw liver lots retain their acquisition age when packed, split, chilled or exposed to an inactive fridge. Expired lots cannot be reserved or consumed, and may be explicitly discarded from storage or bags once unreserved. The inventory shows raw usability and offers readable, responsive actions. Cooking retains raw consumption-age evidence, and restore rejects incompatible earlier liver lots/jobs without deleting the save. Expiry values are provisional gameplay balance. Preparing and withdrawing marinated slices ahead of frying remains separate work.

### Fixed — cold ingredient storage

- Both raw liver grades now require real cold storage, including starter stock, market purchases, supplier capacity checks and kebda/pane ingredient reservations. Initial stock is granted after equipment initialization, and legacy grants use compatible usable storage. Cooking revalidates the reserved lot, required storage and availability before consumption; switching off a refrigerator cannot bypass the ingredient requirement. Incompatible stored ingredients and frozen reservations reject on save restoration without deleting the save. Raw ingredient aging and preparation of marinated slices ahead of frying remain separate work.

### Changed — freshly fried portions

- Choose one or two measured portions of fried potatoes or breaded liver. Freshly fried food gradually loses crispness independently of its storage-adjusted freshness; plating and refrigeration do not restart its cooked age. The current eating quality is used by the existing service and taste authorities. The fryer and inventory show crisp/softening/soft status, and the finished raised basket cannot pretend to be hot-held by turning the fryer back on. Earlier frozen fried-food jobs without the authored batch profiles reject without deleting the save. Timings, quantities and quality loss are provisional. Cold raw liver preparation and dedicated reheating are not implemented in this slice.

### Changed — progressive rotisserie

- Roast shawarma one exposed layer at a time. Slice a ready portion, then let the newly exposed layer cook; the spit stays on until the last cut or a terminal overheat/time limit. Each portion preserves its own cooking evidence and exposure since loading. The workbench shows the shrinking cone, readiness and overheating; burnt cones cannot supply new portions. Earlier frozen shawarma jobs without the new rotisserie contract are rejected without deleting the save. Timing, three-layer yield and terminal discard policy are provisional gameplay choices.

### Changed — ful hot holding

- Keep the actual cooked ful pot warm on low heat, switch off to cool, and gently reheat without restoring lost quality or freshness. Excess heat gradually thickens/dries and eventually ruins the batch; the workbench shows warmth and damage, and disables serving once the batch is unservable. Each served portion retains its own evidence. Saves with an earlier frozen ful workflow lacking the required holding profile are rejected without deleting the save; unrelated save contracts and revision26 are unchanged.

### Changed — tactile cooking feedback

- Scoop filling directly from the illustrated pan onto bread or a plate, including an optional second scoop for supported filling sizes. The preview follows the staged portion; stock changes only when finishing it. Buttons remain available, and stale or unservable batch drags are rejected against live state.

- Quiet original one-shot cues accompany changed measures and accepted cuts, stirs and pan additions. The existing Soundscape owns playback and mute; no per-frame sound triggers or new ambient loops.

- Measured tea and sugar respond to real dose changes; accepted stirring, chopping and pan additions animate briefly. Kettle and pan heat show restrained animated steam and pan bubbles. Feedback follows the existing action and heat state, stops when hidden or no longer relevant, and never changes stock, recipe quality, timing or saved data.

### Added — oven workbench

- Prepare and load the existing measured baked-potato batch in an electric, gas or baladi oven, adjust heat, see the tray and readiness, and serve portions with the existing menu and freshness rules. The shared heated-batch controls also serve the fryer. The tray illustration follows the existing device-owned batch; it is not a separately carried tool or door-control mechanic. No save format change.

### Added — fryer workbench

- Prepare measured potatoes directly at the fryer, or coat liver at a preparation surface and carry its bowl to the fryer. Load by dragging or pressing, adjust heat, see cooking progress and the ready batch, then use the existing serving formats and additions. The basket illustration reflects the existing automatic ready transition; it is not a separate tool or timer. Expired batches cannot be served. No save format change.

### Added — shawarma workbench

- Follow the existing shawarma bowl through preparation, real cold storage, carrying and loading the rotisserie, roasting, slicing one portion and assembling a sandwich. Drag the actual held bowl to the illustrated fridge or spit, or use buttons. The marinade timer only advances in usable cold storage; the spit still stops heating automatically at readiness. Real batch freshness prevents slicing expired food. Existing learned recipe, equipment, assembly choices and save rules are unchanged.

### Added — sausage workbench

- Buy fresh sausage at the market, refrigerate it, then cut and cook a three-portion batch in the existing pan. Stir and control heat, serve in baladi or fino bread or on a plate with optional chili, tahini or pickles. Uses existing stock, cooking and receipt ownership. Save revision26 adds the market stock key; older unpublished saves are preserved and require a new game.

### Added — ful workbench

- Follow the owned ful pot from measured ingredients through soaking, carrying it to its reserved burner, low-heat cooking and portioning. Drag the carried pot onto the burner illustration or use the accessible buttons; change heat and see live progress and portions. Uses the existing inventory, recipe and serving rules, with no save format change.

### Changed — tea preparation quality

- Light and strong measured tea are equally valid when prepared with the same technique and ingredients. Brewing time, stirring sweet tea, ingredient quality, hygiene and fatigue still affect the cup; personal strength preferences affect the customer's taste, not the intrinsic quality grade. Frozen tea recipes now store permitted doses rather than dose grades. Save revision25 requires a new game from earlier unpublished revisions; old files are preserved.

### Added — voluntary order withdrawal

- Review an ordinary accepted order even with empty hands, apologize and confirm cancellation, or keep it unchanged. No food is consumed or money collected. Promised hospitality and delivered bills cannot be cancelled this way. The customer returns to independent leisure; their original stay clock is not extended or reset. Wait memory records the cancellation time separately from the later departure. No save format change.

### Changed — customer memory

- Food affinity and remembered taste dialogue now depend on the food actually tasted and personal fit, not the price paid. Commercial experience still retains the value of the sale. A previous accepted but unfulfilled order modestly affects the next purchase choice for that food only; a later visit without an order clears this hesitation. No lost relationship points, forced departure or reduction in independent visits. No save format change.

### Added — voluntary service discounts

- Choose a voluntary 20% discount at service or when collecting an unsettled bill. The original quote and actual discount are retained separately, with the final payment recorded once. Discounts never replace promised hospitality, do not change menu prices and do not grant extra relationship points. Save revision24 requires a new game from previous unpublished revisions.

### Added — service recovery

- When the held food differs from a pending order or cannot be served, apologize and return to preparation after a short contextual customer reply. Different dishes can now reach the order review. Refusal of a bread alternative leaves the original order and held food untouched, and the player can apologize without settling or consuming anything. Replies account for familiarity; no new relationship points, discounts or receipt changes.

### Added — consensual bread alternatives

- Ask a customer whether the other bread type is acceptable when the same liver sandwich was prepared. Authored customer willingness, explicit consent before settlement, original quote and actual served variant remain distinct. Refusal leaves both food and pending order unchanged; no automatic substitution or price increase.

### Added — personal tastes

- Four initial customer profiles express soft preferences for tea strength or sandwich filling. Actual measured tea and served filling influence taste fit, not strict order acceptance or intrinsic food quality. Existing remembered taste comments now include localized, concrete personal feedback.

### Added — holding heat

- Alexandrian liver held on high or medium heat accumulates irreversible quality damage; low heat avoids extra damage while ordinary freshness still declines. Turning heat off cools the batch and reheating restores warmth, not lost quality. Each served portion freezes its own heat damage, and a burnt batch cannot be served. The pan shows warmth, drying and burning. Thermal rates are provisional gameplay values.

### Added — adjustable sandwich filling

- Scoop an extra portion into a baladi or fino liver sandwich. The draft is reversible; serving consumes the chosen one or two filling units from the real batch, one bread and the selected extras. Finished food and its source evidence retain the amount. Extra filling is a voluntary generous portion at the existing menu price, not a new quoted size.

### Added — serving variety

- Alexandrian liver can be served in baladi or fino bread, with optional tahini and pickles as real purchasable ingredients. Exact order variants, stock consumption and independent menu prices distinguish the bread types.

### Added — configurable cooking batches (#52-D)

- Choose one, three, or six portions of Alexandrian liver before starting. Authored batch profiles define exact material quantities and update availability and the ingredient preview; the selected yield is frozen in the cooking job. The pan illustration scales with the batch and remaining portions.

### Added — interactive serving assembly (#52-D)

- Assemble a portion of Alexandrian liver on an illustrated board: choose bread or plate, scoop, add available menu extras, optionally wrap to go, then finish. Draft actions are reversible and consume nothing until the existing atomic serving transaction. Display matching-food pending orders without automatically choosing their options; intrinsic food quality remains separate from exact order matching.

### Added — interactive pan (#52-D)

- Stage each measured, reserved ingredient onto the illustrated pan using drag/drop or presses; start cooking only with all ingredients loaded. Consume them atomically at the preparation commit. Stir during active heating using circular gestures or a press alternative; completed turns influence intrinsic quality. Heat controls share the workspace, and the holding view depicts the remaining portions.

### Added — interactive chopping (#52-D)

- Slice the reserved liver, onion and green pepper on an illustrated chopping board using continuous strokes or press alternatives. Actual cut progress is owned by the cooking job; the existing preparation command consumes the measured ingredients once and incomplete cutting lowers technique quality without blocking cooking.

### Added — interactive tea workbench (#52-B/C)

- Measure tea and sugar in a 2D workspace, drag the ingredients onto the illustrated saucers or use button alternatives, heat water, pour over the measured ingredients and serve the cup. Draft quantities reserve real ingredient lots when heating begins and consume them only at the validated pour action. Actual tea strength and brew timing affect quality; sugar is derived from the measured dose. The electric kettle heats water, not the tea itself. The final serving consumes existing packaging through MenuService.
- Stir sweet tea by moving the spoon in circles or using the accessible action. Completed turns persist with the cooking job and influence the result; stirring is optional and has no speed requirement. Pouring uses the existing soundscape cue.

### Added — independent cooking slots (#52-A)

- Buy and place a two-burner gas range with a built-in oven. Each burner and oven has its own recipe, cookware/batch slot and heat control. Select a station from its localized cooking panel; simultaneous cooking does not duplicate the physical appliance or allow one utensil to occupy two burners.

### Added — portable cookware (#52-A)

- Own and purchase a ful pot. Place it on a free preparation counter, soak a measured batch, carry the same full pot to a free burner, and serve from it. The empty pot remains on the burner. The pot and food stay linked through transfer and current-version save/restore.

### Changed — cooking appliances (#52-A)

- Replace the starter liver griddle with a single-burner gas stove. The pan mounts on compatible gas or electric burners and remains independent of the food. Liver and ful use burner heat; a direct griddle is not a vessel host.
- Add purchasable electric hotplate, gas oven and traditional gas-fired baladi oven; existing oven is electric. All three ovens use the real bake workflow. Electric kettle is sold by the appliances shop. Energy source is authored metadata, not a fuel or electricity simulation.
- Keep griddle definition distinct but defer its sale until a direct-surface recipe is available. Stove visual follows actual mounted cookware. General filled-vessel movement, microwave/reheating and differentiated oven thermal behavior remain future work.

### Added — interactive cooking foundation (#52)

- Alexandrian liver now requires an owned frying pan, independently of the food batch. A starter pan and purchasable replacements are available; the player mounts the pan on a compatible burner and removes it explicitly, using drag-and-drop or buttons. It remains mounted when a batch ends or is cancelled; the existing recipe interface displays cookware availability.

### Added — measured products and packages (#51)

- Buy branded or loose tea and other ingredients by real package size; stock and cooking consume integer grams, millilitres or individual pieces. Storage uses authored per-product load rather than adding unlike physical units.
- Shop receipts preserve exact offer, net contents and allocated cost; supplier contracts freeze package quantities, sizes and prices. Retries do not duplicate grants or charges. Inventory, baskets, recipe requirements and supplier screens display localized quantities.
- Tea uses 4 g per cup and 0/8/12 g sugar according to the existing sugar choice. Add provisional Sivelo/Orveta brands, sugar, milk and coffee catalog entries; coffee brewing and persistent cookware are not part of this batch. Sizes, recipe doses and prices are provisional playtest balance.
- **Save compatibility:** schema4/revision23 requires a new game. Earlier saves are rejected rather than silently reinterpreting old units as grams; existing files remain preserved. No historical migration, version bump or release.

### Changed — interface copy

- Remove repetitive time-continuity reminders from storage, accounts, arrangement, shops and travel in both languages. Actual time and simulation behavior are unchanged.

### Added — six-shop market hub (#50)

- One market trip with six independent shop catalogs, an illustrated bilingual storefront selector and a lightweight non-interactive backdrop. Per-shop baskets retain their drafts when returning to the hub, but reviewed quotes are invalidated.
- Choose return to kiosk or rooftop; deliver purchased items and hosted furniture containers to the selected destination. Unpaid quotes cannot cross journey boundaries. Independent appliance/homewares routes remain available.
- Save revision 22 retained. The exact former three-shop stock layout gains only the three new merchants' initial stock; depleted stock and receipts remain unchanged. Legacy quantities and equipment semantics stay intact pending #51/#52. Older binaries are not guaranteed to read new saves.

### Added — shopping basket

- Add a temporary per-shop basket for one outing, with multiple offers, quantity changes, removal, search continuity, a full-width review page and one authoritative quote/checkout. Closing or editing invalidates confirmation; no payment until explicit confirmation. Existing product units remain until #51. No save format or version change.

### Changed — integrated cozy UI playtest

- Redesign all existing player interfaces with one native ivory/sage theme, consistent cards, headings, primary actions, visible keyboard focus and responsive scrolling. Includes title/Continue/loading, HUD/actions/settings, shops, inventory, cooking/serving, dialogue/visitors/payments, notebook/history/accounts, suppliers, district, travel, sleep and arrangement.
- Keep real quantities, prices, quotes, ingredient provenance, authored narrative and every gameplay command. Arabic RTL and English LTR share the same layouts; narrow panels wrap actions and retain readable text.
- Add deterministic production-control previews and bilingual wide/narrow interaction regressions. Refresh stale legacy test fixtures against current content and service APIs without changing game balance.

- Correct Cairo font metrics and reduce excessive line spacing; adapt dialogue height to actual wrapped content while keeping its 25% area limit, preserve action targets, and protect painted UI borders. Landscape-only responsive UI.

**Save compatibility (UI batch):** no schema/revision, save semantics, gameplay timing or financial logic change. No new game requirement is introduced by this UI batch. VERSION remains 0.4.0-prealpha.1; this work is an unmerged development playtest, not a release. Future market/cart/material/cookware/retail features in #49–#54 remain separate.

### Character and cooking v2 preview target: 0.4.0-prealpha.1

- Add authored preferences for all12 current characters and lightweight saved hunger, thirst, tiredness and company intentions. Contextual weighted choices preserve quiet visits; rest/company affect existing social behaviour without increasing the four-person cap. Weather remains a neutral interface.
- Track ingredient lots, category-specific grades and actual purchase costs. Prepare liver/pane/ful/potato batches through shared preparation, soaking, transfer, heat and holding commands, including overnight ful. Learned shawarma retains its sourced teaching path.
- Choose real plate/sandwich, here/takeaway and compatible additions; consume their actual ingredients and packaging. Set menu prices freely. Accepted orders retain their chosen content and price after menu edits; gifts remain distinct and prices gain no implicit tip.
- Let freshness decline gradually with a comfortable grace period. Storage affects future decline; splitting, pouring or reheating does not make old food new. Clearly refuse unservable food and allow deliberate disposal.
- Remember only a person's confirmed on-site taste, personal fit and paid value. Takeaway and departure do not invent eating. Bounded own memories can influence future choices/returns under existing quiet arrival limits.
- Add reusable relationship-gated Ink comments about personally noticed additions, actual tastes, optional requests and observed cleanliness changes. Heard sources/cooldowns prevent repeats and knowledge inheritance; suggestions do not unlock recipes or create quests.
- Add bilingual recipe/serving and price controls. Correct double bread consumption in shawarma and exclude personal-only food from commercial offers while preserving self-use.

**Save compatibility (character/cooking batch):** schema4/revision22 requires a new game for all earlier unpublished saves, including revision21. Unsupported/corrupt primary and backup files are retained; no historical migration is added.

This is an optimized development preview, not a formal tagged release. Connected native observations, normal Web startup/Continue checks and a brief matched populated render observation are bounded evidence; natural long-session pacing, economy, device FPS and broader human acceptance remain open. See [integration evidence](docs/notes/2026-10-31-character-cooking-integration.md).

### Previous semantic narrative preview target: 0.3.0-prealpha.1

- Add typed shared narrative policies, directional acquaintance and meaningful shared days, per-character source-backed knowledge, scoped consent, and once-only message lineage.
- Convert home invitations/cancellation/company/goodbye, personal check-in request/reply/delivery and recipe connection/teaching/followups onto shared rules. Explicit player choices establish promises and delivery; domain owners retain actual home/workshop/cooking outcomes.
- Preserve teaching continuation and saved/returning choices after their own learning or consumption; restore localized notebook recipe instructions from canonical assertions.
- Add offline author diagnostics with actual manifest paths, conservative source/contradiction warnings, explicit shared-story uncertainty and same-provider saved-state explanations.
- Retain quiet no-commerce company, shared old/new gain caps and the prior floor/roof batching correction. The remaining29 owner-specific encounters are explicitly inventoried; full universal conversion and human pacing/visual/audio acceptance are not claimed.

**Save compatibility (semantic batch):** schema4/revision21 requires a new game for all earlier unpublished revisions, including20. Current coherent saves are validated with their source proofs; unsupported/corrupt primary and backup files are retained. No historical migration or archived Ink graph added.

This is a clean-source development preview candidate, not a formal tagged release. Integrated bounded observations do not establish user-device FPS or human feel.


### Earlier playtest correction target: 0.2.1-prealpha.1

- Batch static kiosk floor and roof fills before line details, removing the primitive alternation introduced by the combined preview. Matched rendered kiosk observations reduced draw calls2497→235 with pixel-identical frozen scenes; user-device FPS remains to be judged in play.
- Personal topics now require prior-day acquaintance; messages require knowing both people for multiple days and hearing the relevant story. Home invitations require familiarity/trust and meaningful company across several days.
- Quiet optional daily company builds the existing relationship without spending, gifts or workshop participation; repeating it on the same day adds no gain.
- Farid first mentions his shawarma connection in heard Ink speech; only that knowledge opens the recipe question, and taught basics gate its follow-ups.

**Save compatibility (correction):** schema4/revision20 requires a new game for earlier pre-alpha saves (including revision19); files are preserved. No migration or archived Ink graph added.

Previous development target: **0.2.1-prealpha.1**, correcting the combined playtest. An optimized development package is not a new formal tagged release.

The following combined-playtest features were first delivered in development preview0.2.0-prealpha.1.

**Previous combined preview save impact:** schema4/revision19 required a new game for earlier pre-alpha saves, including revisions16–18. Unsupported saves show the localized requirement; their primary/backup files are retained. No historical migration or archived Ink graph is added. That revision restored active seats, invitations and visits; the current correction uses revision20 as stated above.

### Added

- Deliberate paid service or hospitality, separate handover/settlement receipts, three natural gift-acceptance phrasings and humane refusal; actual outcomes can be remembered later. The recipient waits while the player decides.
- Two new multi-day conversations about Youssef's studying and Farid's old radio, with optional sourced questions/replies and once-only delivery receipts.
- Explicit player sit/stand in both venues using the actual furniture-derived seats. Occupied chairs/tables cannot be moved, stored or cleaned; movement/Esc/travel/sleep releases the player seat.
- Optional next-day home invitations to known Farid/Youssef, postponement/cancellation and a grounded home conversation/goodbye. The existing one-person household visit owner and furniture seats also serve the landlord. Actors cannot be physically present at home and in the workshop/kiosk simultaneously.
- Two ordinary starter home chairs, transferable through existing furniture rules, and a bundled Arabic playtest guide. CI retains one complete versioned development package with guide/licenses/source metadata.
- Bounded narrow-passage priority/retreat coordination; speaking/seated people and player keep control of position. Impossible refuges wait/reconsider safely; domain visit goals remain owned by their systems.

### Changed

- New-game finite savings240EGP (previously45); paid base prices tea12EGP/kebda28EGP. Three-week bounded mixed service/food/ingredients/rent/upkeep observations support quieter low-volume play with gifts. Rents, needs, tips, attendance and cooking windows stay unchanged; no indefinite solvency guarantee.
- Closed kiosk signs prevent new shopping approaches/requests while independent visits continue. Already accepted orders can still be served deliberately.
- Warmer worn paving/timber, corrugated roofs, clearer ordinary furniture/lights/signs and restrained river/far-bank/boat rendering. Existing original audio/mix remain; appliance sounds now follow actual local jobs/heat state.
- Home presence participates in workshop scheduling. A scheduled trial waits until its participants really leave, including an ongoing home conversation.

### Fixed

- Duplicate financial input does not consume another item, repeat income or reward; promised gifts cannot be changed to paid sales. Receipt item/recipient/provenance links are validated.
- Blocked seat access is rejected. A home guest relinquishes failed/obstructed seat routes and keeps a safe standing fallback instead of endlessly overwriting navigation recovery.
- Earlier-save rejection is displayed on the title screen, including the preserved-file/new-game explanation.

## [0.1.0-prealpha.2] - 2026-10-27

First published numbered pre-alpha baseline, including the complete candidate1 feature/policy baseline below.

**Save compatibility:** No save-format change in this batch (schema4/revision16). Pre-alpha backward compatibility remains optional; future reset requirements will be explicit.

### Fixed

- Tagged CI now fetches the actual annotated tag object for a shallow checkout before enforcing source/tag consistency.


## [0.1.0-prealpha.1] - 2026-10-27

Tagged validation candidate; not published as a GitHub release. Its local build/package passed, while tag CI stopped because shallow checkout omitted the annotation. Candidate2 records the CI correction; the original tag and bytes are retained.

First numbered pre-alpha baseline. Earlier technical previews used descriptive/hash tags; this entry records the current baseline rather than assigning invented versions to those previews.

**Save compatibility:** This release batch does not change the existing save format (schema4/revision16). Pre-alpha releases have no ongoing backward-compatibility guarantee; future releases may require a new game, stated explicitly in their notes. Historical-save migrations/Ink archives are no longer a default development obligation.

### Added

- The current Godot/Ink slice-of-life baseline: shared time and needs, home/kiosk arrangement, shopping/equipment/recipes/hygiene, accounts and suppliers, knowledge/relationships/journal, and offline Arabic/English.
- Quiet independent visitor life, observed peer meetings and optional participation in autonomous Ink conversations.
- Canonical project version, versioned build provenance, a reusable release packager and release consistency checks in CI.
- Contributor and release policy separating project versions, Godot versions and save-format identifiers.

### Fixed

- The baseline includes the reviewed Web save acknowledgment fix: confirmation of actual stored bytes, pending/error/retry feedback, queued saves and a pending-navigation warning.

### Changed

- Release notes become curated changelog entries; commit hashes remain provenance and cache identifiers.
- Future pre-alpha save compatibility is optional, while integrity checks and explicit reset requirements remain important.

### Known limitations

- Pre-alpha placeholder presentation/content/balance and bounded acceptance coverage.
- General narrow-passage coordination is pending; current group scenes use one player choice window, and candidate search is capped internally.
- The Web acknowledgment adapter pins Godot4.7.2's backend and requires revalidation on engine upgrades. Browser/OS termination or overriding its leave warning cannot guarantee save completion.

## Legacy previews

Historical notes, descriptive tags and immutable downloads remain in the [archive index](https://github.com/MohamedXIV/kiosk-on-the-nile/tree/artifacts). They are not retroactively renamed or assigned SemVer numbers.

[Unreleased]: https://github.com/MohamedXIV/kiosk-on-the-nile/compare/v0.1.0-prealpha.2...HEAD
[0.1.0-prealpha.2]: https://github.com/MohamedXIV/kiosk-on-the-nile/releases/tag/v0.1.0-prealpha.2
[0.1.0-prealpha.1]: https://github.com/MohamedXIV/kiosk-on-the-nile/tree/v0.1.0-prealpha.1
