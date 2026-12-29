class_name UiJuice
extends RefCounted
## Centralized cozy tactile animation, typewriter, and UI feedback library.
## Short-circuits cleanly in headless mode and when UserSettings.reduced_motion is enabled.
## Never modifies custom_minimum_size or hitboxes so layout tests remain deterministic.

const SCRIM_TARGET_ALPHA := 0.48
const TYPEWRITE_CHARS_PER_SEC := 48.0

const INK_COLOR := Color("#201B0C")
const MINT_COLOR := Color("#5BB381")
const TERRACOTTA_COLOR := Color("#A7391D")
const NILE_COLOR := Color("#1F6E78")
const AMBER_INK_COLOR := Color("#C77B1E")


static func is_reduced_motion() -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	if UserSettings.current != null:
		var reduced: Variant = UserSettings.current.get("reduced_motion")
		if reduced != null and bool(reduced):
			return true
	return false


static func _skip_anim(control: Control = null) -> bool:
	if is_reduced_motion():
		return true
	if control != null and (not is_instance_valid(control) or not control.is_inside_tree()):
		return true
	return false


static func _kill_tween(node: Node, meta_key: StringName) -> void:
	if not is_instance_valid(node) or not node.has_meta(meta_key):
		return
	var tw: Variant = node.get_meta(meta_key)
	if tw is Tween and is_instance_valid(tw):
		(tw as Tween).kill()
	node.remove_meta(meta_key)


static func _play_ui(kind: StringName, pitch_scale: float = 1.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var ss: Object = Soundscape
	if ss.has_method("play_ui"):
		ss.call("play_ui", kind, pitch_scale)


static func _play_voice_blip(speaker_id: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var ss: Object = Soundscape
	if ss.has_method("play_voice_blip"):
		ss.call("play_voice_blip", speaker_id)


static func attach_button(btn: BaseButton, tone: StringName = &"default") -> void:
	if not is_instance_valid(btn):
		return
	btn.set_meta(&"_ui_juice_tone", tone)
	if btn.get_meta(&"_ui_juice_attached", false):
		return
	btn.set_meta(&"_ui_juice_attached", true)

	var ref: WeakRef = weakref(btn)

	btn.button_down.connect(func() -> void:
		var b: BaseButton = ref.get_ref() as BaseButton
		if not is_instance_valid(b) or b.disabled:
			return
		if _skip_anim(b):
			return
		b.pivot_offset = b.size * 0.5
		_kill_tween(b, &"_ui_juice_scale_tw")
		var tw := b.create_tween()
		tw.set_trans(Tween.TRANS_QUAD)
		tw.set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "scale", Vector2(0.965, 0.965), 0.09)
		b.set_meta(&"_ui_juice_scale_tw", tw)
	)

	btn.button_up.connect(func() -> void:
		var b: BaseButton = ref.get_ref() as BaseButton
		if not is_instance_valid(b):
			return
		_kill_tween(b, &"_ui_juice_scale_tw")
		if _skip_anim(b):
			b.scale = Vector2.ONE
			return
		b.pivot_offset = b.size * 0.5
		var tw := b.create_tween()
		tw.set_trans(Tween.TRANS_BACK)
		tw.set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "scale", Vector2.ONE, 0.11)
		b.set_meta(&"_ui_juice_scale_tw", tw)
	)

	btn.mouse_entered.connect(func() -> void:
		var b: BaseButton = ref.get_ref() as BaseButton
		if not is_instance_valid(b) or b.disabled or OS.has_feature("mobile"):
			return
		if _skip_anim(b):
			return
		_kill_tween(b, &"_ui_juice_hover_tw")
		var target := Color(1.05, 1.05, 1.05, b.modulate.a)
		var tw := b.create_tween()
		tw.set_trans(Tween.TRANS_QUAD)
		tw.set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "modulate", target, 0.09)
		b.set_meta(&"_ui_juice_hover_tw", tw)
	)

	btn.mouse_exited.connect(func() -> void:
		var b: BaseButton = ref.get_ref() as BaseButton
		if not is_instance_valid(b) or OS.has_feature("mobile"):
			return
		_kill_tween(b, &"_ui_juice_hover_tw")
		var target := Color(1.0, 1.0, 1.0, b.modulate.a)
		if _skip_anim(b):
			b.modulate = target
			return
		var tw := b.create_tween()
		tw.set_trans(Tween.TRANS_QUAD)
		tw.set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "modulate", target, 0.09)
		b.set_meta(&"_ui_juice_hover_tw", tw)
	)

	btn.pressed.connect(func() -> void:
		var b: BaseButton = ref.get_ref() as BaseButton
		if not is_instance_valid(b):
			return
		var cur_tone: StringName = b.get_meta(&"_ui_juice_tone", &"default")
		var cue: StringName = &"ui_confirm" if cur_tone == &"primary" else (&"ui_denied" if cur_tone == &"danger" else &"ui_tap_wood")
		_play_ui(cue)
		if cur_tone == &"primary":
			Haptics.medium()
		elif cur_tone == &"danger":
			Haptics.denied()
		else:
			Haptics.light()
	)


