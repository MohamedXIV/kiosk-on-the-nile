class_name DialoguePanel
extends PanelContainer
signal choice_selected(session_id: StringName, choice_id: StringName)
signal advance_requested
signal topic_selected(key: String)
signal group_advance_requested(session_id: StringName)
signal group_leave_requested(session_id: StringName)
signal leave_requested

## Clean stylized enamel waist-up bust silhouette fallback (zero square box, zero missing-asset errors).
class BustSilhouette extends Control:
	var accent: Color = CozyTheme.NILE
	var initial_text: String = ""
	var facing_right: bool = true

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func configure(tint: Color, initial: String, face_right: bool) -> void:
		accent = tint
		initial_text = initial
		facing_right = face_right
		queue_redraw()

	func _draw() -> void:
		if size.x < 24.0 or size.y < 32.0:
			return
		var cx := size.x * 0.5
		var base_y := size.y - 10.0
		var head_r := clampf(minf(size.x * 0.24, size.y * 0.20), 14.0, 34.0)
		var head_cy := base_y - head_r * 2.15
		var shoulder_w := clampf(size.x * 0.42, head_r * 1.55, size.x * 0.46)
		var neck_w := head_r * 0.42
		var dir := 1.0 if facing_right else -1.0

		# Soft drop shadow halo behind bust (no enclosing box!)
		var coat_fill := accent.darkened(0.12)
		var coat_hi := accent.lightened(0.14)
		var skin_fill := CozyTheme.PAPYRUS_CONTAINER

		# Waist-up shoulders / jacket silhouette
		var torso := PackedVector2Array([
			Vector2(cx - shoulder_w, base_y),
			Vector2(cx - shoulder_w * 0.92, base_y - head_r * 0.95),
			Vector2(cx - neck_w, base_y - head_r * 1.25),
			Vector2(cx + neck_w, base_y - head_r * 1.25),
			Vector2(cx + shoulder_w * 0.92, base_y - head_r * 0.95),
			Vector2(cx + shoulder_w, base_y),
		])
		draw_colored_polygon(torso, coat_fill)
		# Crisp collar / lapel highlight
		var lapel := PackedVector2Array([
			Vector2(cx - neck_w * 0.9, base_y - head_r * 1.22),
			Vector2(cx + dir * head_r * 0.22, base_y - head_r * 0.52),
			Vector2(cx + neck_w * 0.9, base_y - head_r * 1.22),
		])
		draw_colored_polygon(lapel, CozyTheme.PAPYRUS)
		# Subtle shoulder highlight
		draw_line(
			Vector2(cx - shoulder_w * 0.78, base_y - head_r * 0.88),
			Vector2(cx - neck_w * 1.1, base_y - head_r * 1.14),
			coat_hi, 3.0, true,
		)
		var torso_outline := PackedVector2Array([torso[0], torso[1], torso[2], torso[3], torso[4], torso[5], torso[0]])
		draw_polyline(torso_outline, CozyTheme.ESPRESSO_INK, 2.2, true)

		# Head silhouette + warm enamel rim
		draw_circle(Vector2(cx, head_cy), head_r + 2.2, CozyTheme.ESPRESSO_INK)
		draw_circle(Vector2(cx, head_cy), head_r, skin_fill)
		# Subtle warm hair / cap crown arc facing speaker direction
		draw_arc(Vector2(cx, head_cy - head_r * 0.08), head_r * 0.96, PI * 1.05, PI * 1.95, 18, accent.darkened(0.32), head_r * 0.34, true)
		draw_arc(Vector2(cx, head_cy), head_r + 1.0, 0.0, TAU, 24, CozyTheme.ESPRESSO_INK, 2.2, true)

		# Enamel chest badge with initial
		var badge_center := Vector2(cx + dir * shoulder_w * 0.26, base_y - head_r * 0.42)
		var badge_r := clampf(head_r * 0.42, 7.0, 14.0)
		draw_circle(badge_center, badge_r + 1.6, CozyTheme.ESPRESSO_INK)
		draw_circle(badge_center, badge_r, CozyTheme.AMBER)
		if not initial_text.is_empty():
			var font := CozyTheme.display_font()
			if font != null:
				var fsize := clampi(int(round(badge_r * 1.25)), 9, 16)
				var tsize := font.get_string_size(initial_text, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
				draw_string(font, badge_center + Vector2(-tsize.x * 0.5, fsize * 0.34), initial_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, CozyTheme.ESPRESSO_INK)


## Free-standing transparent bust slot + beveled Nameplate Ribbon beneath it.
class SpeakerBustSlot extends Control:
	var portrait: TextureRect
	var blink_overlay: TextureRect
	var talk_overlay: TextureRect
	var fallback: BustSilhouette
	var ribbon: PanelContainer
	var ribbon_label: Label
	var actor_id: String = ""
	var display_name: String = ""
	var is_active: bool = false
	var is_start_side: bool = true
	var _state_tween: Tween
	var _blink_sheet: Texture2D
	var _talk_sheet: Texture2D
	var _blink_atlas: AtlasTexture
	var _talk_atlas: AtlasTexture
	var _blink_phase: int = 0
	var _blink_timer: float = 2.8
	var _is_talking: bool = false
	var _talk_step: int = 0
	var _talk_timer: float = 0.0

	func _init(start_side: bool) -> void:
		is_start_side = start_side
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = false

		portrait = TextureRect.new()
		portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		portrait.offset_bottom = -14.0
		add_child(portrait)

		_blink_atlas = AtlasTexture.new()
		blink_overlay = TextureRect.new()
		blink_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		blink_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		blink_overlay.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		blink_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		blink_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		blink_overlay.offset_bottom = -14.0
		blink_overlay.visible = false
		add_child(blink_overlay)

		_talk_atlas = AtlasTexture.new()
		talk_overlay = TextureRect.new()
		talk_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		talk_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		talk_overlay.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		talk_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		talk_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		talk_overlay.offset_bottom = -14.0
		talk_overlay.visible = false
		add_child(talk_overlay)

		fallback = BustSilhouette.new()
		fallback.offset_bottom = -14.0
		add_child(fallback)

		ribbon = PanelContainer.new()
		ribbon.theme_type_variation = "NameplateRibbon"
		ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ribbon.anchor_left = 0.0
		ribbon.anchor_right = 1.0
		ribbon.anchor_top = 1.0
		ribbon.anchor_bottom = 1.0
		ribbon.offset_top = -30.0
		ribbon.offset_bottom = 4.0
		ribbon.offset_left = 4.0
		ribbon.offset_right = -4.0
		add_child(ribbon)

		ribbon_label = Label.new()
		ribbon_label.text_direction = Control.TEXT_DIRECTION_AUTO
		ribbon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ribbon_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ribbon_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		ribbon_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		ribbon_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ribbon_label.add_theme_font_override("font", CozyTheme.display_font())
		ribbon_label.add_theme_font_size_override("font_size", 13)
		ribbon_label.add_theme_color_override("font_color", CozyTheme.ESPRESSO_INK)
		ribbon.add_child(ribbon_label)

	func set_speaker(id: String, label_name: String, mood: String, active: bool, rtl: bool, animate_hop: bool) -> void:
		var speaker_changed := id != actor_id or label_name != display_name
		var became_active := active and (not is_active or speaker_changed)
		actor_id = id
		display_name = label_name
		is_active = active
		visible = not label_name.is_empty()
		if not visible:
			return

		ribbon_label.text = label_name
		var tex := NotebookView.portrait_texture(id, mood)
		# Start side sits on the right in RTL and on the left in LTR -> face inward toward partner
		var sits_on_left := (not rtl) if is_start_side else rtl
		if tex != null:
			portrait.texture = tex
			portrait.flip_h = not sits_on_left
			portrait.visible = true
			fallback.visible = false
			_blink_sheet = NotebookView.portrait_overlay_texture(id, "blink")
			_talk_sheet = NotebookView.portrait_overlay_texture(id, "talk")
			blink_overlay.flip_h = portrait.flip_h
			talk_overlay.flip_h = portrait.flip_h
			if speaker_changed:
				_blink_phase = 0
				_blink_timer = randf_range(2.2, 4.6)
				blink_overlay.visible = false
				_talk_step = 0
				_talk_timer = 0.0
				talk_overlay.visible = false
		else:
			portrait.texture = null
			portrait.visible = false
			_blink_sheet = null
			_talk_sheet = null
			blink_overlay.visible = false
			talk_overlay.visible = false
			fallback.visible = true
			fallback.configure(NotebookView.actor_accent(id), label_name.substr(0, 1), sits_on_left)

		# Beveled skewed Nameplate Ribbon (Amber/Papyrus when active, muted Dusk when listening)
		var active_box := CozyTheme.flat_box(CozyTheme.AMBER if is_start_side else CozyTheme.PAPYRUS, 4, CozyTheme.RADIUS_SM, 10, 4)
		var idle_box := CozyTheme.flat_box(CozyTheme.DUSK_CONTAINER, 3, CozyTheme.RADIUS_SM, 10, 4)
		ribbon.add_theme_stylebox_override("panel", active_box if active else idle_box)
		ribbon_label.add_theme_color_override("font_color", CozyTheme.ESPRESSO_INK if active else CozyTheme.DUSK_MUTED)
		ribbon.rotation_degrees = (-2.0 if sits_on_left else 2.0) if active else 0.0

		var target_mod := Color.WHITE if active else Color(0.44, 0.48, 0.54, 0.88)
		var target_scale := Vector2.ONE if active else Vector2(0.94, 0.94)
		pivot_offset = Vector2(size.x * 0.5, size.y)

		if is_instance_valid(_state_tween):
			_state_tween.kill()
			_state_tween = null

		if UiJuice.is_reduced_motion() or not is_inside_tree():
			modulate = target_mod
			scale = target_scale
		else:
			_state_tween = create_tween()
			_state_tween.set_parallel(true)
			_state_tween.set_trans(Tween.TRANS_QUAD)
			_state_tween.set_ease(Tween.EASE_OUT)
			_state_tween.tween_property(self, "modulate", target_mod, 0.16)
			_state_tween.tween_property(self, "scale", target_scale, 0.16)
			if animate_hop and became_active:
				UiJuice.pop_speaker(self)

	func set_talking(talking: bool) -> void:
		if _is_talking == talking:
			return
		_is_talking = talking
		if not _is_talking:
			_talk_step = 0
			_talk_timer = 0.0
			talk_overlay.visible = false

	func _set_overlay_frame(overlay: TextureRect, atlas: AtlasTexture, sheet: Texture2D, frame_idx: int) -> void:
		if sheet == null or frame_idx < 0:
			overlay.visible = false
			return
		var fw := sheet.get_width() * 0.5
		var fh := float(sheet.get_height())
		atlas.atlas = sheet
		atlas.region = Rect2(fw * float(frame_idx), 0.0, fw, fh)
		overlay.texture = atlas
		overlay.visible = true

	func _process(delta: float) -> void:
		if not visible or not portrait.visible or UiJuice.is_reduced_motion():
			blink_overlay.visible = false
			talk_overlay.visible = false
			return
		if _blink_sheet != null:
			_blink_timer -= delta
			if _blink_timer <= 0.0:
				_blink_phase = (_blink_phase + 1) % 4
				match _blink_phase:
					0:
						blink_overlay.visible = false
						_blink_timer = randf_range(2.6, 5.2)
					1, 3:
						_set_overlay_frame(blink_overlay, _blink_atlas, _blink_sheet, 0)
						_blink_timer = 0.065
					2:
						_set_overlay_frame(blink_overlay, _blink_atlas, _blink_sheet, 1)
						_blink_timer = 0.11
		if _is_talking and _talk_sheet != null:
			_talk_timer -= delta
			if _talk_timer <= 0.0:
				_talk_step = (_talk_step + 1) % 4
				_talk_timer = 0.11
				match _talk_step:
					0:
						talk_overlay.visible = false
					1, 3:
						_set_overlay_frame(talk_overlay, _talk_atlas, _talk_sheet, 0)
					2:
						_set_overlay_frame(talk_overlay, _talk_atlas, _talk_sheet, 1)
		else:
			talk_overlay.visible = false


var _box: VBoxContainer
var _layout: VBoxContainer
var _speaker: Label
var _leave: Button
var _header: HBoxContainer
var _header_spacer: Control
var _reading: ScrollContainer
var _reading_box: VBoxContainer
var _history: VBoxContainer
var _history_toggle: Button
var _current_line: Label
var _choice_pager: OverlayActionPager
var _compact: bool = false
var _layout_configured: bool = false
var _fit_extent := Vector2.ZERO
var _fit_width: float = 0.0
var _fit_pending: bool = false
var _scroll: ScrollContainer
var _signature: String = ""
var top_inset: float = 122.0
var _text: UiText

# Dual-speaker pop-out stage (top-level overlay synced above CompactDialogueFrame so
# dialogue.get_global_rect() stays strictly <= 25% viewport area!)
var _stage: Control
var _slot_start: SpeakerBustSlot
var _slot_end: SpeakerBustSlot
var _advance_chevron: Label
var _chevron_tween: Tween
var _active_speaker_id: String = ""
var _stage_has_speakers: bool = false
var _stage_start_id: String = ""
var _stage_start_name: String = ""
var _stage_end_id: String = ""
var _stage_end_name: String = ""
var _stage_start_active: bool = false
var _stage_end_active: bool = true
var _stage_mood: String = ""

func _ready() -> void:
	theme_type_variation = "CompactDialogueFrame"
	clip_contents = false

	var dots := SheetControls.dusk_dot_grid()
	dots.name = "DuskDotGrid"
	add_child(dots)

	_layout = VBoxContainer.new()
	_layout.add_theme_constant_override("separation", 4)
	add_child(_layout)

	_header = HBoxContainer.new()
	_header.theme_type_variation = "BannerRow"
	_layout.add_child(_header)

	_speaker = SheetControls.label()
	_speaker.theme_type_variation = "SpeakerTag"
	# The speaker must retain a real horizontal line before the scroll area is measured.
	_speaker.autowrap_mode = TextServer.AUTOWRAP_OFF
	_speaker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_speaker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speaker.custom_minimum_size.y = 36
	_header.add_child(_speaker)

	_header_spacer = Control.new()
	_header_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header.add_child(_header_spacer)

	var body := HBoxContainer.new()
	body.theme_type_variation = "BannerRow"
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_layout.add_child(body)

	_reading = ScrollContainer.new()
	_reading.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_reading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reading.size_flags_stretch_ratio = 1.4
	_reading.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_reading.custom_minimum_size = Vector2(96, 44)
	_reading.gui_input.connect(_on_reading_gui_input)
	body.add_child(_reading)

	_reading_box = VBoxContainer.new()
	_reading_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reading_box.add_theme_constant_override("separation", 4)
	_reading.add_child(_reading_box)
	_reading_box.minimum_size_changed.connect(_queue_content_fit)

	_scroll = ScrollContainer.new()
	_scroll.follow_focus = true
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.custom_minimum_size = Vector2(96, 44)
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_stretch_ratio = 1.0
	body.add_child(_scroll)

	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 4)
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_box)
	_box.minimum_size_changed.connect(_queue_content_fit)

	# Mount top-level Dual-Speaker Pop-Out Stage (never affects PanelContainer bounds/min-size)
	_stage = Control.new()
	_stage.name = "DualSpeakerStage"
	_stage.top_level = true
	_stage.clip_contents = false
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.z_index = 2
	_stage.hide()
	add_child(_stage)

	_slot_start = SpeakerBustSlot.new(true)
	_slot_start.name = "StartSpeakerBust"
	_stage.add_child(_slot_start)

	_slot_end = SpeakerBustSlot.new(false)
	_slot_end.name = "EndSpeakerBust"
	_stage.add_child(_slot_end)

	_advance_chevron = Label.new()
	_advance_chevron.name = "AdvanceChevron"
	_advance_chevron.text = "▾"
	_advance_chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_advance_chevron.add_theme_font_size_override("font_size", 15)
	_advance_chevron.add_theme_color_override("font_color", CozyTheme.AMBER)
	_advance_chevron.hide()
	_stage.add_child(_advance_chevron)

	visibility_changed.connect(_on_visibility_changed)
	item_rect_changed.connect(_sync_stage_rect)
	get_viewport().size_changed.connect(_queue_content_fit)
	hide()

