class_name PauseMenu
extends Control
## Stitch Dusk/Papyrus Pause & Settings menu registered with ModalCoordinator.
## Freezes simulation cleanly (_session.running = false) without pausing UI tweens.
signal save_requested
signal return_to_title_requested(save_first: bool)
signal quit_requested
signal closed

var _session: GameSession
var _text: UiText
var _scrim: ColorRect
var _card: PanelContainer
var _header_band: PanelContainer
var _heading: Label
var _body: VBoxContainer
var _view: String = "main"
var _visuals_provider: Callable
var _touch_controls: bool = false
var _prior_running: bool = true


func configure(text: UiText, session: GameSession, touch_controls: bool = false, visuals_provider: Callable = Callable()) -> void:
	_text = text
	_session = session
	_touch_controls = touch_controls
	_visuals_provider = visuals_provider
	theme = text.make_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	_scrim = ColorRect.new()
	_scrim.color = Color(CozyTheme.DUSK_SURFACE.r, CozyTheme.DUSK_SURFACE.g, CozyTheme.DUSK_SURFACE.b, 0.72)
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_scrim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	# Outer Stitch Dusk Shell with brass rivets
	_card = PanelContainer.new()
	_card.theme_type_variation = "DuskPanel"
	_card.custom_minimum_size = Vector2(380, 0)
	center.add_child(_card)

	var rivets := SheetControls.brass_rivets()
	rivets.name = "BrassRivets"
	_card.add_child(rivets)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	_card.add_child(stack)

	# Nile-Teal Ledger Header Band
	_header_band = SheetControls.nile_ledger_band("")
	stack.add_child(_header_band)
	_heading = _header_band.get_meta("title_label") as Label

	# Warm Papyrus inset body for crisp AAA contrast on controls & settings
	var papyrus_wrap := PanelContainer.new()
	papyrus_wrap.theme_type_variation = "PapyrusCard"
	papyrus_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	papyrus_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(papyrus_wrap)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(320, 0)
	papyrus_wrap.add_child(scroll)

	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 8)
	scroll.add_child(_body)

	resized.connect(_fit_card)
	visibility_changed.connect(_on_visibility_changed)
	LocaleService.current.changed.connect(func():
		if visible:
			_render())
	hide()


func _fit_card() -> void:
	if not is_instance_valid(_card):
		return
	var extent := get_viewport_rect().size
	var desired := CozyTheme.for_viewport(extent)
	if theme != desired:
		theme = desired
	var safe := SheetControls.safe_area_insets(extent)
	var max_w := maxf(300.0, extent.x - maxf(32.0, float(safe.get("left", 0.0)) + float(safe.get("right", 0.0)) + 24.0))
	_card.custom_minimum_size = Vector2(minf(468.0, max_w), 0.0)
	var scroll := _body.get_parent() as ScrollContainer
	if scroll != null:
		var max_h := maxf(160.0, extent.y - 140.0)
		scroll.custom_minimum_size.y = minf(_body.get_combined_minimum_size().y + 4.0, max_h)


func _on_visibility_changed() -> void:
	if _session == null:
		return
	if visible:
		_prior_running = _session.running
		_session.running = false
		Soundscape.set_modal_ducking(true)
	else:
		_session.running = _prior_running
		Soundscape.set_modal_ducking(false)
		closed.emit()


func open(initial_view: String = "main") -> void:
	_view = initial_view
	_render()
	show()
	_fit_card.call_deferred()
	UiJuice.open_modal(_card, null, &"wood")


func open_settings() -> void:
	open("settings")


func close_menu() -> void:
	if _view != "main":
		_view = "main"
		_render()
		_fit_card.call_deferred()
		UiJuice.animate_tab_content(_body, -1)
		return
	Soundscape.play_ui(&"panel_close")
	hide()


func _t(key: String, fallback_ar: String, fallback_en: String) -> String:
	var rtl := LocaleService.current == null or LocaleService.current.rtl()
	return UiText.localized(key, {}, fallback_ar if rtl else fallback_en)


func _render() -> void:
	SheetControls.clear(_body)
	match _view:
		"settings": _render_settings()
		"controls": _render_controls()
		"confirm_title": _render_confirm_title()
		_: _render_main()


