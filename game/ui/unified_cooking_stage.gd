class_name UnifiedCookingStage
extends Control
## Tactile 2D Dave-the-Diver style cooking mini-game canvas supporting 3 unified verbs:
##   1. "pour"   -> Hold & Release inside the Golden Sweet-Spot Band (Tea, Harira, Foul, Om Ali)
##   2. "rhythm" -> Tap / Space on glowing beat pips (Chopping, Pan, Shawarma, Shakshuka, Fattoush)
##   3. "timing" -> Stop & Pull inside the Golden Crisp Zone (Fryer, Oven, Taameya, Manakish, Brik)
## Styled with Stitch Tactile Game UI tokens (CozyTheme Dusk + Espresso Ink + Amber/Mint/Terracotta)
## and driven dynamically by RecipeLearning Craft-to-Quick Mastery profiles.

signal step_hit(sweet_spot: bool, combo: int)
signal dish_completed(dish: Dictionary, mastery_hits: int, quality_tier: int)

const SWEET_CENTER := 0.74
const DEFAULT_SWEET_WIDTH := 0.18

var _dish: Dictionary = {}
var _verb: String = "pour"
var _active: bool = false
var _completed: bool = false
var _elapsed: float = 0.0

# Craft-to-Quick Mastery Bridge dynamic difficulty parameters
var _mastery_profile: Dictionary = {}
var _mastery_tier: int = 0
var _sweet_min: float = 0.65
var _sweet_max: float = 0.83
var _speed_scale: float = 1.0
var _rhythm_window: float = 0.11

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
var _banner_color: Color = CozyTheme.AMBER
var _banner_timer: float = 0.0
var _sparkles: Array[Dictionary] = []
var _steam_phase: float = 0.0


func _init() -> void:
	custom_minimum_size = Vector2(460, 148)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL


func start_dish(dish: Dictionary, mastery_profile: Dictionary = {}) -> void:
	_dish = dish.duplicate(true)
	_verb = str(dish.get("verb", "pour"))
	_apply_mastery_profile(mastery_profile)
	_active = true
	_completed = false
	_elapsed = 0.0
	_level = 0.08 if _verb == "timing" else 0.0
	_holding = false
	_cursor = 0.10
	_cursor_dir = 1.0
	var beat_count := int(_mastery_profile.get("rhythm_beats", 3))
	if beat_count <= 2:
		_beats = [0.34, 0.68]
		_beat_cleared = [false, false]
	else:
		_beats = [0.24, 0.52, 0.78]
		_beat_cleared = [false, false, false]
	_rhythm_hits = 0
	_mastery_hits = 0
	_combo = 0
	_banner_text = ""
	_banner_timer = 0.0
	_sparkles.clear()
	queue_redraw()


func _apply_mastery_profile(profile: Dictionary) -> void:
	if profile.is_empty():
		_mastery_profile = RecipeLearning.default_craft_mastery_profile(1)
	else:
		_mastery_profile = profile.duplicate(true)
	_mastery_tier = clampi(int(_mastery_profile.get("tier", 0)), 0, 3)
	var width := clampf(float(_mastery_profile.get("sweet_spot_width", DEFAULT_SWEET_WIDTH)), 0.10, 0.38)
	var half_w := width * 0.5
	_sweet_min = clampf(SWEET_CENTER - half_w, 0.48, 0.72)
	_sweet_max = clampf(SWEET_CENTER + half_w, 0.78, 0.94)
	_speed_scale = clampf(float(_mastery_profile.get("speed_scale", 1.0)), 0.55, 1.35)
	_rhythm_window = clampf(float(_mastery_profile.get("rhythm_window", 0.11)), 0.07, 0.22)


func is_active() -> bool:
	return _active and not _completed


func current_verb() -> String:
	return _verb


func current_level() -> float:
	return _level


func mastery_tier() -> int:
	return _mastery_tier


func mastery_profile() -> Dictionary:
	return _mastery_profile.duplicate(true)