func configure(text: UiText) -> void:
	_text = text
	theme = CozyTheme.make_compact()

func _on_visibility_changed() -> void:
	if is_instance_valid(_stage):
		_stage.visible = visible and _stage_has_speakers
		if _stage.visible:
			_sync_stage_rect()
		else:
			_stop_chevron_blink()

func _on_reading_gui_input(event: InputEvent) -> void:
	if not is_instance_valid(_current_line):
		return
	var tapped: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed)
	if tapped and UiJuice.is_typing(_current_line):
		UiJuice.skip_typewrite(_current_line)
		get_viewport().set_input_as_handled()

func _player_display_name() -> String:
	var en := LocaleService.current != null and not LocaleService.current.rtl()
	return UiText.localized("ui.player_name", {}, "You" if en else "أنت")

func _infer_speaker_id(raw_id: String, fallback_name: String) -> String:
	if not raw_id.is_empty():
		return raw_id.strip_edges().to_lower()
	return fallback_name.strip_edges().to_lower().replace(" ", "_")

func _configure_stage_for_conversation(conversation: ConversationSession, speaker_name: String, primary_actor_id: String = "", primary_actor_name: String = "", visit_id: String = "") -> void:
	var cur_id := str(conversation.current.speaker_id) if conversation != null else ""
	var participants: PackedStringArray = conversation.participants if conversation != null else PackedStringArray()
	var non_player: Array[String] = []
	var resolved_visit_id := visit_id
	if resolved_visit_id.is_empty() and cur_id.begins_with("visit_"):
		resolved_visit_id = cur_id
	for p in participants:
		var ps := str(p)
		if ps.begins_with("visit_"):
			if resolved_visit_id.is_empty():
				resolved_visit_id = ps
			continue
		if ps.is_empty() or ps == "player":
			continue
		if not ps in non_player:
			non_player.append(ps)

	var start_id := "player"
	var start_name := _player_display_name()
	var end_id := primary_actor_id if not primary_actor_id.is_empty() else _infer_speaker_id(cur_id, speaker_name)
	var end_name := primary_actor_name if not primary_actor_name.is_empty() else speaker_name
	var start_active := cur_id == "player"
	var end_active := not start_active

	if non_player.size() >= 2 and primary_actor_id.is_empty():
		# Peer conversation (NPC vs NPC)
		start_id = non_player[0]
		end_id = non_player[1]
		start_name = NotebookView.name(start_id, start_id.capitalize())
		end_name = NotebookView.name(end_id, end_id.capitalize())
		if cur_id == start_id:
			start_active = true
			end_active = false
			if not speaker_name.is_empty():
				start_name = speaker_name
		elif cur_id == end_id:
			start_active = false
			end_active = true
			if not speaker_name.is_empty():
				end_name = speaker_name
		elif cur_id == "player":
			start_id = "player"
			start_name = _player_display_name()
			start_active = true
			end_active = false

	if start_id == "passer" or start_id.begins_with("visit_"):
		start_id = NotebookView.resolve_portrait_id("passer", start_id if start_id.begins_with("visit_") else resolved_visit_id)
	if end_id == "passer" or end_id.begins_with("visit_"):
		end_id = NotebookView.resolve_portrait_id("passer", end_id if end_id.begins_with("visit_") else resolved_visit_id)

	_stage_start_id = start_id
	_stage_start_name = start_name
	_stage_end_id = end_id
	_stage_end_name = end_name
	_stage_start_active = start_active
	_stage_end_active = end_active
	_stage_mood = str(conversation.current.mood) if conversation != null and conversation.current != null else ""
	_stage_has_speakers = not _stage_end_name.is_empty() or not _stage_start_name.is_empty()
	_active_speaker_id = start_id if start_active else end_id