func _render_main() -> void:
	_heading.text = _t("pause.title", "إيقاف مؤقت", "Paused")
	var resume := _icon_btn("play", _t("pause.resume", "استمرار", "Resume"), func(): hide())
	SheetControls.primary(resume)
	_body.add_child(resume)
	var save_btn := _icon_btn("save", _t("pause.save", "حفظ الآن", "Save Now"), func(): save_requested.emit())
	SheetControls.nile(save_btn)
	_body.add_child(save_btn)
	_body.add_child(_icon_btn("settings", _t("pause.settings", "الإعدادات", "Settings"), func():
		_view = "settings"; _render(); _fit_card.call_deferred(); UiJuice.animate_tab_content(_body, 1)))
	_body.add_child(_icon_btn("info", _t("pause.controls", "دليل التحكم", "Controls"), func():
		_view = "controls"; _render(); _fit_card.call_deferred(); UiJuice.animate_tab_content(_body, 1)))
	_body.add_child(_icon_btn("outings", _t("pause.return_title", "العودة للشاشة الرئيسية", "Return to Title"), func():
		_view = "confirm_title"; _render(); _fit_card.call_deferred(); UiJuice.animate_tab_content(_body, 1)))
	if not OS.has_feature("web") and not OS.has_feature("mobile"):
		var quit := _icon_btn("close", _t("pause.quit", "خروج", "Quit"), func(): quit_requested.emit())
		SheetControls.danger(quit)
		_body.add_child(quit)


