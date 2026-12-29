class_name UnifiedCookingStage
extends Control
## Tactile 2D Dave-the-Diver style cooking mini-game canvas supporting 3 unified verbs:
##   1. "pour"   -> Hold & Release inside the Golden Sweet-Spot Band (Tea, Harira, Foul, Om Ali)
##   2. "rhythm" -> Tap / Space on glowing beat pips (Chopping, Pan, Shawarma, Shakshuka, Fattoush)
##   3. "timing" -> Stop & Pull inside the Golden Crisp Zone (Fryer, Oven, Taameya, Manakish, Brik)

signal step_hit(sweet_spot: bool, combo: int)
signal dish_completed(dish: Dictionary, mastery_hits: int, quality_tier: int)

const SWEET_MIN := 0.66
const SWEET_MAX := 0.86

var _dish: Dictionary = {}
var _verb: String = "pour"
var _active: bool = false
var _completed: bool = false
var _elapsed: float = 0.0

# Pour / Timing progress (0..1)
var _level: float = 0.0
var _holding: bool = false

# Rhythm state
var _cursor: float = 0.0
var _cursor_dir: float = 1.0
var _beats: Array[float] = [0.24, 0.52, 0.78]
var _beat_cleared: Array[bool] = [false, false, false]
var _rhythm_hits: int = 0

# Feedback & juice
var _mastery_hits: int = 0
var _combo: int = 0
var _banner_text: String = ""
var _banner_color: Color = Color(0.98, 0.84, 0.36)
var _banner_timer: float = 0.0
var _sparkles: Array[Dictionary] = []
var _steam_phase: float = 0.0


func _init() -> void:
	custom_minimum_size = Vector2(460, 152)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL


func start_dish(dish: Dictionary) -> void:
	_dish = dish.duplicate(true)
	_verb = str(dish.get("verb", "pour"))
	_active = true
	_completed = false
	_elapsed = 0.0
	_level = 0.08 if _verb == "timing" else 0.0
	_holding = false
	_cursor = 0.12
	_cursor_dir = 1.0
	_beats = [0.24, 0.52, 0.78]
	_beat_cleared = [false, false, false]
	_rhythm_hits = 0
	_mastery_hits = 0
	_combo = 0
	_banner_text = ""
	_banner_timer = 0.0
	_sparkles.clear()
	queue_redraw()


func is_active() -> bool:
	return _active and not _completed


func current_verb() -> String:
	return _verb


func current_level() -> float:
	return _level


func set_holding(pressed: bool) -> void:
	if not is_active():
		return
	if _verb == "pour":
		if pressed:
			_holding = true
		elif _holding:
			_holding = false
			_resolve_pour_release()
	elif pressed:
		if _verb == "rhythm":
			trigger_rhythm_tap()
		elif _verb == "timing":
			trigger_timing_pull()
	queue_redraw()


func trigger_rhythm_tap() -> bool:
	if not is_active() or _verb != "rhythm":
		return false
	var best_idx := -1
	var best_dist := 99.0
	for i in range(_beats.size()):
		if _beat_cleared[i]:
			continue
		var d := absf(_cursor - _beats[i])
		if d < best_dist:
			best_dist = d
			best_idx = i
	if best_idx == -1:
		return false
	var sweet := best_dist <= 0.11
	if best_dist <= 0.22:
		_beat_cleared[best_idx] = true
		_rhythm_hits += 1
		if sweet:
			_mastery_hits += 1
			_combo += 1
			_spawn_feedback("✨ نَفَس حلو! x%d" % _combo if WorldDishCatalog.is_arabic() else "✨ Perfect Beat! x%d" % _combo, Color(1.0, 0.86, 0.34), true)
		else:
			_combo = 0
			_spawn_feedback("جميل!" if WorldDishCatalog.is_arabic() else "Good!", Color(0.76, 0.92, 0.65), false)
		step_hit.emit(sweet, _combo)
		if _rhythm_hits >= _beats.size():
			_finish_dish()
		queue_redraw()
		return true
	else:
		_combo = 0
		_spawn_feedback("قريب! حاول على النبضة" if WorldDishCatalog.is_arabic() else "Almost — tap on the glow!", Color(0.95, 0.62, 0.45), false)
		step_hit.emit(false, 0)
		queue_redraw()
		return false