func sweet_spot_min() -> float:
	return _sweet_min


func sweet_spot_max() -> float:
	return _sweet_max


func sweet_spot_width() -> float:
	return _sweet_max - _sweet_min


func speed_scale() -> float:
	return _speed_scale


func beat_count() -> int:
	return _beats.size()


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
	var sweet := best_dist <= _rhythm_window
	var hit_limit := minf(0.24, _rhythm_window * 1.45)
	if best_dist <= hit_limit:
		_beat_cleared[best_idx] = true
		_rhythm_hits += 1
		if sweet:
			_mastery_hits += 1
			_combo += 1
			_spawn_feedback("✨ نَفَس حلو! x%d" % _combo if WorldDishCatalog.is_arabic() else "✨ Perfect Beat! x%d" % _combo, CozyTheme.AMBER, true)
			Haptics.medium()
		else:
			_combo = 0
			_spawn_feedback("جميل!" if WorldDishCatalog.is_arabic() else "Good!", CozyTheme.MINT, false)
			Haptics.light()
		step_hit.emit(sweet, _combo)
		if _rhythm_hits >= _beats.size():
			_finish_dish()
		queue_redraw()
		return true
	else:
		_combo = 0
		_spawn_feedback("قريب! حاول على النبضة" if WorldDishCatalog.is_arabic() else "Almost — tap on the glow!", CozyTheme.TERRACOTTA_HOVER, false)
		Haptics.denied()
		step_hit.emit(false, 0)
		queue_redraw()
		return false


func trigger_timing_pull() -> bool:
	if not is_active() or _verb != "timing":
		return false
	var sweet := _level >= _sweet_min and _level <= _sweet_max
	if sweet:
		_mastery_hits += 2
		_combo += 1
		_spawn_feedback("✨ قرمشة ذهبية! نَفَس حلو" if WorldDishCatalog.is_arabic() else "✨ Golden Crisp! Cozy Mastery", CozyTheme.AMBER, true)
		Haptics.medium()
	elif _level > _sweet_max:
		_spawn_feedback("اتحمر زيادة شوية" if WorldDishCatalog.is_arabic() else "A bit toasty!", CozyTheme.TERRACOTTA_HOVER, false)
		Haptics.denied()
	else:
		_mastery_hits += 1
		_spawn_feedback("تسوية هادية وجميلة" if WorldDishCatalog.is_arabic() else "Warm & ready!", CozyTheme.MINT, false)
		Haptics.light()
	step_hit.emit(sweet, _combo)
	_finish_dish()
	queue_redraw()
	return true