func _render_settings() -> void:
	_heading.text = _t("pause.settings", "الإعدادات", "Settings")
	var prefs := UserSettings.current
	var min_h := SheetControls.min_touch_height(get_viewport_rect().size)

	# Language
	var lang_row := HBoxContainer.new()
	lang_row.add_theme_constant_override("separation", 8)
	_body.add_child(lang_row)
	var rtl := LocaleService.current == null or LocaleService.current.rtl()
	var lang_label := SheetControls.label("اللغة / Language" if rtl else "Language")
	lang_row.add_child(lang_label)
	var picker := LocaleService.current.picker()
	picker.custom_minimum_size = Vector2(150, min_h)
	picker.item_selected.connect(func(idx):
		if prefs != null:
			prefs.set_language("ar_EG" if idx == 0 else "en"))
	lang_row.add_child(picker)

	# Font family switcher (Readex Pro / Cairo / Noto Sans)
	var font_row := HBoxContainer.new()
	font_row.add_theme_constant_override("separation", 8)
	_body.add_child(font_row)
	font_row.add_child(SheetControls.label(_t("pause.font", "الخط", "Font")))
	var font_picker := OptionButton.new()
	font_picker.name = "FontPicker"
	font_picker.custom_minimum_size = Vector2(170, min_h)
	font_picker.add_item("Readex Pro (ريدكس)")
	font_picker.set_item_metadata(0, "readex")
	font_picker.add_item("Cairo (القاهرة)")
	font_picker.set_item_metadata(1, "cairo")
	font_picker.add_item("Noto Sans (نوتو)")
	font_picker.set_item_metadata(2, "noto")
	var cur_font := prefs.font_family if prefs != null else CozyTheme.font_family()
	var selected_font_idx := 0
	if cur_font == "cairo":
		selected_font_idx = 1
	elif cur_font == "noto":
		selected_font_idx = 2
	font_picker.select(selected_font_idx)
	font_picker.item_selected.connect(func(idx: int):
		var fam := str(font_picker.get_item_metadata(idx))
		if prefs != null:
			prefs.set_font_family(fam)
		else:
			CozyTheme.set_font_family(fam))
	font_row.add_child(font_picker)

	# Audio Section
	_add_section_divider(_t("pause.section_audio", "الصوت والأجواء", "Audio & Atmosphere"))

	var mute_btn := _make_toggle("MuteToggle", _t("pause.mute", "كتم الصوت", "Mute Audio"), prefs.audio_muted if prefs != null else false, min_h, func(on: bool):
		if prefs != null:
			prefs.set_muted(on))
	_body.add_child(mute_btn)

	_add_slider(_t("pause.audio_master", "الصوت العام", "Master"), prefs.audio_master if prefs != null else 0.85, func(v): if prefs != null: prefs.set_volume("master", v))
	_add_slider(_t("pause.audio_ambience", "أجواء المكان", "Ambience"), prefs.audio_ambience if prefs != null else 0.80, func(v): if prefs != null: prefs.set_volume("ambience", v))
	_add_slider(_t("pause.audio_radio", "الراديو", "Radio"), prefs.audio_radio if prefs != null else 0.75, func(v): if prefs != null: prefs.set_volume("radio", v))
	_add_slider(_t("pause.audio_sfx", "المؤثرات والطبخ", "SFX & Cooking"), prefs.audio_sfx if prefs != null else 0.90, func(v): if prefs != null: prefs.set_volume("sfx", v))
	_add_slider(_t("pause.audio_ui", "أصوات الواجهة", "UI Sounds"), prefs.audio_ui if prefs != null else 0.85, func(v): if prefs != null: prefs.set_volume("ui", v))

	var blips_btn := _make_toggle("DialogueBlipsToggle", _t("pause.dialogue_blips", "نبرات صوت الحوار", "Dialogue Voice Blips"), prefs.dialogue_blips if prefs != null else true, min_h, func(on: bool):
		if prefs != null:
			prefs.set_dialogue_blips(on)
		if on:
			Soundscape.play_voice_blip("amgad"))
	_body.add_child(blips_btn)

	# Comfort & Accessibility Section
	_add_section_divider(_t("pause.section_comfort", "الراحة واللمس", "Comfort & Tactile"))

	var reduced_btn := _make_toggle("ReducedMotionToggle", _t("pause.reduced_motion", "تقليل الحركة والأنيميشن", "Reduced Motion"), prefs.reduced_motion if prefs != null else false, min_h, func(on: bool):
		if prefs != null:
			prefs.set_reduced_motion(on))
	_body.add_child(reduced_btn)

	var haptics_btn := _make_toggle("HapticsToggle", _t("pause.haptics", "الاهتزاز اللمسي", "Haptic Vibration"), prefs.haptics_enabled if prefs != null else true, min_h, func(on: bool):
		if prefs != null:
			prefs.set_haptics_enabled(on)
		if on:
			Haptics.light())
	_body.add_child(haptics_btn)

	# Fatigue visual intensity selector
	var fatigue_row := HBoxContainer.new()
	fatigue_row.add_theme_constant_override("separation", 8)
	_body.add_child(fatigue_row)
	fatigue_row.add_child(SheetControls.label(_t("pause.fatigue_fx", "تأثير الإرهاق البصري", "Fatigue Visual Effect")))
	var f_select := OptionButton.new()
	f_select.custom_minimum_size = Vector2(130, min_h)
	f_select.add_item(_t("pause.fx_full", "كامل", "Full"))
	f_select.add_item(_t("pause.fx_reduced", "مخفف", "Reduced"))
	f_select.add_item(_t("pause.fx_off", "مغلق", "Off"))
	var cur_scale: float = _session.fatigue.visual_scale if _session != null else (prefs.fatigue_visual_scale if prefs != null else 1.0)
	f_select.select(0 if cur_scale > 0.5 else 1 if cur_scale > 0.0 else 2)
	f_select.item_selected.connect(func(idx: int):
		var val := 1.0 if idx == 0 else 0.35 if idx == 1 else 0.0
		if _session != null:
			_session.fatigue.visual_scale = val
		if prefs != null:
			prefs.set_fatigue_scale(val))
	fatigue_row.add_child(f_select)

	# Embedded 3D Visuals controls if 3D mode is active
	if _visuals_provider.is_valid():
		var v_ctrl: Variant = _visuals_provider.call()
		if v_ctrl is Control:
			_add_section_divider(_t("pause.visuals_3d", "إعدادات العرض 3D", "3D Visual Settings"))
			_body.add_child(v_ctrl)

	var back := _icon_btn("actions", _t("pause.back", "رجوع", "Back"), func():
		_view = "main"; _render(); _fit_card.call_deferred(); UiJuice.animate_tab_content(_body, -1))
	back.theme_type_variation = "QuietButton"
	_body.add_child(back)


func _add_section_divider(title_text: String) -> void:
	var sep := ColorRect.new()
	sep.color = Color(CozyTheme.LINE.r, CozyTheme.LINE.g, CozyTheme.LINE.b, 0.35)
	sep.custom_minimum_size = Vector2(0, 1)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(sep)
	var lbl := SheetControls.label(title_text)
	lbl.theme_type_variation = "NotebookSection"
	lbl.add_theme_font_size_override("font_size", 14)
	_body.add_child(lbl)


func _make_toggle(node_name: String, caption: String, initial: bool, min_h: float, on_toggle: Callable) -> CheckButton:
	var btn := CheckButton.new()
	btn.name = node_name
	btn.custom_minimum_size.y = min_h
	btn.text = caption
	btn.button_pressed = initial
	btn.toggled.connect(func(on: bool):
		Soundscape.play_ui(&"ui_tap_wood")
		on_toggle.call(on))
	return btn


