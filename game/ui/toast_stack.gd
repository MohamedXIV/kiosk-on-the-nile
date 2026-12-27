class_name ToastStack
extends VBoxContainer
## Compact animated notification stack (up to 3 shrink-to-content pills).
## Preserves show_message(value, icon_key) and duration compatibility.
const MAX_VISIBLE := 3
const MAX_WIDTH := 440.0
const FADE_IN_SECONDS := 0.18
const FADE_OUT_SECONDS := 0.25

var duration: float = 3.0
var text: String = ""
var _entries: Array[Dictionary] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override("separation", 6)

func show_message(value: String, icon_key: String = "") -> void:
	var trimmed := value.strip_edges()
	if trimmed.is_empty():
		return
	text = trimmed
	# Deduplicate identical topmost message by refreshing its timer
	if not _entries.is_empty() and str(_entries[-1].text) == trimmed:
		_entries[-1].remaining = duration
		_entries[-1].fading = false
		var top_pill: Control = _entries[-1].pill
		if is_instance_valid(top_pill):
			top_pill.modulate.a = 1.0
		show()
		return
	while _entries.size() >= MAX_VISIBLE:
		_remove_entry(0)
	var pill := PanelContainer.new()
	pill.theme_type_variation = "ToastPill"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 7)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	pill.add_child(row)
	if not icon_key.is_empty():
		row.add_child(CozyTheme.pixel_icon(icon_key, 18.0))
	var label := Label.new()
	label.text = trimmed
	label.text_direction = Control.TEXT_DIRECTION_AUTO
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_meta("centered", true)
	label.add_theme_color_override("font_color", CozyTheme.IVORY)
	label.add_theme_font_size_override("font_size", 14)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var max_w := minf(MAX_WIDTH, maxf(180.0, get_viewport_rect().size.x * 0.72))
	var font := label.get_theme_default_font()
	var text_w := font.get_string_size(trimmed, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x if font != null else trimmed.length() * 8.0
	if text_w > max_w - 40.0:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = max_w - 40.0
	row.add_child(label)
	pill.modulate.a = 0.0
	add_child(pill)
	var entry := {"pill": pill, "text": trimmed, "remaining": duration, "fading": false}
	_entries.append(entry)
	show()
	if is_inside_tree():
		var tween := create_tween()
		tween.tween_property(pill, "modulate:a", 1.0, FADE_IN_SECONDS)
	else:
		pill.modulate.a = 1.0

func _process(delta: float) -> void:
	var idx := _entries.size() - 1
	while idx >= 0:
		var entry: Dictionary = _entries[idx]
		entry.remaining = float(entry.remaining) - delta
		if float(entry.remaining) <= 0.0 and not bool(entry.fading):
			entry.fading = true
			var pill: Control = entry.pill
			if is_instance_valid(pill) and is_inside_tree():
				var tween := create_tween()
				tween.tween_property(pill, "modulate:a", 0.0, FADE_OUT_SECONDS)
				tween.finished.connect(func(): _remove_pill(pill))
			else:
				_remove_entry(idx)
		idx -= 1
	visible = not _entries.is_empty()

func _remove_pill(pill: Control) -> void:
	for i in range(_entries.size()):
		if _entries[i].pill == pill:
			_remove_entry(i)
			return
	if is_instance_valid(pill):
		pill.queue_free()

func _remove_entry(index: int) -> void:
	if index < 0 or index >= _entries.size():
		return
	var pill: Control = _entries[index].pill
	_entries.remove_at(index)
	if is_instance_valid(pill):
		if pill.get_parent() == self:
			remove_child(pill)
		pill.queue_free()
	if _entries.is_empty():
		hide()

func clear_all() -> void:
	while not _entries.is_empty():
		_remove_entry(_entries.size() - 1)