func _apply_stage_speakers(animate_hop: bool) -> void:
	if not is_instance_valid(_stage):
		return
	var rtl := LocaleService.current != null and LocaleService.current.rtl()
	_stage.visible = visible and _stage_has_speakers
	if not _stage_has_speakers:
		return
	_slot_start.set_speaker(_stage_start_id, _stage_start_name, _stage_mood if _stage_start_active else "", _stage_start_active, rtl, animate_hop)
	_slot_end.set_speaker(_stage_end_id, _stage_end_name, _stage_mood if _stage_end_active else "", _stage_end_active, rtl, animate_hop)
	_sync_stage_rect()

func _process(_delta: float) -> void:
	if not is_instance_valid(_slot_start) or not is_instance_valid(_slot_end):
		return
	var typing := visible and is_instance_valid(_current_line) and UiJuice.is_typing(_current_line)
	_slot_start.set_talking(typing and _stage_start_active)
	_slot_end.set_talking(typing and _stage_end_active)

func _sync_stage_rect() -> void:
	if not is_instance_valid(_stage) or not is_inside_tree():
		return
	_stage.visible = visible and _stage_has_speakers
	if not _stage.visible:
		return
	var extent := get_viewport_rect().size
	var rect := get_global_rect()
	var rtl := LocaleService.current != null and LocaleService.current.rtl()
	var short_land := CozyTheme.short_landscape_for(extent)
	var compact := CozyTheme.compact_for(extent)
	var desired_h := 104.0 if short_land else (146.0 if compact else 192.0)
	var max_above := maxf(68.0, rect.position.y - maxf(16.0, top_inset * 0.5))
	var bust_h := minf(desired_h, max_above)
	var bust_w := clampf(bust_h * 0.78, 76.0, 152.0)

	# Position stage seamlessly spanning DialoguePanel width, floating ABOVE its top edge
	var stage_top := maxf(4.0, rect.position.y - bust_h + 14.0)
	_stage.position = Vector2(rect.position.x, stage_top)
	_stage.size = Vector2(rect.size.x, bust_h + rect.size.y)

	var inset_x := 10.0 if compact else 18.0
	var start_x := (rect.size.x - bust_w - inset_x) if rtl else inset_x
	var end_x := inset_x if rtl else (rect.size.x - bust_w - inset_x)
	var slot_y := maxf(0.0, (rect.position.y - stage_top) - bust_h + 14.0)

	_slot_start.position = Vector2(start_x, slot_y)
	_slot_start.size = Vector2(bust_w, bust_h)
	_slot_start.pivot_offset = Vector2(bust_w * 0.5, bust_h)

	_slot_end.position = Vector2(end_x, slot_y)
	_slot_end.size = Vector2(bust_w, bust_h)
	_slot_end.pivot_offset = Vector2(bust_w * 0.5, bust_h)

	if is_instance_valid(_advance_chevron) and is_instance_valid(_reading):
		var r_rect := _reading.get_global_rect()
		var chev_x := (r_rect.position.x + 8.0) if rtl else (r_rect.end.x - 20.0)
		var chev_y := r_rect.end.y - 20.0
		_advance_chevron.position = Vector2(chev_x - _stage.position.x, chev_y - _stage.position.y)

