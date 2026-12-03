# #51 — real quantities: initial engineering checkpoint (2026-12-03)

Status: foundation only, not an implemented or released product feature. Base: merge commit 3a27b04c69ad91468704d863f89ee182aa2f9f2c (market #50 closed). Issue #51 remains open. No changes to active catalog, save format or player-facing text yet.

## Exact-source audit

Read AGENTS.md, GAME_VISION, RELEASING, the market/object-commerce architecture, market checkpoint, and exact-base ItemStore, IngredientLots, InventoryService, RecipeWorkflow, ShopService, CommerceContentValidation, ItemContentValidation, items/shops content, and MenuService signatures.

- ItemStore quantity is already integer, and its candidate/commit and reservation architecture is suitable. However, container capacity sums raw quantities, even for mixed dimensions. Do not substitute grams for old units without decoupling storage capacity from material amount. Review hand/surface restrictions and transfers as well as bag, dry and cold containers.
- ShopService quote quantity counts purchases; offer contents specify quantities actually granted and stock is decremented in those quantities. Preserve this distinction and receipt/atomic payment behavior; check combined demand and overflow bounds. Existing price provenance (cost_minor/cost_units) assumes sum of all offer contents is meaningful; for mixed dimensions use explicit cost allocation rather than summing grams and pieces.
- IngredientLots matches by family, freezes grade/quality/source, and verifies receipt and consumption conservation. Require consistent dimension within a family when activating measured content. Existing quality weighting uses raw quantity, which cannot be mixed across mass, volume and count. Use explicit recipe-requirement weighting; do not let unit conversion alone change recipe quality.
- InventoryService.available and RecipeWorkflow reservation/evidence already consume the authored integer quantity. Review all legacy debit/restock, input/addition/portion and recipe paths and frozen definitions. Preserve per-lot identity. Audit starter quantities, supplier terms/delivery and MenuService serving inputs before cutover.
- SaveCodec and supplier implementations have not yet been fully inspected. No migration implemented. Proposed pre-alpha policy: increment save revision at the coordinated semantic cutover and explicitly reject old abstract-quantity saves with a new-game requirement, preserving primary and backup bytes; never treat an old unit as 1 gram. Confirm actual loader behavior and regression-test it before activation. If a concrete migration requirement emerges, define an explicit old-to-new mapping instead.
- The canonical smallest quantities are grams, milliliters and count. Separate net quantity from offer/package count. No floats for canonical quantities; exact integer JSON numbers are accepted. Generic ingredients and branded grades remain compatible with the relevant family; brand is not synonymous with quality.
- No brand names chosen or trademark checks performed. All numerical examples in the standalone test are illustrative, not balancing decisions.

## Implemented first foundation

MaterialQuantity provides bounded integer validation, overflow-safe package multiplication, and exact g/kg/ml/L/count display parts for later localized UI. It is deliberately not yet connected to active content: the next coordinated implementation must wire the authoritative owners, update content/recipes and test save boundaries before exposing changed semantics.

Standalone test in tests/test_material_quantity_contract.gd executed under Godot 4.7.2 (ed1daf0bf) in a minimal local project: 31 assertions, zero failures. This verifies the helper, not actual stock transactions or recipe consumption. Run with godot --headless --path . --script tests/test_material_quantity_contract.gd. Full source checkout unavailable in this turn (container GitHub DNS failure); exact source reads via GitHub connector worked. Full suite and actual game UI not run. Integrate tests into the existing runner during the coordinated cutover.

## Remaining gates

1. Audit remaining source paths (supplier, save, content and UI). Decide capacity accounting and quality weighting and test actual owners.
2. Author provisional physical quantities across all starter/merchant/supplier/recipe/menu data. Preserve economy deliberately; choose and check short fictional brands before adoption.
3. Implement consistent validation, provenance, reservation and localized offer/stock display. Coordinate save revision and unsupported-save handling.
4. Run integrated commerce, recipes, supplier, save and full functional tests, plus bilingual native UI. Review exact branch head before PR/merge. Do not close #51 or make a release from this isolated checkpoint.

## Storage contract checkpoint
Provisional design: measured ingredient definitions may opt in using measurement = {dimension, storage_amount}, where storage_amount is the canonical quantity occupying one abstract capacity slot. Per-lot space is rounded up independently, and fit_amount bounds partial transfers without equating grams, ml and pieces. Legacy definitions without measurement keep their original behavior. This is a capacity budget, not literal cubic volume. Do not activate until ItemStore, unpack, supplier fit checks and inventory capacity presentation all use this same rule. Recipe quality weighting and actual content conversion remain pending.

Corrected test_material_quantity_contract.gd to the repository runner's RefCounted/run(check, tree) contract; the original standalone SceneTree test would be discovered incorrectly by tests/run.gd. Reproduced the tracked runner and Check helper in a minimal local Godot 4.7.2 project. 3 cases / 54 assertions / zero failures. Not a full game checkout or full-suite pass.

## Integrated storage and quality checkpoint
Recovered a full exact Git source archive from the temporary diagnostic transfer PR #61, and verified its complete tree SHA against commit 276bcae. Synchronized the three changed files to 9f327d3 and verified the complete tree again (1362c05165f92957cd1aeb82d6452b3070212bea). The baseline local Godot 4.7.2 run passed 74 cases / 1,399 assertions.

ItemStore now owns capacity accounting and partial-fit calculation for measured definitions; purchase-bag unpack, supplier fit checks, and inventory UI share the same capacity rule. Definition validation rejects invalid measurement metadata and inconsistent family dimensions. Measured recipe requirements must author a positive quality_weight; quality is weighted across requirements rather than letting grams or milliliters dominate, while split lots contribute proportionally to their consumed amounts. Legacy unmeasured content retains existing capacity and quality behavior.

The new integrated test uses a synthetic measured tea catalog, not a production balance change. Real ShopService purchase grants 200 g for two 100 g packs, preserves receipt cost and lot provenance, and partially unpacks 100 g into the last free storage slot. Three actual cooking workflow cups reserve and consume 12 g, leaving 88 g in that lot and 100 g in the bag. SaveCodec restores the remainder and IngredientLots checks conservation. Invalid family dimensions, absent quality weights, full supplier destination and unit-scale-independent quality are tested. The targeted suite passes 4 cases / 53 assertions, the complete functional suite passes 78 cases / 1,452 assertions / zero failures, actual Main startup and market smoke pass, and native inventory captures at 1280x720 pass in English and Egyptian Arabic. Full-suite shutdown reported 523 ObjectDB instances and 22 resources; native startup reported 48/22. The existing diagnostic-aware wrapper still flags these shutdown diagnostics; no leak-free claim. No browser/touch/performance qualification.

Remaining #51: production quantity and offer content cutover, actual supplier package contract/grant/receipt conversions, localized physical quantity formatting, provisional brands and balancing, and coordinated save revision decision. No active production content, save revision or version changes yet; do not merge or close #51 on this checkpoint. Temporary source transfer is tooling only, not for merge.

## Production cutover — #51

All authored raw materials now have explicit gram, millilitre or count dimensions. Package contents and storage load are separate concepts. Existing material IDs remain stable; intermediate prepared filling is still a discrete portion. Shop quantities are canonical stock; supplier quantities are package counts with frozen net amounts and prices. Receipt grants identify their exact offer, including overlapping sizes of the same ingredient and explicitly cost-allocated mixed bundles. Legacy saves are rejected before any reinterpretation (schema4/revision23); no old-save migration or file deletion is introduced.

Provisional balance: tea 4 g/cup; sugar none/regular/extra = 0/8/12 g, using the existing sugar choice. Branded tea 100/250 g; loose tea 250 g; sugar 1 kg; oil and milk 500 ml; meat 500 g; eggs 6; bread 5. Sivelo and Orveta are provisional names, not trademark-cleared. Coffee and milk are purchasable pantry products, not new recipes. Prices and doses need human balance review; no historical price accuracy is asserted. Water inventory and persistent cookware are deferred to a separate design decision. #52 was not started.

Local Godot 4.7.2 evidence: focused production suite 5 cases / 100 assertions / 0 failures (shared stock, exact offer receipt, retry, supplier package/credit, restore, incompatible revision, sugar variants); real Main startup/market smoke passed at 844x390, 640x540 and 1280x720. Version and 380 stable Ink localization references validated. Existing shutdown resource diagnostics remain; no device/browser qualification or release is claimed.