static func pulse_denied(control: Control) -> void:
	_play_ui(&"ui_denied")
	Haptics.denied()
	if not is_instance_valid(control) or _skip_anim(control):
		return
	var base_x: float = float(control.get_meta(&"_ui_juice_base_x", control.position.x))
	control.set_meta(&"_ui_juice_base_x", base_x)
	_kill_tween(control, &"_ui_juice_wiggle_tw")
	var ref: WeakRef = weakref(control)
	var tw := control.create_tween()
	tw.set_trans(Tween.TRANS_SINE)
	tw.set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(control, "position:x", base_x - 4.0, 0.045)
	tw.tween_property(control, "position:x", base_x + 4.0, 0.045)
	tw.tween_property(control, "position:x", base_x - 2.0, 0.045)
	tw.tween_property(control, "position:x", base_x, 0.045)
	tw.tween_callback(func() -> void:
		var c: Control = ref.get_ref() as Control
		if is_instance_valid(c):
			c.position.x = base_x
			if c.has_meta(&"_ui_juice_base_x"):
				c.remove_meta(&"_ui_juice_base_x")
			if c.has_meta(&"_ui_juice_wiggle_tw"):
				c.remove_meta(&"_ui_juice_wiggle_tw")
	)
	control.set_meta(&"_ui_juice_wiggle_tw", tw)


static func open_modal(panel: Control, scrim: ColorRect = null, material: StringName = &"wood") -> void:
	var cue: StringName = &"page_turn" if material == &"paper" else (&"bag_open" if material == &"bag" else &"panel_wood_open")
	_play_ui(cue)

	if is_instance_valid(scrim):
		_kill_tween(scrim, &"_ui_juice_modal_tw")
		scrim.visible = true
		scrim.mouse_filter = Control.MOUSE_FILTER_STOP
		if _skip_anim(scrim):
			scrim.color.a = SCRIM_TARGET_ALPHA
		else:
			scrim.color.a = 0.0
			var stw := scrim.create_tween()
			stw.set_trans(Tween.TRANS_CUBIC)
			stw.set_ease(Tween.EASE_OUT)
			stw.tween_property(scrim, "color:a", SCRIM_TARGET_ALPHA, 0.18)
			scrim.set_meta(&"_ui_juice_modal_tw", stw)

	if not is_instance_valid(panel):
		return
	if not panel.visible:
		panel.visible = true
	_kill_tween(panel, &"_ui_juice_modal_tw")
	if _skip_anim(panel):
		panel.scale = Vector2.ONE
		panel.modulate.a = 1.0
		return

	var extent := panel.size if (panel.size.x > 1.0 and panel.size.y > 1.0) else panel.get_combined_minimum_size()
	panel.pivot_offset = Vector2(extent.x * 0.5, extent.y * 0.65)
	panel.scale = Vector2(0.95, 0.95)
	panel.modulate.a = 0.0

	var duration := 0.24 if material == &"bag" else 0.20
	var ref: WeakRef = weakref(panel)
	var tw := panel.create_tween()
	tw.set_parallel(true)
	tw.tween_property(panel, "scale", Vector2.ONE, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "modulate:a", 1.0, minf(duration, 0.18)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func() -> void:
		var p: Control = ref.get_ref() as Control
		if is_instance_valid(p):
			p.scale = Vector2.ONE
			p.modulate.a = 1.0
			if p.has_meta(&"_ui_juice_modal_tw"):
				p.remove_meta(&"_ui_juice_modal_tw")
	)
	panel.set_meta(&"_ui_juice_modal_tw", tw)