func _start_chevron_blink() -> void:
	if not is_instance_valid(_advance_chevron):
		return
	_stop_chevron_blink()
	_advance_chevron.visible = visible and is_instance_valid(_current_line)
	if not _advance_chevron.visible or UiJuice.is_reduced_motion():
		_advance_chevron.modulate.a = 0.85
		return
	_chevron_tween = _advance_chevron.create_tween()
	_chevron_tween.set_loops()
	_chevron_tween.set_trans(Tween.TRANS_SINE)
	_chevron_tween.set_ease(Tween.EASE_IN_OUT)
	_chevron_tween.tween_property(_advance_chevron, "modulate:a", 0.25, 0.55)
	_chevron_tween.tween_property(_advance_chevron, "modulate:a", 0.95, 0.55)

func _stop_chevron_blink() -> void:
	if is_instance_valid(_chevron_tween):
		_chevron_tween.kill()
		_chevron_tween = null
	if is_instance_valid(_advance_chevron):
		_advance_chevron.hide()

func present(conversation: ConversationSession, choices: Array[Dictionary], speaker_name: String = "") -> void:
	var joined: bool = conversation != null and bool(conversation.context_extra.get("peer_participating", false))
	if conversation == null or (choices.is_empty() and not joined):
		hide()
		_signature = ""
		return
	var signature := str(LocaleService.current.revision if LocaleService.current else 0) + str(conversation.id) + ":" + str(conversation.beat) + JSON.stringify(choices)
	if _begin(signature, speaker_name):
		_configure_stage_for_conversation(conversation, speaker_name)
		var line_text := LocalizedNarrative.line(conversation.current)
		_current_line = _line(line_text)
		_stop_chevron_blink()
		UiJuice.typewrite(_current_line, line_text, _active_speaker_id, _start_chevron_blink)
		if choices.is_empty():
			_button(_text.text("dialogue_continue"), func(): group_advance_requested.emit(conversation.id), true)
		else:
			_choices(conversation, choices)
		if joined:
			_leave_button(func(): group_leave_requested.emit(conversation.id))
		_apply_stage_speakers(true)
	_fit()

