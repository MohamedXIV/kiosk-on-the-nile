class_name UiText
extends RefCounted
var data: Dictionary

static var _ui_juice_checked: bool = false
static var _ui_juice_script: GDScript = null

static func attach_juice(control: BaseButton, tone: StringName = &"default") -> void:
	if control == null:
		return
	control.set_meta(&"_ui_juice_tone", tone)
	if not _ui_juice_checked:
		_ui_juice_checked = true
		if ResourceLoader.exists("res://game/presentation/ui_juice.gd"):
			_ui_juice_script = load("res://game/presentation/ui_juice.gd") as GDScript
	if _ui_juice_script != null and _ui_juice_script.has_method("attach_button"):
		_ui_juice_script.call("attach_button", control, tone)

func _init(source: Dictionary) -> void:
	data = source.duplicate(true)

func text(key: String, values: Dictionary = {}) -> String:
	var context := values.duplicate()
	if data.has("input"):
		context.merge({"primary_key": data.input.interact_primary[0], "secondary_key": data.input.interact_secondary[0], "notebook_key": data.input.notebook[0], "move_keys": " / ".join([data.input.move_up[0], data.input.move_left[0], data.input.move_down[0], data.input.move_right[0]])}, false)
	return localized("ui." + key, context, str(data.get(key, key)).format(context))

func outcome(result: ActionResult) -> String:
	if result.ok:
		return text("saved") if result.details.get("saved", false) else text("success")
	var source := str(data.get("errors", {}).get(str(result.message_key), text("save_failed") if result.code == ActionResult.Code.IO_ERROR else text("action_unavailable")))
	return LocaleService.current.source_text("ui.error." + str(result.message_key), source) if LocaleService.current else source

func make_theme() -> Theme:
	return CozyTheme.make()

static func label(value: String = "") -> Label:
	var control := Label.new()
	control.text = value
	control.text_direction = Control.TEXT_DIRECTION_AUTO
	control.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	control.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return control

static func button(value: String, callback: Callable) -> Button:
	var control := Button.new()
	control.text = value
	control.text_direction = Control.TEXT_DIRECTION_AUTO
	control.focus_mode = Control.FOCUS_ALL
	var min_h := 48.0 if OS.has_feature("mobile") else 44.0
	control.custom_minimum_size = Vector2(96, min_h)
	control.alignment = HORIZONTAL_ALIGNMENT_CENTER
	control.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	control.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	control.pressed.connect(callback)
	attach_juice(control, &"default")
	return control

## Icon-only buttons need to align with the painted face, independently of
## the font baseline and the bottom lip. A passive child preserves the
## real native Button, keyboard focus, tooltip and pressed signal.
const BUTTON_FACE_CENTER_Y := -1.5
static func center_button_icon(button: Button, texture: Texture2D, extent: float = 24.0) -> TextureRect:
	var image := TextureRect.new()
	image.name = "CenteredIcon"
	image.texture = texture
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	image.offset_left = -extent * 0.5
	image.offset_right = extent * 0.5
	image.offset_top = -extent * 0.5 + BUTTON_FACE_CENTER_Y
	image.offset_bottom = extent * 0.5 + BUTTON_FACE_CENTER_Y
	return image

static func localized(id: String, args: Dictionary = {}, fallback: String = "") -> String:
	return LocaleService.current.text(id, args, fallback) if LocaleService.current != null else fallback

func key_label(key: String, args: Dictionary = {}) -> Label:
	var control := UiText.label(text(key, args))
	bind_control(control, "ui." + key, args)
	return control

func key_button(key: String, callback: Callable, args: Dictionary = {}) -> Button:
	var control := UiText.button(text(key, args), callback)
	bind_control(control, "ui." + key, args)
	return control

static func bind_control(control: Control, id: String, args: Dictionary = {}) -> void:
	control.set_meta("text_ref", id)
	control.set_meta("text_args", args.duplicate(true))
	control.set_meta("source_fallback", control.get("text"))
	control.set("text", localized(id, args, str(control.get("text"))))

static func refresh_tree(root: Node) -> void:
	if root is Control:
		if not root.has_meta("pin_ltr"):
			root.layout_direction = Control.LAYOUT_DIRECTION_RTL if LocaleService.current.rtl() else Control.LAYOUT_DIRECTION_LTR
		if root is Label or root is Button or root is RichTextLabel:
			root.text_direction = Control.TEXT_DIRECTION_AUTO
		if root is Label:
			if root.has_meta("centered"):
				root.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			elif not root.has_meta("preserve_alignment"):
				root.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		if root.has_meta("text_ref"):
			root.set("text", localized(str(root.get_meta("text_ref")), root.get_meta("text_args", {}), str(root.get_meta("source_fallback", ""))))
		if root is OptionButton and root.has_meta("locale_picker"):
			root.select(0 if LocaleService.current.rtl() else 1)
	for child in root.get_children():
		refresh_tree(child)
