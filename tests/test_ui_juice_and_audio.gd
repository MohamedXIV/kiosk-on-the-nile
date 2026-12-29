extends RefCounted

func run(check, tree) -> void:
	var store := ContentStore.new()
	check.is_true(store.load_directory("res://content").ok)
	var locale := LocaleService.new()
	check.is_true(locale.configure(store.bundle()).ok)
	var text := UiText.new(store.section("ui"))

	# 1. Polyphonic Soundscape pool allows concurrent stir + mastery without cutting off active voice
	check.case("soundscape_polyphonic_pool_concurrent_stir_and_mastery")
	var sound := Soundscape.new()
	tree.root.add_child(sound)
	sound.configure(store.section("atmosphere"))
	check.equal(sound._sfx_pool.size(), Soundscape.POOL_SIZE)
	sound.play_cooking_feedback("stir")
	var stir_stream: AudioStream = sound._cooking_cues.get("stir")
	var mastery_stream: AudioStream = sound._cooking_cues.get("mastery")
	check.is_true(stir_stream != null and mastery_stream != null)
	check.equal(sound._cooking_player.stream, stir_stream)
	sound.play_cooking_feedback("mastery")
	# Active stir voice is preserved while mastery is queued with bloom delay
	check.equal(sound._cooking_player.stream, stir_stream)
	check.equal(sound._delayed_queue.size(), 1)
	sound._process(Soundscape.MASTERY_BLOOM_DELAY + 0.02)
	check.is_true(sound._delayed_queue.is_empty())
	check.equal(sound._cooking_player.stream, stir_stream)
	var mastery_voice_found := false
	for voice in sound._sfx_pool:
		if voice.stream == mastery_stream:
			mastery_voice_found = true
			break
	check.is_true(mastery_voice_found)
	Soundscape.play_ui(&"ui_tap_wood")
	Soundscape.play_voice_blip("amgad")
	sound.queue_free()
	await tree.process_frame

	# 2. UiJuice honors reduced_motion and headless mode cleanly without hanging tweens
	check.case("ui_juice_reduced_motion_and_headless_safe")
	check.is_true(UiJuice.is_reduced_motion())
	var host := Control.new()
	host.size = Vector2(640, 360)
	tree.root.add_child(host)
	var scrim := ColorRect.new()
	host.add_child(scrim)
	var panel := PanelContainer.new()
	host.add_child(panel)
	var btn := UiText.button("Tap", func(): pass)
	panel.add_child(btn)
	var money_lbl := UiText.label("0")
	panel.add_child(money_lbl)
	UiJuice.attach_button(btn, &"primary")
	UiJuice.open_modal(panel, scrim, &"wood")
	check.is_true(panel.visible)
	check.equal(panel.modulate.a, 1.0)
	UiJuice.animate_tab_content(panel, 1)
	UiJuice.animate_money(money_lbl, 0, 2500, func(v: int) -> String: return str(v))
	check.equal(money_lbl.text, "2500")
	UiJuice.pulse_ready_badge(panel)
	UiJuice.pulse_denied(btn)
	UiJuice.stamp_receipt(panel, "PAID", &"nile")
	var speech_lbl := UiText.label("")
	panel.add_child(speech_lbl)
	var finished_flag := [false]
	UiJuice.typewrite(speech_lbl, "أهلاً بك ع النيل", "amgad", func(): finished_flag[0] = true)
	check.equal(speech_lbl.text, "أهلاً بك ع النيل")
	check.equal(speech_lbl.visible_characters, -1)
	check.is_true(finished_flag[0])
	UiJuice.close_modal(panel, scrim)
	check.is_true(not panel.visible)
	check.is_true(not scrim.visible)
	host.queue_free()
	await tree.process_frame

	# 3. UserSettings persists reduced_motion, haptics_enabled, dialogue_blips, and font switching
	check.case("user_settings_persists_tactile_toggles_and_fonts")
	var prev_settings := UserSettings.current
	var prev_font := CozyTheme.font_family()
	var cfg_path := "user://test_ui_juice_settings.cfg"
	if FileAccess.file_exists(cfg_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(cfg_path))
	var settings := UserSettings.new(cfg_path)
	settings.load_settings()
	check.equal(settings.font_family, "readex")
	settings.set_font_family("cairo")
	check.equal(CozyTheme.font_family(), "cairo")
	settings.set_font_family("noto")
	check.equal(CozyTheme.font_family(), "noto")
	settings.set_font_family("readex")
	check.equal(CozyTheme.font_family(), "readex")
	settings.set_reduced_motion(true)
	settings.set_haptics_enabled(false)
	settings.set_dialogue_blips(false)
	var reloaded := UserSettings.new(cfg_path)
	reloaded.load_settings()
	check.is_true(reloaded.reduced_motion)
	check.is_true(not reloaded.haptics_enabled)
	check.is_true(not reloaded.dialogue_blips)
	check.equal(reloaded.font_family, "readex")
	if FileAccess.file_exists(cfg_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(cfg_path))
	UserSettings.current = prev_settings
	CozyTheme.set_font_family(prev_font)

	# 4. SleepPanel / NotebookView.daily_recap() computes accurate read-only totals
	check.case("sleep_panel_and_daily_recap_read_only_totals")
	var session := GameSession.new()
	tree.root.add_child(session)
	check.is_true(session.configure(SessionConfig.new(store.bundle(), store.fingerprint, store.source_root)).ok)
	session.start_new()
	session.running = false
	var wallet_before := session.wallet.balance
	var recap0 := NotebookView.daily_recap(session)
	check.is_true(bool(recap0.available))
	check.equal(int(recap0.day), 1)
	check.equal(int(recap0.orders_served), 0)
	check.equal(int(recap0.sales_minor), 0)
	check.equal(int(recap0.expenses_minor), 0)
	check.equal(int(recap0.net_minor), 0)
	var sleep_vp := SubViewport.new()
	sleep_vp.size = Vector2i(1280, 720)
	tree.root.add_child(sleep_vp)
	var sleep_panel := SleepPanel.new()
	sleep_vp.add_child(sleep_panel)
	sleep_panel.configure(text, session)
	sleep_panel.present(session.routine, session)
	for _i in range(4):
		await tree.process_frame
	check.is_true(sleep_panel.visible)
	check.is_true(sleep_panel.size.y < 520.0)
	check.equal(session.wallet.balance, wallet_before)
	sleep_vp.queue_free()
	await tree.process_frame

	# 5. DialoguePanel dual-speaker stage & portrait fallback within <= 25% viewport budget
	check.case("dialogue_panel_dual_speaker_stage_and_portrait_fallback")
	check.is_true(NotebookView.portrait_texture("nonexistent_actor_xyz_test") == null)
	session.location_id = &"kiosk"
	var visit := session.visitors.spawn(&"amgad")
	check.is_true(visit != null)
	if visit != null:
		visit.phase = &"staying"
		visit.pose.ground = session.player_ground
		visit.destination = visit.pose.ground
		var opened := await session.personal.open_for(visit.id)
		check.is_true(opened.ok)
		var dlg_vp := SubViewport.new()
		dlg_vp.size = Vector2i(1280, 720)
		tree.root.add_child(dlg_vp)
		var dlg := DialoguePanel.new()
		dlg_vp.add_child(dlg)
		dlg.configure(text)
		dlg.present_personal(session.personal.view(), session.narrative)
		for _i in range(6):
			await tree.process_frame
		check.is_true(dlg.visible)
		var ratio := SheetControls.gameplay_area_ratio(dlg.get_global_rect(), Vector2(dlg_vp.size))
		check.is_true(ratio <= SheetControls.GAMEPLAY_AREA_LIMIT)
		dlg_vp.queue_free()
		await tree.process_frame
		session.personal.leave()
		for cid in session.narrative.sessions.keys():
			session.narrative.cancel(StringName(cid))
		await tree.process_frame
		for player in session.ink_players.get_children():
			player.destroy()
			player.queue_free()
	session.queue_free()
	store.free()
	for _i in range(3):
		await tree.process_frame