static func close_modal(panel: Control, scrim: ColorRect = null) -> void:
	_play_ui(&"panel_close")
	if is_instance_valid(panel):
		_kill_tween(panel, &"_ui_juice_modal_tw")
		panel.scale = Vector2.ONE
		panel.modulate.a = 1.0
		if panel.visible:
			panel.visible = false
	if is_instance_valid(scrim):
		_kill_tween(scrim, &"_ui_juice_modal_tw")
		scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _skip_anim(scrim) or not scrim.visible:
			scrim.color.a = 0.0
			scrim.visible = false
		else:
			var sref: WeakRef = weakref(scrim)
			var stw := scrim.create_tween()
			stw.set_trans(Tween.TRANS_QUAD)
			stw.set_ease(Tween.EASE_OUT)
			stw.tween_property(scrim, "color:a", 0.0, 0.12)
			stw.tween_callback(func() -> void:
				var s: ColorRect = sref.get_ref() as ColorRect
				if is_instance_valid(s):
					s.color.a = 0.0
					s.visible = false
					if s.has_meta(&"_ui_juice_modal_tw"):
						s.remove_meta(&"_ui_juice_modal_tw")
			)
			scrim.set_meta(&"_ui_juice_modal_tw", stw)


static func animate_tab_content(control: Control, direction: int = 1) -> void:
	_play_ui(&"ui_tab_paper")
	if not is_instance_valid(control):
		return
	var base_x: float = float(control.get_meta(&"_ui_juice_tab_base_x", control.position.x))
	_kill_tween(control, &"_ui_juice_tab_tw")
	if _skip_anim(control):
		control.modulate.a = 1.0
		control.position.x = base_x
		if control.has_meta(&"_ui_juice_tab_base_x"):
			control.remove_meta(&"_ui_juice_tab_base_x")
		return

	var in_container := control.get_parent() is Container
	if in_container:
		control.modulate.a = 0.0
		var ref_c: WeakRef = weakref(control)
		var tw_c := control.create_tween()
		tw_c.set_trans(Tween.TRANS_CUBIC)
		tw_c.set_ease(Tween.EASE_OUT)
		tw_c.tween_property(control, "modulate:a", 1.0, 0.14)
		tw_c.tween_callback(func() -> void:
			var c: Control = ref_c.get_ref() as Control
			if is_instance_valid(c):
				c.modulate.a = 1.0
				if c.has_meta(&"_ui_juice_tab_tw"):
					c.remove_meta(&"_ui_juice_tab_tw")
		)
		control.set_meta(&"_ui_juice_tab_tw", tw_c)
		return

	control.set_meta(&"_ui_juice_tab_base_x", base_x)
	var dir_sign := -1.0 if direction < 0 else 1.0
	if control.is_layout_rtl():
		dir_sign = -dir_sign
	control.modulate.a = 0.0
	control.position.x = base_x + 12.0 * dir_sign

	var ref: WeakRef = weakref(control)
	var tw := control.create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(control, "modulate:a", 1.0, 0.15)
	tw.tween_property(control, "position:x", base_x, 0.15)
	tw.chain().tween_callback(func() -> void:
		var c: Control = ref.get_ref() as Control
		if is_instance_valid(c):
			c.modulate.a = 1.0
			c.position.x = base_x
			if c.has_meta(&"_ui_juice_tab_base_x"):
				c.remove_meta(&"_ui_juice_tab_base_x")
			if c.has_meta(&"_ui_juice_tab_tw"):
				c.remove_meta(&"_ui_juice_tab_tw")
	)
	control.set_meta(&"_ui_juice_tab_tw", tw)