func present_personal(view: Dictionary, director: NarrativeDirector) -> void:
	var conversation: ConversationSession = view.get("conversation")
	var signature := str(LocaleService.current.revision if LocaleService.current else 0) + JSON.stringify([view.get("actor_id"), str(conversation.id) if conversation else "", conversation.beat if conversation else 0, view.topics, view.opening])
	var actor_id := str(view.get("actor_id", ""))
	var actor_name := NotebookView.name(actor_id, str(view.name))
	if _begin(signature, actor_name):
		_configure_stage_for_conversation(conversation, actor_name, actor_id, actor_name, str(view.get("visit_id", "")))
		if conversation:
			# Current speech and choices remain first in compact mode; the preceding
			# lines remain available through a history disclosure, not deleted.
			var recent: Array = view.get("recent", [])
			if not recent.is_empty():
				_history = VBoxContainer.new()
				_reading_box.add_child(_history)
				_history.hide()
				for event in recent:
					var preceding := SheetControls.label(str(event.name) + ": " + str(event.text))
					preceding.theme_type_variation = "DuskMuted"
					_history.add_child(preceding)
			var line_text := _conversation_line(conversation)
			_current_line = _line(line_text)
			_stop_chevron_blink()
			UiJuice.typewrite(_current_line, line_text, _active_speaker_id, _start_chevron_blink)
			var choices := director.choices(conversation)
			if choices.is_empty():
				_button(_text.text("dialogue_continue"), func(): advance_requested.emit(), true)
			else:
				_choices(conversation, choices)
			if is_instance_valid(_history):
				_history_toggle = SheetControls.button(_text.text("journal_title"), _toggle_history)
				_history_toggle.toggle_mode = true
				_history_toggle.theme_type_variation = "QuietButton"
				_history_toggle.custom_minimum_size = Vector2(0, 44)
				_box.add_child(_history_toggle)
		else:
			var topics_hint := _line(_text.text("dialogue_topics"))
			topics_hint.theme_type_variation = "DuskMuted"
			for topic in view.topics:
				_button(_topic_label(topic), func(): topic_selected.emit(str(topic.key)))
		_leave_button(func(): leave_requested.emit())
		_apply_stage_speakers(true)
	_fit()

