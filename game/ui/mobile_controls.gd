class_name MobileControls
extends Control
## Native touch input, separate from gameplay. Captures only touches that start
## on its two control surfaces; other fingers remain available to world/UI.
## Styled in Stitch Deep Corniche Dusk + Amber Lantern + Espresso Ink (2px outline), strictly LTR.
signal action_requested(action: StringName)

const PAD_SIZE := 128.0
const ACTION_SIZE := Vector2(184, 60)
const MARGIN := 12.0
const DEAD_ZONE := 0.18
const ACTIONS := [&"interact_primary", &"interact_secondary", &"cancel"]
const LABELS := ["A", "B", "×"]
const RIPPLE_DURATION := 0.28

var _pad: Control
var _actions: Control
var _finger: int = -1
var _action_fingers: Dictionary = {}
var _direction: Vector2 = Vector2.ZERO
var available: Callable
var _enabled: bool = false
var _ripples: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	set_meta("pin_ltr", true)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(false)
	_pad = Control.new()
	_actions = Control.new()
	for surface in [_pad, _actions]:
		surface.layout_direction = Control.LAYOUT_DIRECTION_LTR
		surface.set_meta("pin_ltr", true)
		surface.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(surface)
		surface.gui_input.connect(func(_event): surface.accept_event())
	resized.connect(_layout)
	_layout()
	set_available(false)


func _layout() -> void:
	if not is_instance_valid(_pad):
		return
	reset()
	var safe := SheetControls.safe_area_insets(size)
	var left_m := maxf(MARGIN, float(safe.get("left", 0.0)) + 6.0)
	var right_m := maxf(MARGIN, float(safe.get("right", 0.0)) + 6.0)
	var bottom_m := maxf(MARGIN, float(safe.get("bottom", 0.0)) + 6.0)
	_pad.size = Vector2.ONE * PAD_SIZE
	_pad.position = Vector2(left_m, size.y - PAD_SIZE - bottom_m)
	_actions.size = ACTION_SIZE
	_actions.position = Vector2(size.x - ACTION_SIZE.x - right_m, size.y - ACTION_SIZE.y - bottom_m)
	queue_redraw()


func set_available(value: bool) -> void:
	# Physical control positions must not mirror when the UI locale changes.
	if layout_direction != Control.LAYOUT_DIRECTION_LTR or _pad.layout_direction != Control.LAYOUT_DIRECTION_LTR or _actions.layout_direction != Control.LAYOUT_DIRECTION_LTR:
		layout_direction = Control.LAYOUT_DIRECTION_LTR
		_pad.layout_direction = Control.LAYOUT_DIRECTION_LTR
		_actions.layout_direction = Control.LAYOUT_DIRECTION_LTR
		_layout()
	if _enabled == value and visible == value:
		return
	_enabled = value
	if not value:
		reset()
	visible = value


func reset() -> void:
	_finger = -1
	_action_fingers.clear()
	_direction = Vector2.ZERO
	_ripples.clear()
	set_process(false)
	queue_redraw()


func direction() -> Vector2:
	return _direction if _enabled and (not available.is_valid() or available.call()) else Vector2.ZERO


func _action_at(point: Vector2) -> int:
	if not _actions.get_global_rect().has_point(point):
		return -1
	return clampi(floori((point.x - _actions.get_global_rect().position.x) / (ACTION_SIZE.x / 3.0)), 0, 2)


func _spawn_ripple(local_pos: Vector2, max_radius: float) -> void:
	if UiJuice.is_reduced_motion():
		return
	_ripples.append({"pos": local_pos, "elapsed": 0.0, "max_r": max_radius})
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	if _ripples.is_empty():
		set_process(false)
		return
	var i := _ripples.size() - 1
	while i >= 0:
		_ripples[i].elapsed = float(_ripples[i].elapsed) + delta
		if float(_ripples[i].elapsed) >= RIPPLE_DURATION:
			_ripples.remove_at(i)
		i -= 1
	if _ripples.is_empty():
		set_process(false)
	queue_redraw()


func _steer(point: Vector2) -> void:
	var delta: Vector2 = (point - _pad.get_global_rect().get_center()) / (PAD_SIZE * 0.5)
	var magnitude := delta.length()
	_direction = Vector2.ZERO if magnitude < DEAD_ZONE else delta.normalized() * clampf((magnitude - DEAD_ZONE) / (1.0 - DEAD_ZONE), 0.0, 1.0)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not _enabled:
		return
	if available.is_valid() and not available.call():
		reset()
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if _finger == -1 and _pad.get_global_rect().has_point(event.position):
				_finger = event.index
				_steer(event.position)
				Haptics.light()
				_spawn_ripple(_pad.position + _pad.size * 0.5, PAD_SIZE * 0.56)
			else:
				var index := _action_at(event.position)
				if index < 0:
					return
				_action_fingers[event.index] = index
				Haptics.light()
				var cell := ACTION_SIZE.x / 3.0
				_spawn_ripple(_actions.position + Vector2(cell * (index + 0.5), ACTION_SIZE.y * 0.5), 34.0)
				queue_redraw()
			get_viewport().set_input_as_handled()
		elif event.index == _finger:
			_finger = -1
			_direction = Vector2.ZERO
			queue_redraw()
			get_viewport().set_input_as_handled()
		elif _action_fingers.has(event.index):
			var index: int = _action_fingers[event.index]
			_action_fingers.erase(event.index)
			queue_redraw()
			get_viewport().set_input_as_handled()
			if not event.canceled and _action_at(event.position) == index:
				action_requested.emit(ACTIONS[index])
	elif event is InputEventScreenDrag:
		if event.index == _finger:
			_steer(event.position)
			get_viewport().set_input_as_handled()
		elif _action_fingers.has(event.index):
			get_viewport().set_input_as_handled()