func _render_controls() -> void:
	_heading.text = _t("pause.controls", "دليل التحكم", "Controls")
	var info := SheetControls.label("")
	if _touch_controls:
		info.text = _t("pause.controls_touch",
			"• المس واستمر للسحب والحركة على الأرض.\n• زر A للتفاعل الأساسي، وزر B للاختيار الإضافي.\n• اسحب المكونات على الطاسة أو الكوباية، أو المسها مباشرة.\n• زر الرجوع يفتح القائمة أو يغلق النافذة الحالية.",
			"• Use the virtual pad to walk around.\n• Button A for primary action, B for secondary.\n• Drag ingredients onto pans/cups, or tap them directly.\n• Android Back closes the active modal or pauses.")
	else:
		info.text = _t("pause.controls_kb",
			"• WASD أو الأسهم: الحركة\n• E: التفاعل الأساسي\n• F: اختيار إضافي / كل واشرب\n• B: المخزون والحقيبة\n• N: كشكول الحكايات\n• M: المشاوير والسوق\n• Esc: إغلاق النافذة أو إيقاف مؤقت\n• الطبخ: اسحب المكونات أو اضغط عليها مباشرة",
			"• WASD / Arrows: Move\n• E: Primary interaction\n• F: Secondary action / Eat & drink\n• B: Bag & Inventory\n• N: Notebook\n• M: Outings & Market\n• Esc: Close modal or Pause\n• Cooking: Drag & drop ingredients or click directly")
	_body.add_child(info)
	var back := _icon_btn("actions", _t("pause.back", "رجوع", "Back"), func():
		_view = "main"; _render(); _fit_card.call_deferred(); UiJuice.animate_tab_content(_body, -1))
	back.theme_type_variation = "QuietButton"
	_body.add_child(back)


func _render_confirm_title() -> void:
	_heading.text = _t("pause.return_title", "العودة للشاشة الرئيسية", "Return to Title")
	_body.add_child(SheetControls.label(_t("pause.return_confirm", "تحب تحفظ القعدة قبل ما ترجع للشاشة الرئيسية؟", "Save your session before returning to the title screen?")))
	var save_exit := _icon_btn("save", _t("pause.save_and_exit", "احفظ وارجع", "Save & Return"), func():
		hide(); return_to_title_requested.emit(true))
	SheetControls.primary(save_exit)
	_body.add_child(save_exit)
	var exit_only := _icon_btn("outings", _t("pause.exit_unsaved", "ارجع بدون حفظ", "Return Without Saving"), func():
		hide(); return_to_title_requested.emit(false))
	SheetControls.danger(exit_only)
	_body.add_child(exit_only)
	var cancel := _icon_btn("close", _t("pause.cancel", "إلغاء", "Cancel"), func():
		_view = "main"; _render(); _fit_card.call_deferred(); UiJuice.animate_tab_content(_body, -1))
	cancel.theme_type_variation = "QuietButton"
	_body.add_child(cancel)


func _add_slider(caption: String, initial: float, on_change: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_body.add_child(row)
	var lbl := SheetControls.label(caption)
	lbl.custom_minimum_size.x = 112
	row.add_child(lbl)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = initial
	slider.custom_minimum_size = Vector2(120, 44)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)
	var pct := Label.new()
	pct.text = "%d%%" % roundi(initial * 100.0)
	pct.layout_direction = Control.LAYOUT_DIRECTION_LTR
	pct.set_meta("pin_ltr", true)
	pct.custom_minimum_size.x = 42
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pct.add_theme_font_override("font", CozyTheme.mono_font())
	pct.add_theme_font_size_override("font_size", 12)
	pct.add_theme_color_override("font_color", CozyTheme.MUTED)
	row.add_child(pct)
	slider.value_changed.connect(func(v: float):
		pct.text = "%d%%" % roundi(v * 100.0)
		on_change.call(v))


func _icon_btn(icon_key: String, label_text: String, action: Callable) -> Button:
	var btn := UiText.button(label_text, action)
	btn.custom_minimum_size.y = SheetControls.min_touch_height(get_viewport_rect().size)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.icon = CozyTheme.icon_texture(icon_key)
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	btn.expand_icon = true
	btn.add_theme_constant_override("icon_max_width", 22)
	return btn