func _resolve_pour_release() -> void:
	if _level < 0.25:
		_spawn_feedback("كمّل صبّ شوية كمان" if WorldDishCatalog.is_arabic() else "Pour a little more!", CozyTheme.ON_AMBER_CONTAINER, false)
		return
	var sweet := _level >= _sweet_min and _level <= _sweet_max
	if sweet:
		_mastery_hits += 2
		_combo += 1
		_spawn_feedback("✨ صبّة معلم! نَفَس حلو" if WorldDishCatalog.is_arabic() else "✨ Master Pour! Cozy Mastery", CozyTheme.AMBER, true)
		Haptics.medium()
	elif _level > _sweet_max:
		_spawn_feedback("اتملت على الآخر!" if WorldDishCatalog.is_arabic() else "Brimming full!", CozyTheme.TERRACOTTA_HOVER, false)
		Haptics.denied()
	else:
		_mastery_hits += 1
		_spawn_feedback("مظبوطة!" if WorldDishCatalog.is_arabic() else "Nicely poured!", CozyTheme.MINT, false)
		Haptics.light()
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
				_level = minf(1.0, _level + delta * 0.48 * _speed_scale)
				if _level >= 0.99:
					_holding = false
					_resolve_pour_release()
		elif _verb == "rhythm":
			_cursor += _cursor_dir * delta * 0.72 * _speed_scale
			if _cursor >= 0.94:
				_cursor = 0.94
				_cursor_dir = -1.0
			elif _cursor <= 0.06:
				_cursor = 0.06
				_cursor_dir = 1.0
		elif _verb == "timing":
			_level = minf(1.0, _level + delta * 0.24 * _speed_scale)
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
	# Stitch Tactile Deep Corniche Dusk board + Espresso Ink 2px frame + 4px bottom lip
	draw_rect(r, CozyTheme.DUSK_SURFACE, true)
	draw_rect(Rect2(0.0, size.y - 4.0, size.x, 4.0), CozyTheme.ESPRESSO_INK, true)
	draw_rect(r.grow(-1.0), CozyTheme.ESPRESSO_INK, false, 2.0)

	# Subtle 16px Dusk dot-matrix texture inside stage
	var dot_col := Color(0.992, 0.957, 0.863, 0.05)
	var dy := 12.0
	while dy < size.y - 8.0:
		var dx := 14.0
		while dx < size.x - 10.0:
			draw_circle(Vector2(dx, dy), 1.1, dot_col)
			dx += 20.0
		dy += 20.0

	var accent := Color(_dish.get("color_hex", "#F2A93B"))
	var left_box := Rect2(14.0, 14.0, 118.0, size.y - 30.0)
	draw_rect(left_box, CozyTheme.DUSK_CONTAINER, true)
	draw_rect(Rect2(left_box.position.x, left_box.end.y - 3.0, left_box.size.x, 3.0), CozyTheme.ESPRESSO_INK, true)
	draw_rect(left_box, CozyTheme.ESPRESSO_INK, false, 2.0)
	draw_rect(left_box.grow(-3.0), Color(accent.r, accent.g, accent.b, 0.45), false, 1.5)

	# Stylized vessel / pan / fryer visual in left preview box
	_draw_vessel_art(left_box, accent)

	# Right side: unified tactile gauge
	var gauge_rect := Rect2(148.0, 42.0, maxf(180.0, size.x - 168.0), 42.0)
	if _verb == "pour":
		_draw_pour_gauge(gauge_rect, accent)
	elif _verb == "rhythm":
		_draw_rhythm_bar(gauge_rect, accent)
	else:
		_draw_timing_gauge(gauge_rect, accent)

	# Compact Craft-to-Quick telemetry caption above gauge (Space Mono + Readex)
	var mono := CozyTheme.mono_font()
	var disp := CozyTheme.display_font()
	if mono != null:
		var sweet_pct := int(round(sweet_spot_width() * 100.0))
		var metric := "ZONE %d%%  •  SPEED %.2fx" % [sweet_pct, _speed_scale]
		draw_string(mono, Vector2(gauge_rect.position.x, gauge_rect.position.y - 10.0), metric, HORIZONTAL_ALIGNMENT_LEFT, gauge_rect.size.x, 12, CozyTheme.DUSK_MUTED)

	# Feedback sparkles
	for sp in _sparkles:
		var a := clampf(float(sp.life) / 0.75, 0.0, 1.0)
		var c: Color = sp.color
		c.a = a
		draw_circle(sp.pos, 4.0 * a + 1.5, c)

	# Floating feedback banner in Readex Pro
	if _banner_timer > 0.0 and not _banner_text.is_empty():
		var font := disp if disp != null else ThemeDB.fallback_font
		if font != null:
			var fc := _banner_color
			fc.a = clampf(_banner_timer * 1.4, 0.0, 1.0)
			draw_string(font, Vector2(gauge_rect.position.x, gauge_rect.end.y + 32.0), _banner_text, HORIZONTAL_ALIGNMENT_LEFT, gauge_rect.size.x, 15, fc)