func trigger_timing_pull() -> bool:
	if not is_active() or _verb != "timing":
		return false
	var sweet := _level >= SWEET_MIN and _level <= SWEET_MAX
	if sweet:
		_mastery_hits += 2
		_combo += 1
		_spawn_feedback("✨ قرمشة ذهبية! نَفَس حلو" if WorldDishCatalog.is_arabic() else "✨ Golden Crisp! Cozy Mastery", Color(1.0, 0.86, 0.34), true)
	elif _level > SWEET_MAX:
		_spawn_feedback("اتحمر زيادة شوية" if WorldDishCatalog.is_arabic() else "A bit toasty!", Color(0.94, 0.56, 0.38), false)
	else:
		_mastery_hits += 1
		_spawn_feedback("تسوية هادية وجميلة" if WorldDishCatalog.is_arabic() else "Warm & ready!", Color(0.82, 0.92, 0.68), false)
	step_hit.emit(sweet, _combo)
	_finish_dish()
	queue_redraw()
	return true


func _resolve_pour_release() -> void:
	if _level < 0.28:
		_spawn_feedback("كمّل صبّ شوية كمان" if WorldDishCatalog.is_arabic() else "Pour a little more!", Color(0.92, 0.78, 0.52), false)
		return
	var sweet := _level >= SWEET_MIN and _level <= SWEET_MAX
	if sweet:
		_mastery_hits += 2
		_combo += 1
		_spawn_feedback("✨ صبّة معلم! نَفَس حلو" if WorldDishCatalog.is_arabic() else "✨ Master Pour! Cozy Mastery", Color(1.0, 0.86, 0.34), true)
	elif _level > SWEET_MAX:
		_spawn_feedback("اتملت على الآخر!" if WorldDishCatalog.is_arabic() else "Brimming full!", Color(0.95, 0.62, 0.42), false)
	else:
		_mastery_hits += 1
		_spawn_feedback("مظبوطة!" if WorldDishCatalog.is_arabic() else "Nicely poured!", Color(0.80, 0.92, 0.68), false)
	step_hit.emit(sweet, _combo)
	_finish_dish()


func _finish_dish() -> void:
	_completed = true
	_active = false
	_holding = false
	var tier := 3 if _mastery_hits >= 2 else (2 if _mastery_hits >= 1 else 1)
	dish_completed.emit(_dish.duplicate(true), _mastery_hits, tier)


func _spawn_feedback(msg: String, col: Color, burst: bool) -> void:
	_banner_text = msg
	_banner_color = col
	_banner_timer = 1.6
	if burst:
		var center := size * 0.5
		for i in range(10):
			var ang := float(i) * TAU / 10.0 + _elapsed
			_sparkles.append({
				"pos": center + Vector2(cos(ang) * 18.0, sin(ang) * 10.0),
				"vel": Vector2(cos(ang) * 65.0, sin(ang) * 45.0 - 25.0),
				"life": 0.75,
				"color": col,
			})


func _process(delta: float) -> void:
	step_sim(delta)