func _draw() -> void:
	if not is_instance_valid(_pad):
		return
	var ink := CozyTheme.ESPRESSO_INK
	var dusk_bg := Color(CozyTheme.DUSK_SURFACE.r, CozyTheme.DUSK_SURFACE.g, CozyTheme.DUSK_SURFACE.b, 0.80)
	var dusk_inner := Color(CozyTheme.DUSK_CONTAINER.r, CozyTheme.DUSK_CONTAINER.g, CozyTheme.DUSK_CONTAINER.b, 0.72)
	var amber := CozyTheme.AMBER
	var cream := CozyTheme.DUSK_TEXT

	# Virtual Joystick Pad (Deep Corniche Dusk + Espresso Ink 2px rim + bottom tactile lip)
	var center := _pad.position + _pad.size * 0.5
	var radius := PAD_SIZE * 0.5
	draw_circle(center + Vector2(0.0, 3.0), radius, Color(ink.r, ink.g, ink.b, 0.88))
	draw_circle(center, radius - 1.0, dusk_bg)
	draw_circle(center, radius * 0.62, dusk_inner)
	draw_arc(center, radius - 1.0, 0.0, TAU, 48, ink, 2.5, true)
	draw_arc(center, radius - 4.0, 0.0, TAU, 48, Color(amber.r, amber.g, amber.b, 0.30), 1.2, true)

	for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var aligned := _direction.dot(dir) > 0.35
		var chev_col := amber if aligned else Color(cream.r, cream.g, cream.b, 0.72)
		var tip: Vector2 = center + dir * radius * 0.82
		var side: Vector2 = dir.orthogonal() * 6.5
		draw_colored_polygon(PackedVector2Array([tip, tip - dir * 11.0 + side, tip - dir * 11.0 - side]), chev_col)

	# Tactile Amber Lantern Thumb Nub
	var nub_pos := center + _direction * radius * 0.50
	var nub_r := 18.0 if _finger == -1 else 16.5
	draw_circle(nub_pos + Vector2(0.0, 2.5), nub_r + 1.0, ink)
	draw_circle(nub_pos, nub_r, amber if _finger != -1 else Color(amber.r, amber.g, amber.b, 0.90))
	draw_arc(nub_pos, nub_r, 0.0, TAU, 32, ink, 2.0, true)
	draw_circle(nub_pos + Vector2(-4.5, -4.5), 4.0, Color(CozyTheme.ON_AMBER_CONTAINER.r, CozyTheme.ON_AMBER_CONTAINER.g, CozyTheme.ON_AMBER_CONTAINER.b, 0.55))

	# Action Buttons: A (Amber Lantern), B (Nile Teal), X (Terracotta) with press-scale squash 0.90
	var font: Font = CozyTheme.display_font()
	var cell := ACTION_SIZE.x / 3.0
	var fills := [
		Color(amber.r, amber.g, amber.b, 0.94),
		Color(CozyTheme.NILE.r, CozyTheme.NILE.g, CozyTheme.NILE.b, 0.92),
		Color(CozyTheme.TERRACOTTA.r, CozyTheme.TERRACOTTA.g, CozyTheme.TERRACOTTA.b, 0.92),
	]
	var active_fills := [
		CozyTheme.AMBER_PRESSED,
		CozyTheme.NILE_PRESSED,
		CozyTheme.TERRACOTTA_PRESSED,
	]
	var label_colors := [ink, Color.WHITE, CozyTheme.ON_TERRACOTTA]

	for i in ACTIONS.size():
		var base_pos := _actions.position + Vector2(cell * (i + 0.5), ACTION_SIZE.y * 0.5)
		var active := _action_fingers.values().has(i)
		var scale_f := 0.90 if active else 1.0
		var r := 26.5 * scale_f
		var pos := base_pos + Vector2(0.0, 2.0 if active else 0.0)
		var lip := 1.5 if active else 3.5
		draw_circle(pos + Vector2(0.0, lip), r + 0.8, ink)
		draw_circle(pos, r, active_fills[i] if active else fills[i])
		draw_arc(pos, r, 0.0, TAU, 36, ink, 2.2, true)
		var label_str: String = LABELS[i]
		var fs := int(round(20.0 * scale_f))
		var width := font.get_string_size(label_str, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, pos + Vector2(-width * 0.5, float(fs) * 0.36), label_str, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, label_colors[i])

	# Soft brass expanding touch-ripple rings
	for rip in _ripples:
		var t := clampf(float(rip.elapsed) / RIPPLE_DURATION, 0.0, 1.0)
		var eased := 1.0 - pow(1.0 - t, 2.0)
		var rr := lerpf(16.0, float(rip.max_r), eased)
		var alpha := (1.0 - t) * 0.55
		draw_arc(rip.pos as Vector2, rr, 0.0, TAU, 36, Color(amber.r, amber.g, amber.b, alpha), 2.5 * (1.0 - t * 0.5), true)