func _draw_vessel_art(box: Rect2, accent: Color) -> void:
	var cx := box.position.x + box.size.x * 0.5
	var base_y := box.end.y - 16.0
	if _verb == "pour":
		# Egyptian glass tea cup / soup bowl filling up
		var cup := Rect2(cx - 24.0, base_y - 56.0, 48.0, 54.0)
		draw_rect(cup, Color(CozyTheme.NILE_LIGHT.r, CozyTheme.NILE_LIGHT.g, CozyTheme.NILE_LIGHT.b, 0.16), true)
		var fill_h := clampf(_level, 0.0, 1.0) * (cup.size.y - 6.0)
		if fill_h > 1.0:
			draw_rect(Rect2(cup.position.x + 3.0, cup.end.y - 3.0 - fill_h, cup.size.x - 6.0, fill_h), accent, true)
		# Golden target band on the glass (reflects dynamic mastery width!)
		var y_top := cup.end.y - 3.0 - _sweet_max * (cup.size.y - 6.0)
		var y_bot := cup.end.y - 3.0 - _sweet_min * (cup.size.y - 6.0)
		draw_rect(Rect2(cup.position.x - 4.0, y_top, cup.size.x + 8.0, maxf(3.0, y_bot - y_top)), Color(CozyTheme.AMBER.r, CozyTheme.AMBER.g, CozyTheme.AMBER.b, 0.28), true)
		draw_line(Vector2(cup.position.x - 5.0, (y_top + y_bot) * 0.5), Vector2(cup.end.x + 5.0, (y_top + y_bot) * 0.5), CozyTheme.AMBER, 2.0)
		draw_rect(cup, CozyTheme.DUSK_TEXT, false, 2.0)
		if _holding:
			draw_line(Vector2(cx + 12.0, box.position.y + 8.0), Vector2(cx, cup.end.y - fill_h), accent.lightened(0.25), 4.0)
	elif _verb == "rhythm":
		# Skillet / chopping board with sizzle bounce
		var board := Rect2(cx - 38.0, base_y - 32.0, 76.0, 24.0)
		draw_rect(board, CozyTheme.PAPYRUS_HIGH, true)
		draw_rect(board, CozyTheme.ESPRESSO_INK, false, 2.0)
		var bob := sin(_elapsed * 12.0) * 3.0
		draw_circle(Vector2(cx - 12.0, board.position.y - 6.0 + bob), 9.0, accent)
		draw_circle(Vector2(cx + 10.0, board.position.y - 5.0 - bob), 8.0, accent.lightened(0.18))
	else:
		# Fryer / Oven golden glow
		var basket := Rect2(cx - 34.0, base_y - 42.0, 68.0, 36.0)
		var heat_col := CozyTheme.TERRACOTTA.lerp(CozyTheme.AMBER, clampf(_level, 0.0, 1.0))
		draw_rect(basket, CozyTheme.DUSK_LOW, true)
		draw_rect(basket.grow(-5.0), heat_col, true)
		draw_rect(basket, CozyTheme.ESPRESSO_INK, false, 2.0)

	# Rising cozy steam wisps
	for i in range(3):
		var sx := cx - 14.0 + float(i) * 14.0 + sin(_steam_phase + float(i) * 1.3) * 4.0
		var sy := box.position.y + 18.0 - fmod(_steam_phase * 7.0 + float(i) * 6.0, 14.0)
		draw_circle(Vector2(sx, sy), 3.0, Color(CozyTheme.IVORY.r, CozyTheme.IVORY.g, CozyTheme.IVORY.b, 0.35))


func _draw_pour_gauge(rect: Rect2, accent: Color) -> void:
	draw_rect(rect, CozyTheme.DUSK_LOW, true)
	# Golden sweet spot band (width dynamically controlled by Craft Mastery!)
	var s_rect := Rect2(rect.position.x + rect.size.x * _sweet_min, rect.position.y + 2.0, rect.size.x * (_sweet_max - _sweet_min), rect.size.y - 4.0)
	draw_rect(s_rect, Color(CozyTheme.AMBER.r, CozyTheme.AMBER.g, CozyTheme.AMBER.b, 0.36), true)
	draw_rect(s_rect, CozyTheme.ON_AMBER_CONTAINER, false, 2.0)
	# Fill bar
	var fill_w := clampf(_level, 0.0, 1.0) * rect.size.x
	if fill_w > 1.0:
		var in_sweet := _level >= _sweet_min and _level <= _sweet_max
		var fill_col := CozyTheme.MINT if in_sweet else accent.lightened(0.12)
		draw_rect(Rect2(rect.position.x + 2.0, rect.position.y + 7.0, maxf(1.0, fill_w - 4.0), rect.size.y - 14.0), fill_col, true)
	draw_rect(rect, CozyTheme.ESPRESSO_INK, false, 2.0)


