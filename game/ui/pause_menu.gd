class_name PauseMenu
extends Control
## Atmospheric pixel-art Pause Menu registered with ModalCoordinator.
## Freezes simulation cleanly (_session.running = false) without pausing UI tweens.
signal save_requested
signal return_to_title_requested(save_first: bool)
signal quit_requested
signal closed

var _session: GameSession
var _text: UiText
var _card: PanelContainer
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

	var scrim := ColorRect.new()
	scrim.color = Color(0.08, 0.06, 0.04, 0.62)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(scrim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_card = PanelContainer.new()
	_card.theme_type_variation = "CompactDialog"
	_card.custom_minimum_size = Vector2(360, 0)
	center.add_child(_card)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	_card.add_child(stack)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	stack.add_child(header)
	header.add_child(CozyTheme.pixel_icon("pause", 22.0))
	_heading = SheetControls.label("")
	SheetControls.title(_heading)
	header.add_child(_heading)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(320, 0)
	stack.add_child(scroll)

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
	_card.custom_minimum_size = Vector2(minf(440.0, extent.x - 32.0), 0.0)
	var scroll := _body.get_parent() as ScrollContainer
	if scroll != null:
		scroll.custom_minimum_size.y = minf(_body.get_combined_minimum_size().y, maxf(160.0, extent.y - 120.0))

func _on_visibility_changed() -> void:
	if _session == null:
		return
	if visible:
		_prior_running = _session.running
		_session.running = false
	else:
		_session.running = _prior_running
		closed.emit()

func open(initial_view: String = "main") -> void:
	_view = initial_view
	_render()
	show()
	_fit_card.call_deferred()

func open_settings() -> void:
	open("settings")

func close_menu() -> void:
	if _view != "main":
		_view = "main"
		_render()
		_fit_card.call_deferred()
		return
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
	_body.add_child(_icon_btn("save", _t("pause.save", "حفظ الآن", "Save Now"), func(): save_requested.emit()))
	_body.add_child(_icon_btn("settings", _t("pause.settings", "الإعدادات", "Settings"), func():
		_view = "settings"; _render(); _fit_card.call_deferred()))
	_body.add_child(_icon_btn("info", _t("pause.controls", "دليل التحكم", "Controls"), func():
		_view = "controls"; _render(); _fit_card.call_deferred()))
	_body.add_child(_icon_btn("outings", _t("pause.return_title", "العودة للشاشة الرئيسية", "Return to Title"), func():
		_view = "confirm_title"; _render(); _fit_card.call_deferred()))
	if not OS.has_feature("web") and not OS.has_feature("mobile"):
		var quit := _icon_btn("close", _t("pause.quit", "خروج", "Quit"), func(): quit_requested.emit())
		quit.theme_type_variation = "DangerButton"
		_body.add_child(quit)

func _render_settings() -> void:
	_heading.text = _t("pause.settings", "الإعدادات", "Settings")
	var prefs := UserSettings.current
	# Language
	var lang_row := HBoxContainer.new()
	lang_row.add_theme_constant_override("separation", 8)
	_body.add_child(lang_row)
	lang_row.add_child(SheetControls.label(_t("cozy.language", "اللغة", "Language")))
	var picker := LocaleService.current.picker()
	picker.custom_minimum_size = Vector2(140, 44)
	picker.item_selected.connect(func(idx):
		if prefs != null:
			prefs.set_language("ar_EG" if idx == 0 else "en"))
	lang_row.add_child(picker)

	# Font family switcher (Cairo / Noto Sans)
	var font_row := HBoxContainer.new()
	font_row.add_theme_constant_override("separation", 8)
	_body.add_child(font_row)
	font_row.add_child(SheetControls.label(_t("pause.font", "الخط", "Font")))
	var font_picker := OptionButton.new()
	font_picker.name = "FontPicker"
	font_picker.custom_minimum_size = Vector2(150, 44)
	font_picker.add_item("Cairo (القاهرة)")
	font_picker.set_item_metadata(0, "cairo")
	font_picker.add_item("Noto Sans (نوتو)")
	font_picker.set_item_metadata(1, "noto")
	var cur_font := prefs.font_family if prefs != null else CozyTheme.font_family()
	font_picker.select(1 if cur_font == "noto" else 0)
	font_picker.item_selected.connect(func(idx: int):
		var fam := str(font_picker.get_item_metadata(idx))
		if prefs != null:
			prefs.set_font_family(fam)
		else:
			CozyTheme.set_font_family(fam))
	font_row.add_child(font_picker)

	# Mute toggle
	var mute_btn := CheckButton.new()
	mute_btn.custom_minimum_size.y = 44
	mute_btn.text = _t("pause.mute", "كتم الصوت", "Mute Audio")
	mute_btn.button_pressed = prefs.audio_muted if prefs != null else false
	mute_btn.toggled.connect(func(on: bool):
		if prefs != null:
			prefs.set_muted(on))
	_body.add_child(mute_btn)

	# 3 Audio Bus Sliders
	_add_slider(_t("pause.audio_master", "الصوت العام", "Master"), prefs.audio_master if prefs != null else 0.85, func(v): if prefs != null: prefs.set_volume("master", v))
	_add_slider(_t("pause.audio_ambience", "أجواء المكان", "Ambience"), prefs.audio_ambience if prefs != null else 0.80, func(v): if prefs != null: prefs.set_volume("ambience", v))
	_add_slider(_t("pause.audio_sfx", "المؤثرات الصوتية", "SFX"), prefs.audio_sfx if prefs != null else 0.90, func(v): if prefs != null: prefs.set_volume("sfx", v))

	# Fatigue visual intensity selector
	var fatigue_row := HBoxContainer.new()
	fatigue_row.add_theme_constant_override("separation", 8)
	_body.add_child(fatigue_row)
	fatigue_row.add_child(SheetControls.label(_t("pause.fatigue_fx", "تأثير الإرهاق البصري", "Fatigue Visual Effect")))
	var f_select := OptionButton.new()
	f_select.custom_minimum_size = Vector2(130, 44)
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
			var sep := HSeparator.new()
			_body.add_child(sep)
			var v_lbl := SheetControls.label(_t("pause.visuals_3d", "إعدادات العرض 3D", "3D Visual Settings"))
			SheetControls.muted(v_lbl)
			_body.add_child(v_lbl)
			_body.add_child(v_ctrl)

	var back := _icon_btn("actions", _t("pause.back", "رجوع", "Back"), func():
		_view = "main"; _render(); _fit_card.call_deferred())
	back.theme_type_variation = "QuietButton"
	_body.add_child(back)

func _render_controls() -> void:
	_heading.text = _t("pause.controls", "دليل التحكم", "Controls")
	var info := SheetControls.label("")
	if _touch_controls:
		info.text = _t("pause.controls_touch",
			"• المس واستمر للسحب والحركة على الأرض.\n• زر A للتفاعل الأساسي، وزر B للاختيار الإضافي.\n• اسحب المكونات على الطاسة أو الكوباية، أو المسها مباشرة.\n• زر الرجوع يفتح القائمة أو يغلق النافذة الحالية.",
			"• Use the virtual pad to walk around.\n• Button A for primary action, B for secondary.\n• Drag ingredients onto pans/cups, or tap them directly.\n• Android Back closes the active modal or pauses.")
	else:
		info.text = _t("pause.controls_kb",
			"• WASD أو الأسهم: الحركة\n• E: التفاعل الأساسي\n• F: اختيار إضافي / كل واشرب\n• N: كشكول الحكايات\n• Esc: إغلاق النافذة أو إيقاف مؤقت\n• الطبخ: اسحب المكونات أو اضغط عليها مباشرة",
			"• WASD / Arrows: Move\n• E: Primary interaction\n• F: Secondary action / Eat & drink\n• N: Notebook\n• Esc: Close modal or Pause\n• Cooking: Drag & drop ingredients or click directly")
	_body.add_child(info)
	var back := _icon_btn("actions", _t("pause.back", "رجوع", "Back"), func():
		_view = "main"; _render(); _fit_card.call_deferred())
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
	exit_only.theme_type_variation = "DangerButton"
	_body.add_child(exit_only)
	var cancel := _icon_btn("close", _t("pause.cancel", "إلغاء", "Cancel"), func():
		_view = "main"; _render(); _fit_card.call_deferred())
	cancel.theme_type_variation = "QuietButton"
	_body.add_child(cancel)

func _add_slider(caption: String, initial: float, on_change: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_body.add_child(row)
	var lbl := SheetControls.label(caption)
	lbl.custom_minimum_size.x = 120
	row.add_child(lbl)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = initial
	slider.custom_minimum_size = Vector2(140, 44)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(v: float): on_change.call(v))
	row.add_child(slider)

func _icon_btn(icon_key: String, label_text: String, action: Callable) -> Button:
	var btn := UiText.button(label_text, action)
	btn.custom_minimum_size.y = 46
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.icon = CozyTheme.icon_texture(icon_key)
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	btn.expand_icon = true
	btn.add_theme_constant_override("icon_max_width", 22)
	return btn