func _conversation_line(conversation: ConversationSession) -> String:
	if conversation.is_cne_session() and not conversation.cne_last_reply.is_empty():
		var lang := LocaleService.current.locale if LocaleService.current != null else "ar_EG"
		var localized := str(conversation.cne_last_reply.get("text_en" if lang == "en" else "text_ar", ""))
		if not localized.is_empty():
			return localized
	return LocalizedNarrative.line(conversation.current)

func _topic_label(topic: Dictionary) -> String:
	if str(topic.get("key", "")) == "cne_free_chat":
		var en := LocaleService.current != null and LocaleService.current.locale == "en"
		return str(topic.get("label_en", "Free chat")) if en else str(topic.get("label_ar", "دردشة حرة"))
	return OutingText.manual_topic(topic)

func _begin(signature: String, speaker_name: String = "") -> bool:
	if signature == _signature:
		return false
	_signature = signature
	if is_instance_valid(_choice_pager):
		_choice_pager.set_navigation_host(null)
	for child in _box.get_children():
		child.free()
	for child in _reading_box.get_children():
		child.free()
	if is_instance_valid(_leave):
		_leave.free()
	_history = null
	_history_toggle = null
	_current_line = null
	_choice_pager = null
	_layout_configured = false
	_fit_width = 0.0
	_speaker.text = speaker_name
	_speaker.visible = not speaker_name.is_empty()
	_scroll.scroll_vertical = 0
	_reading.scroll_vertical = 0
	return true