func _draw_rhythm_bar(rect: Rect2, _accent: Color) -> void:
	draw_rect(rect, CozyTheme.DUSK_LOW, true)
	var win_px := rect.size.x * _rhythm_window
	for i in range(_beats.size()):
		var bx := rect.position.x + rect.size.x * _beats[i]
		var by := rect.position.y + rect.size.y * 0.5
		if _beat_cleared[i]:
			draw_circle(Vector2(bx, by), 12.0, CozyTheme.MINT)
			draw_circle(Vector2(bx, by), 12.0, CozyTheme.ESPRESSO_INK, false, 2.0)
		else:
			# Subtle mastery window indicator around each beat
			var w_rect := Rect2(bx - win_px * 0.5, rect.position.y + 4.0, win_px, rect.size.y - 8.0)
			draw_rect(w_rect, Color(CozyTheme.AMBER.r, CozyTheme.AMBER.g, CozyTheme.AMBER.b, 0.18), true)
			draw_circle(Vector2(bx, by), 11.0, CozyTheme.AMBER)
			draw_circle(Vector2(bx, by), 11.0, CozyTheme.ESPRESSO_INK, false, 2.0)
	# Sweeping cursor
	var cx := rect.position.x + rect.size.x * _cursor
	draw_line(Vector2(cx, rect.position.y - 5.0), Vector2(cx, rect.end.y + 5.0), CozyTheme.NILE_LIGHT, 4.0)
	draw_rect(rect, CozyTheme.ESPRESSO_INK, false, 2.0)


func _draw_timing_gauge(rect: Rect2, _accent: Color) -> void:
	draw_rect(rect, CozyTheme.DUSK_LOW, true)
	# Warm-up zone (Nile/Dusk) -> Golden crisp zone (Amber) -> Overdone zone (Terracotta)
	var z1 := Rect2(rect.position.x + 2.0, rect.position.y + 3.0, rect.size.x * _sweet_min - 2.0, rect.size.y - 6.0)
	var z2 := Rect2(rect.position.x + rect.size.x * _sweet_min, rect.position.y + 2.0, rect.size.x * (_sweet_max - _sweet_min), rect.size.y - 4.0)
	var z3 := Rect2(rect.position.x + rect.size.x * _sweet_max, rect.position.y + 3.0, maxf(0.0, rect.size.x * (1.0 - _sweet_max) - 2.0), rect.size.y - 6.0)
	draw_rect(z1, Color(CozyTheme.NILE.r, CozyTheme.NILE.g, CozyTheme.NILE.b, 0.48), true)
	draw_rect(z2, Color(CozyTheme.AMBER.r, CozyTheme.AMBER.g, CozyTheme.AMBER.b, 0.55), true)
	draw_rect(z3, Color(CozyTheme.TERRACOTTA.r, CozyTheme.TERRACOTTA.g, CozyTheme.TERRACOTTA.b, 0.55), true)
	draw_rect(z2, CozyTheme.ON_AMBER_CONTAINER, false, 2.0)
	# Moving crisp pointer
	var px := rect.position.x + rect.size.x * clampf(_level, 0.0, 1.0)
	draw_line(Vector2(px, rect.position.y - 5.0), Vector2(px, rect.end.y + 5.0), CozyTheme.IVORY, 4.0)
	draw_rect(rect, CozyTheme.ESPRESSO_INK, false, 2.0)