func step_sim(delta: float) -> void:
	_elapsed += delta
	_steam_phase += delta * 2.4
	if _banner_timer > 0.0:
		_banner_timer = maxf(0.0, _banner_timer - delta)
	var alive: Array[Dictionary] = []
	for sp in _sparkles:
		sp.life = float(sp.life) - delta
		if float(sp.life) > 0.0:
			sp.pos = (sp.pos as Vector2) + (sp.vel as Vector2) * delta
			alive.append(sp)
	_sparkles = alive

	if is_active():
		if _verb == "pour":
			if _holding:
				_level = minf(1.0, _level + delta * 0.48)
				if _level >= 0.99:
					_holding = false
					_resolve_pour_release()
		elif _verb == "rhythm":
			_cursor += _cursor_dir * delta * 0.72
			if _cursor >= 0.94:
				_cursor = 0.94
				_cursor_dir = -1.0
			elif _cursor <= 0.06:
				_cursor = 0.06
				_cursor_dir = 1.0
		elif _verb == "timing":
			_level = minf(1.0, _level + delta * 0.24)
			if _level >= 0.99:
				trigger_timing_pull()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not is_active():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		set_holding(event.pressed)
		accept_event()
	elif event is InputEventScreenTouch:
		set_holding(event.pressed)
		accept_event()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	# Warm Cairo terracotta/brass workbench backdrop
	draw_rect(r, Color(0.16, 0.12, 0.09, 0.94), true)
	draw_rect(r.grow(-2.0), Color(0.58, 0.43, 0.26, 0.65), false, 2.0)

	var accent := Color(_dish.get("color_hex", "#D98A3C"))
	var left_box := Rect2(14.0, 14.0, 118.0, size.y - 28.0)
	draw_rect(left_box, Color(0.22, 0.17, 0.12, 0.95), true)
	draw_rect(left_box, accent.lightened(0.15), false, 2.0)

	# Stylized vessel / pan / fryer visual in left preview box
	_draw_vessel_art(left_box, accent)

	# Right side: unified tactile gauge
	var gauge_rect := Rect2(148.0, 44.0, maxf(180.0, size.x - 168.0), 40.0)
	if _verb == "pour":
		_draw_pour_gauge(gauge_rect, accent)
	elif _verb == "rhythm":
		_draw_rhythm_bar(gauge_rect, accent)
	else:
		_draw_timing_gauge(gauge_rect, accent)

	# Feedback sparkles
	for sp in _sparkles:
		var a := clampf(float(sp.life) / 0.75, 0.0, 1.0)
		var c: Color = sp.color
		c.a = a
		draw_circle(sp.pos, 4.0 * a + 1.5, c)

	# Floating feedback banner
	if _banner_timer > 0.0 and not _banner_text.is_empty():
		var font := ThemeDB.fallback_font
		if font != null:
			var fc := _banner_color
			fc.a = clampf(_banner_timer * 1.4, 0.0, 1.0)
			draw_string(font, Vector2(gauge_rect.position.x, gauge_rect.end.y + 34.0), _banner_text, HORIZONTAL_ALIGNMENT_LEFT, gauge_rect.size.x, 16, fc)


func _draw_vessel_art(box: Rect2, accent: Color) -> void:
	var cx := box.position.x + box.size.x * 0.5
	var base_y := box.end.y - 18.0
	if _verb == "pour":
		# Egyptian glass tea cup / soup bowl filling up
		var cup := Rect2(cx - 24.0, base_y - 58.0, 48.0, 56.0)
		draw_rect(cup, Color(0.84, 0.90, 0.94, 0.22), true)
		var fill_h := clampf(_level, 0.0, 1.0) * (cup.size.y - 6.0)
		if fill_h > 1.0:
			draw_rect(Rect2(cup.position.x + 3.0, cup.end.y - 3.0 - fill_h, cup.size.x - 6.0, fill_h), accent, true)
		# Golden target line on the glass
		var sweet_y := cup.end.y - 3.0 - ((SWEET_MIN + SWEET_MAX) * 0.5) * (cup.size.y - 6.0)
		draw_line(Vector2(cup.position.x - 5.0, sweet_y), Vector2(cup.end.x + 5.0, sweet_y), Color(1.0, 0.85, 0.30, 0.95), 2.0)
		draw_rect(cup, Color(0.92, 0.94, 0.96, 0.85), false, 2.0)
		if _holding:
			draw_line(Vector2(cx + 12.0, box.position.y + 8.0), Vector2(cx, cup.end.y - fill_h), accent.lightened(0.25), 4.0)
	elif _verb == "rhythm":
		# Skillet / chopping board with sizzle bounce
		var board := Rect2(cx - 38.0, base_y - 34.0, 76.0, 26.0)
		draw_rect(board, Color(0.54, 0.37, 0.22), true)
		draw_rect(board, Color(0.84, 0.68, 0.44), false, 2.0)
		var bob := sin(_elapsed * 12.0) * 3.0
		draw_circle(Vector2(cx - 12.0, board.position.y - 6.0 + bob), 9.0, accent)
		draw_circle(Vector2(cx + 10.0, board.position.y - 5.0 - bob), 8.0, accent.lightened(0.18))
	else:
		# Fryer / Oven golden glow
		var basket := Rect2(cx - 34.0, base_y - 44.0, 68.0, 38.0)
		var heat_col := Color(0.85, 0.45, 0.16).lerp(Color(1.0, 0.82, 0.28), clampf(_level, 0.0, 1.0))
		draw_rect(basket, Color(0.28, 0.24, 0.22), true)
		draw_rect(basket.grow(-5.0), heat_col, true)
		draw_rect(basket, Color(0.86, 0.78, 0.65), false, 2.0)

	# Rising cozy steam wisps
	for i in range(3):
		var sx := cx - 14.0 + float(i) * 14.0 + sin(_steam_phase + float(i) * 1.3) * 4.0
		var sy := box.position.y + 18.0 - fmod(_steam_phase * 7.0 + float(i) * 6.0, 14.0)
		draw_circle(Vector2(sx, sy), 3.0, Color(1.0, 0.96, 0.88, 0.35))


