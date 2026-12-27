extends RefCounted
## Tests positive-only Cozy Mastery ("نَفَس حلو") bonuses, zero penalty on normal actions,
## backward compatibility with options dicts, and all 8 cooking station art surfaces.

func run(check, tree: SceneTree) -> void:
	check.case("cozy_mastery_is_positive_only_and_capped")
	var job := {"recipe_id": "kebda"}
	check.equal(CozyMastery.bonus(job), 0.0)
	check.is_true(not CozyMastery.achieved(job))
	# Missed sweet-spots NEVER penalize or throw errors
	CozyMastery.record(job, false)
	CozyMastery.record(job, false)
	check.equal(CozyMastery.bonus(job), 0.0)
	check.is_true(not CozyMastery.achieved(job))
	# One hit grants bonus; 2 hits achieves mastery for multi-step recipes
	CozyMastery.record(job, true)
	check.equal(CozyMastery.bonus(job), 4.0)
	check.is_true(not CozyMastery.achieved(job))
	CozyMastery.record(job, true)
	check.equal(CozyMastery.bonus(job), 8.0)
	check.is_true(CozyMastery.achieved(job))
	# Capped at MAX_BONUS (12.0)
	CozyMastery.record(job, true)
	CozyMastery.record(job, true)
	check.equal(CozyMastery.bonus(job), CozyMastery.MAX_BONUS)
	# Short recipe (tea) achieves mastery on 1 sweet-spot hit
	var tea_job := {"recipe_id": "tea"}
	CozyMastery.record(tea_job, true)
	check.is_true(CozyMastery.achieved(tea_job))
	check.is_true(CozyMastery.valid_saved(tea_job.craft_mastery))
	check.is_true(CozyMastery.valid_saved(null))

	check.case("all_8_cooking_station_art_surfaces_extend_feedback_surface")
	var scripts := [
		"res://game/ui/tea_workspace_art.gd",
		"res://game/ui/chopping_board.gd",
		"res://game/ui/pan_workspace_art.gd",
		"res://game/ui/serving_workspace_art.gd",
		"res://game/ui/pot_workspace_art.gd",
		"res://game/ui/fryer_workspace_art.gd",
		"res://game/ui/oven_workspace_art.gd",
		"res://game/ui/shawarma_workspace_art.gd",
	]
	for path in scripts:
		var scr: GDScript = load(path)
		check.is_true(scr != null)
		var inst: Node = scr.new()
		check.is_true(inst is CookingFeedbackSurface)
		inst.free()

	check.case("recipe_workflow_accepts_optional_sweet_spot_without_breaking_contracts")
	var store := ContentStore.new()
	check.is_true(store.load_directory("res://content").ok)
	var locale := LocaleService.new()
	check.is_true(locale.configure(store.bundle()).ok)
	var session := GameSession.new()
	tree.root.add_child(session)
	check.is_true(session.configure(SessionConfig.new(store.bundle(), store.fingerprint, store.source_root)).ok)
	session.location_id = &"kiosk"
	session.player_ground = session.spaces.ground(&"tea")
	var started := session.workflow.start(&"tea", &"kiosk", PackedStringArray(["tea"]), false, {}, {"tea": 4, "sugar": 8})
	check.is_true(started.ok)
	if started.ok:
		var job_id := StringName(started.details.job_id)
		var progress_before := session.workflow.progress_view(job_id)
		check.is_true(progress_before.has("mastery"))
		check.is_true(progress_before.has("mastery_achieved"))
	session.free()
	store.free()
	await tree.process_frame