static func animate_money(label: Label, from_val: float, to_val: float, formatter: Callable) -> void:
	if not is_instance_valid(label):
		return
	_kill_tween(label, &"_ui_juice_money_tw")
	var format_text := func(v: float) -> String:
		return str(formatter.call(v)) if formatter.is_valid() else ("%.2f" % v)
	if _skip_anim(label) or is_equal_approx(from_val, to_val):
		label.text = format_text.call(to_val)
		return

	var ref: WeakRef = weakref(label)
	var tw := label.create_tween()
	tw.set_trans(Tween.TRANS_CUBIC)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void:
		var l: Label = ref.get_ref() as Label
		if is_instance_valid(l):
			l.text = format_text.call(v)
	, from_val, to_val, 0.35)
	tw.tween_callback(func() -> void:
		var l: Label = ref.get_ref() as Label
		if is_instance_valid(l):
			l.text = format_text.call(to_val)
			if l.has_meta(&"_ui_juice_money_tw"):
				l.remove_meta(&"_ui_juice_money_tw")
	)
	label.set_meta(&"_ui_juice_money_tw", tw)


static func spawn_delta_pill(anchor: Control, text: String, is_positive: bool = true) -> void:
	if not is_instance_valid(anchor) or text.is_empty() or _skip_anim(anchor):
		return
	var pill := PanelContainer.new()
	pill.name = "UiJuiceDeltaPill"
	pill.top_level = true
	pill.z_index = 90
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var style := StyleBoxFlat.new()
	style.bg_color = MINT_COLOR if is_positive else TERRACOTTA_COLOR
	style.border_color = INK_COLOR
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 3
	style.set_corner_radius_all(10)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	pill.add_theme_stylebox_override("panel", style)

	var lbl := Label.new()
	lbl.text = text
	lbl.text_direction = Control.TEXT_DIRECTION_AUTO
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_color_override("font_color", INK_COLOR if is_positive else Color.WHITE)
	lbl.add_theme_font_size_override("font_size", 13)
	pill.add_child(lbl)
	anchor.add_child(pill)

	var pill_size := pill.get_combined_minimum_size()
	pill.size = pill_size
	pill.pivot_offset = pill_size * 0.5
	var rect := anchor.get_global_rect()
	var start_pos := Vector2(
		rect.position.x + (rect.size.x - pill_size.x) * 0.5,
		rect.position.y + (0.0 if is_positive else rect.size.y * 0.5)
	)
	pill.position = start_pos
	pill.scale = Vector2(0.85, 0.85)
	pill.modulate.a = 0.0

	var end_y := start_pos.y + (-22.0 if is_positive else 22.0)
	var pref: WeakRef = weakref(pill)
	var tw := pill.create_tween()
	tw.set_parallel(true)
	tw.tween_property(pill, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(pill, "modulate:a", 1.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(pill, "position:y", end_y, 0.90).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(pill, "modulate:a", 0.0, 0.45).set_delay(0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func() -> void:
		var p: Node = pref.get_ref() as Node
		if is_instance_valid(p):
			p.queue_free()
	)


static func stamp_receipt(parent: Control, text: String, tone: StringName = &"paid") -> void:
	var cue: StringName = &"hospitality_warm" if (tone == &"gift" or tone == &"hospitality") else &"receipt_stamp"
	_play_ui(cue)
	Haptics.stamp()
	if not is_instance_valid(parent) or text.is_empty() or _skip_anim(parent):
		return

	var ink := NILE_COLOR
	if tone == &"gift" or tone == &"hospitality":
		ink = AMBER_INK_COLOR
	elif tone == &"denied" or tone == &"void":
		ink = TERRACOTTA_COLOR

	var stamp := PanelContainer.new()
	stamp.name = "UiJuiceReceiptStamp"
	stamp.top_level = true
	stamp.z_index = 95
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var style := StyleBoxFlat.new()
	style.bg_color = Color(ink.r, ink.g, ink.b, 0.14)
	style.border_color = ink
	style.set_border_width_all(3)
	style.set_corner_radius_all(6)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	stamp.add_theme_stylebox_override("panel", style)

	var lbl := Label.new()
	lbl.text = text
	lbl.text_direction = Control.TEXT_DIRECTION_AUTO
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_color_override("font_color", ink)
	lbl.add_theme_font_size_override("font_size", 16)
	stamp.add_child(lbl)
	parent.add_child(stamp)

	var stamp_size := stamp.get_combined_minimum_size()
	stamp.size = stamp_size
	stamp.pivot_offset = stamp_size * 0.5
	var rect := parent.get_global_rect()
	stamp.position = rect.position + (rect.size - stamp_size) * 0.5
	stamp.rotation_degrees = -6.0
	stamp.scale = Vector2(1.45, 1.45)
	stamp.modulate.a = 0.0

	var sref: WeakRef = weakref(stamp)
	var tw := stamp.create_tween()
	tw.set_parallel(true)
	tw.tween_property(stamp, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(stamp, "modulate:a", 0.95, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(0.75)
	tw.tween_property(stamp, "modulate:a", 0.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		var s: Node = sref.get_ref() as Node
		if is_instance_valid(s):
			s.queue_free()
	)


static func pulse_ready_badge(control: Control) -> void:
	if not is_instance_valid(control) or _skip_anim(control):
		return
	if control.has_meta(&"_ui_juice_ready_tw"):
		var existing: Variant = control.get_meta(&"_ui_juice_ready_tw")
		if existing is Tween and is_instance_valid(existing) and (existing as Tween).is_running():
			return
		control.remove_meta(&"_ui_juice_ready_tw")

	var tw := control.create_tween()
	tw.set_loops()
	tw.set_trans(Tween.TRANS_SINE)
	tw.set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(control, "self_modulate", Color(1.12, 1.05, 0.90, 1.0), 1.1)
	tw.tween_property(control, "self_modulate", Color.WHITE, 1.1)
	control.set_meta(&"_ui_juice_ready_tw", tw)


static func stop_ready_badge(control: Control) -> void:
	if not is_instance_valid(control):
		return
	_kill_tween(control, &"_ui_juice_ready_tw")
	control.self_modulate = Color.WHITE


static func pop_speaker(control: Control) -> void:
	if not is_instance_valid(control):
		return
	if _skip_anim(control):
		control.scale = Vector2.ONE
		return
	var base_y: float = float(control.get_meta(&"_ui_juice_speaker_base_y", control.position.y))
	control.set_meta(&"_ui_juice_speaker_base_y", base_y)
	_kill_tween(control, &"_ui_juice_speaker_tw")

	var extent := control.size if (control.size.x > 1.0 and control.size.y > 1.0) else control.get_combined_minimum_size()
	control.pivot_offset = Vector2(extent.x * 0.5, extent.y)
	control.scale = Vector2(0.97, 0.97)
	control.position.y = base_y

	var ref: WeakRef = weakref(control)
	var tw := control.create_tween()
	tw.set_parallel(true)
	tw.tween_property(control, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(control, "position:y", base_y - 6.0, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(control, "position:y", base_y, 0.09).set_delay(0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.chain().tween_callback(func() -> void:
		var c: Control = ref.get_ref() as Control
		if is_instance_valid(c):
			c.scale = Vector2.ONE
			c.position.y = base_y
			if c.has_meta(&"_ui_juice_speaker_base_y"):
				c.remove_meta(&"_ui_juice_speaker_base_y")
			if c.has_meta(&"_ui_juice_speaker_tw"):
				c.remove_meta(&"_ui_juice_speaker_tw")
	)
	control.set_meta(&"_ui_juice_speaker_tw", tw)


static func typewrite(label: Label, full_text: String, speaker_id: String = "", on_finished: Callable = Callable()) -> void:
	if not is_instance_valid(label):
		if on_finished.is_valid():
			on_finished.call()
		return

	_kill_tween(label, &"_ui_juice_type_tw")
	label.set_meta(&"_ui_juice_typing", false)
	if label.has_meta(&"_ui_juice_type_cb"):
		label.remove_meta(&"_ui_juice_type_cb")

	label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	label.text = full_text
	var total_chars := full_text.length()
	if total_chars == 0 or _skip_anim(label):
		label.visible_characters = -1
		if on_finished.is_valid():
			on_finished.call()
		return

	label.visible_characters = 0
	label.set_meta(&"_ui_juice_typing", true)
	label.set_meta(&"_ui_juice_type_cb", on_finished)

	var duration := maxf(0.05, float(total_chars) / TYPEWRITE_CHARS_PER_SEC)
	var state := {"last_idx": 0, "non_space": 0}
	var ref: WeakRef = weakref(label)

	var tw := label.create_tween()
	tw.tween_method(func(count: int) -> void:
		var l: Label = ref.get_ref() as Label
		if not is_instance_valid(l):
			return
		var clamped := clampi(count, 0, total_chars)
		l.visible_characters = clamped
		var prev_idx := int(state["last_idx"])
		if clamped > prev_idx:
			var should_blip := false
			for i in range(prev_idx, clamped):
				var code := full_text.unicode_at(i)
				if code > 32 and code != 0x00A0:
					state["non_space"] = int(state["non_space"]) + 1
					if int(state["non_space"]) % 3 == 1:
						should_blip = true
			if should_blip:
				_play_voice_blip(speaker_id)
			state["last_idx"] = clamped
	, 0, total_chars, duration)

	tw.tween_callback(func() -> void:
		var l: Label = ref.get_ref() as Label
		if not is_instance_valid(l):
			return
		var cb: Variant = l.get_meta(&"_ui_juice_type_cb", Callable())
		l.visible_characters = -1
		l.set_meta(&"_ui_juice_typing", false)
		if l.has_meta(&"_ui_juice_type_cb"):
			l.remove_meta(&"_ui_juice_type_cb")
		if l.has_meta(&"_ui_juice_type_tw"):
			l.remove_meta(&"_ui_juice_type_tw")
		if cb is Callable and (cb as Callable).is_valid():
			(cb as Callable).call()
	)
	label.set_meta(&"_ui_juice_type_tw", tw)


static func is_typing(label: Label) -> bool:
	if not is_instance_valid(label):
		return false
	if not bool(label.get_meta(&"_ui_juice_typing", false)):
		return false
	var tw: Variant = label.get_meta(&"_ui_juice_type_tw", null)
	if tw is Tween and is_instance_valid(tw) and (tw as Tween).is_running():
		return true
	label.set_meta(&"_ui_juice_typing", false)
	return false


static func skip_typewrite(label: Label) -> void:
	if not is_instance_valid(label):
		return
	var was_typing := bool(label.get_meta(&"_ui_juice_typing", false))
	var cb: Variant = label.get_meta(&"_ui_juice_type_cb", Callable())
	_kill_tween(label, &"_ui_juice_type_tw")
	label.visible_characters = -1
	label.set_meta(&"_ui_juice_typing", false)
	if label.has_meta(&"_ui_juice_type_cb"):
		label.remove_meta(&"_ui_juice_type_cb")
	if was_typing and cb is Callable and (cb as Callable).is_valid():
		(cb as Callable).call()