func _line(value: String) -> Label:
	var label := SheetControls.label(value)
	label.text_direction = Control.TEXT_DIRECTION_AUTO
	label.theme_type_variation = "DialogueLine"
	_reading_box.add_child(label)
	return label

func _button(value: String, action: Callable, primary: bool = false) -> void:
	var button := SheetControls.button(value, action)
	button.custom_minimum_size = Vector2(0, 44)
	if primary:
		SheetControls.primary(button)
	else:
		button.theme_type_variation = "QuietButton"
	_box.add_child(button)

func _leave_button(action: Callable) -> void:
	_leave = SheetControls.button(UiText.localized("ui.dialogue_leave_short"), action)
	_leave.tooltip_text = _text.text("dialogue_leave")
	SheetControls.danger(_leave)
	_leave.custom_minimum_size = Vector2(92, 44)
	_header.add_child(_leave)

func _choices(conversation: ConversationSession, choices: Array[Dictionary]) -> void:
	for i in range(choices.size()):
		var choice: Dictionary = choices[i]
		_button(LocalizedNarrative.choice(choice, conversation.current), func(): choice_selected.emit(conversation.id, StringName(choice.id)), i == 0)

func _toggle_history() -> void:
	if not is_instance_valid(_history):
		return
	_history.visible = _history_toggle.button_pressed
	Soundscape.play_ui(&"page_turn")
	if _history.visible:
		_reading.ensure_control_visible.call_deferred(_history)
	else:
		_reading.set_deferred("scroll_vertical", 0)
	_queue_content_fit()