func _draw_pour_gauge(rect: Rect2, accent: Color) -> void:
	draw_rect(rect, Color(0.10, 0.08, 0.06, 0.95), true)
	# Golden sweet spot band
	var s_rect := Rect2(rect.position.x + rect.size.x * SWEET_MIN, rect.position.y + 2.0, rect.size.x * (SWEET_MAX - SWEET_MIN), rect.size.y - 4.0)
	draw_rect(s_rect, Color(1.0, 0.82, 0.26, 0.34), true)
	draw_rect(s_rect, Color(1.0, 0.86, 0.34, 0.95), false, 2.0)
	# Fill bar
	var fill_w := clampf(_level, 0.0, 1.0) * rect.size.x
	if fill_w > 1.0:
		draw_rect(Rect2(rect.position.x, rect.position.y + 6.0, fill_w, rect.size.y - 12.0), accent.lightened(0.15), true)
	draw_rect(rect, Color(0.74, 0.58, 0.38), false, 2.0)


func _draw_rhythm_bar(rect: Rect2, accent: Color) -> void:
	draw_rect(rect, Color(0.10, 0.08, 0.06, 0.95), true)
	for i in range(_beats.size()):
		var bx := rect.position.x + rect.size.x * _beats[i]
		var by := rect.position.y + rect.size.y * 0.5
		if _beat_cleared[i]:
			draw_circle(Vector2(bx, by), 11.0, Color(0.45, 0.86, 0.52, 0.88))
		else:
			draw_circle(Vector2(bx, by), 13.0, Color(1.0, 0.84, 0.32, 0.32))
			draw_circle(Vector2(bx, by), 8.0, Color(1.0, 0.86, 0.36, 0.95))
	# Sweeping cursor
	var cx := rect.position.x + rect.size.x * _cursor
	draw_line(Vector2(cx, rect.position.y - 5.0), Vector2(cx, rect.end.y + 5.0), accent.lightened(0.45), 4.0)
	draw_rect(rect, Color(0.74, 0.58, 0.38), false, 2.0)


func _draw_timing_gauge(rect: Rect2, _accent: Color) -> void:
	draw_rect(rect, Color(0.10, 0.08, 0.06, 0.95), true)
	# Warm-up zone -> Golden crisp zone -> Overdone zone
	var z1 := Rect2(rect.position.x, rect.position.y + 3.0, rect.size.x * SWEET_MIN, rect.size.y - 6.0)
	var z2 := Rect2(rect.position.x + rect.size.x * SWEET_MIN, rect.position.y + 2.0, rect.size.x * (SWEET_MAX - SWEET_MIN), rect.size.y - 4.0)
	var z3 := Rect2(rect.position.x + rect.size.x * SWEET_MAX, rect.position.y + 3.0, rect.size.x * (1.0 - SWEET_MAX), rect.size.y - 6.0)
	draw_rect(z1, Color(0.42, 0.30, 0.18, 0.55), true)
	draw_rect(z2, Color(1.0, 0.82, 0.24, 0.48), true)
	draw_rect(z3, Color(0.72, 0.24, 0.16, 0.45), true)
	draw_rect(z2, Color(1.0, 0.88, 0.36, 0.95), false, 2.0)
	# Moving crisp pointer
	var px := rect.position.x + rect.size.x * clampf(_level, 0.0, 1.0)
	draw_line(Vector2(px, rect.position.y - 5.0), Vector2(px, rect.end.y + 5.0), Color(1.0, 0.97, 0.88), 4.0)
	draw_rect(rect, Color(0.74, 0.58, 0.38), false, 2.0)
