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