func _queue_content_fit() -> void:
	if _fit_pending:
		return
	_fit_pending = true
	_fit_content_deferred.call_deferred()

func _fit_content_deferred() -> void:
	# Container wrapping/minimum sizes settle after a frame. Never use stale
	# dimensions from the previous beat or viewport width.
	await get_tree().process_frame
	await get_tree().process_frame
	_fit_pending = false
	if visible and is_inside_tree():
		_fit()

func _fit() -> void:
	var extent := get_viewport_rect().size
	var desired_theme := CozyTheme.for_gameplay(extent)
	if theme != desired_theme:
		theme = desired_theme
	_compact = CozyTheme.compact_for(extent)
	_reading.size_flags_stretch_ratio = 1.55 if _compact else 1.4
	var envelope := SheetControls.gameplay_rect(extent, top_inset)
	_speaker.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_speaker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var font := _speaker.get_theme_font("font")
	var name_width := font.get_string_size(_speaker.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _speaker.get_theme_font_size("font_size")).x + 30.0
	_speaker.custom_minimum_size.x = clampf(name_width, 96.0, minf(280.0, maxf(96.0, envelope.size.x - 125.0)))
	_speaker.tooltip_text = _speaker.text
	if not _layout_configured:
		_layout_configured = true
		var actions: Array[Control] = []
		for child in _box.get_children():
			if child is Button:
				actions.append(child)
		if not actions.is_empty():
			_choice_pager = OverlayActionPager.new()
			_box.add_child(_choice_pager)
			_choice_pager.configure(actions)
			_choice_pager.page_changed.connect(func(_index): _queue_content_fit())
		if is_instance_valid(_history):
			_reading_box.move_child(_history, _reading_box.get_child_count() - 1)
		_reading.set_deferred("scroll_vertical", 0)
		_scroll.set_deferred("scroll_vertical", 0)
	if is_instance_valid(_choice_pager):
		if _choice_pager._paged != _compact:
			_choice_pager.set_paged(_compact)
		_choice_pager.set_navigation_host(_header if _compact else null)
		if _compact:
			_header.move_child(_choice_pager._row, 1)
			_speaker.custom_minimum_size.x = minf(_speaker.custom_minimum_size.x, 132.0)
			_header_spacer.hide()
		else:
			_header_spacer.show()
	# Start with the maximum allowed rectangle only when the width changes.
	# At the settled width, use the intrinsic height of the two content columns.
	# The scroll views remain bounded for long speech, history and choices.
	var width_changed := not is_equal_approx(_fit_width, envelope.size.x) or _fit_extent != extent
	_fit_extent = extent
	_fit_width = envelope.size.x
	var target_height := envelope.size.y
	if not width_changed:
		var frame := get_theme_stylebox("panel")
		var content_height := maxf(44.0, maxf(_reading_box.get_combined_minimum_size().y, _box.get_combined_minimum_size().y))
		var natural_height := frame.get_minimum_size().y + _header.get_combined_minimum_size().y + _layout.get_theme_constant("separation") + content_height
		target_height = minf(envelope.size.y, ceilf(natural_height + 2.0))
	target_height = maxf(target_height, get_combined_minimum_size().y)
	var target := Vector2(envelope.size.x, target_height)
	var origin := Vector2(envelope.position.x, extent.y - target_height - SheetControls.GAMEPLAY_EDGE)
	if size != target or position != origin:
		set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		size = target
		position = origin
		_queue_content_fit()
	if width_changed:
		_queue_content_fit()
	show()
	_apply_stage_speakers(false)
