class_name CookingFeedbackSurface
extends Control
## Ephemeral tactile presentation layer backed by Aseprite pixel-art station sprites.
## No simulation clocks, inventory, or input ownership.
signal feedback_started(kind: String)

const STATIONS_ATLAS = preload("res://assets/ui/pixel/cooking_stations_pixel.png")
const MANIFEST_PATH := "res://assets/ui/pixel/pixel_atlas_manifest.json"
const PULSE_SECONDS := 0.36
const MASTERY_SECONDS := 0.55
const REDRAW_INTERVAL := 1.0 / 30.0

static var _station_regions: Dictionary = {}
static var _manifest_loaded: bool = false

var feedback_kind := ""
var feedback_subject := ""
var feedback_remaining := 0.0
var mastery_remaining := 0.0
var mastery_pos := Vector2.ZERO
var ambient_heat := false
var ambient_phase := 0.0
var drop_highlight := false
var _redraw_elapsed := 0.0

static func _ensure_manifest() -> void:
	if _manifest_loaded:
		return
	_manifest_loaded = true
	if not FileAccess.file_exists(MANIFEST_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	if parsed is Dictionary:
		var stations: Dictionary = parsed.get("stations", {})
		for k in stations:
			var arr: Array = stations[k]
			if arr.size() == 4:
				_station_regions[str(k)] = Rect2(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3]))

static func station_region(key: String) -> Rect2:
	_ensure_manifest()
	return _station_regions.get(key, Rect2())

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visibility_changed.connect(_sync_feedback_processing)
	_sync_feedback_processing()

func _exit_tree() -> void:
	_clear_transient_feedback()
	set_process(false)

func _clear_transient_feedback() -> void:
	feedback_kind = ""
	feedback_subject = ""
	feedback_remaining = 0.0
	mastery_remaining = 0.0
	ambient_phase = 0.0
	_redraw_elapsed = 0.0

func pulse(kind: String, subject: String = "") -> void:
	if not is_visible_in_tree() or is_queued_for_deletion():
		return
	feedback_kind = kind
	feedback_subject = subject
	feedback_remaining = PULSE_SECONDS
	_redraw_elapsed = 0.0
	queue_redraw()
	_sync_feedback_processing()
	if kind in ["cut", "stir", "add", "sizzle", "measure", "fry", "oven_ding"]:
		Haptics.light()
	elif kind == "clink":
		Haptics.medium()
	feedback_started.emit(kind)

func pulse_mastery(at_position: Vector2 = Vector2(-1, -1)) -> void:
	if not is_visible_in_tree() or is_queued_for_deletion():
		return
	mastery_remaining = MASTERY_SECONDS
	mastery_pos = at_position if at_position.x >= 0.0 else size * 0.5
	_redraw_elapsed = 0.0
	queue_redraw()
	_sync_feedback_processing()
	Haptics.medium()
	feedback_started.emit("mastery")

func set_ambient_heat(enabled: bool) -> void:
	if enabled == ambient_heat:
		return
	ambient_heat = enabled
	ambient_phase = 0.0
	queue_redraw()
	_sync_feedback_processing()

func set_drop_highlight(enabled: bool) -> void:
	if drop_highlight == enabled:
		return
	drop_highlight = enabled
	queue_redraw()

func _sync_feedback_processing() -> void:
	if not is_visible_in_tree():
		_clear_transient_feedback()
	set_process(is_visible_in_tree() and (ambient_heat or feedback_remaining > 0.0 or mastery_remaining > 0.0))

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		_sync_feedback_processing()
		return
	var had_pulse := feedback_remaining > 0.0 or mastery_remaining > 0.0
	feedback_remaining = maxf(0.0, feedback_remaining - delta)
	mastery_remaining = maxf(0.0, mastery_remaining - delta)
	if ambient_heat:
		ambient_phase = fposmod(ambient_phase + delta, 2.0)
	_redraw_elapsed += delta
	if had_pulse and feedback_remaining == 0.0 and mastery_remaining == 0.0:
		feedback_kind = ""
		feedback_subject = ""
		queue_redraw()
	elif _redraw_elapsed >= REDRAW_INTERVAL:
		_redraw_elapsed = fposmod(_redraw_elapsed, REDRAW_INTERVAL)
		queue_redraw()
	if not ambient_heat and feedback_remaining == 0.0 and mastery_remaining == 0.0:
		set_process(false)

func pulse_fraction(kind: String) -> float:
	return feedback_remaining / PULSE_SECONDS if feedback_kind == kind else 0.0

func mastery_fraction() -> float:
	return mastery_remaining / MASTERY_SECONDS

func draw_station_sprite(key: String, target: Rect2, modulate: Color = Color.WHITE) -> void:
	var reg := station_region(key)
	if reg.size.x > 0.0:
		draw_texture_rect_region(STATIONS_ATLAS, target, reg, modulate)

func draw_flame(target: Rect2, level: String) -> void:
	if level == "off" or level.is_empty():
		return
	var frame := "0" if fposmod(ambient_phase * 5.0, 2.0) < 1.0 else "1"
	var sprite_key := "flame_%s_%s" % [level if level in ["low", "med", "high"] else ("med" if level == "medium" else "low"), frame]
	draw_station_sprite(sprite_key, target)

func draw_stage_border(surface_size: Vector2) -> void:
	if surface_size.x <= 2.0 or surface_size.y <= 2.0:
		return
	# Crisp Stitch Espresso Ink (#201B0C) frame + subtle bottom bevel lip (zero allocations)
	var outer := Rect2(Vector2.ZERO, surface_size)
	draw_rect(outer, CozyTheme.ESPRESSO_INK, false, 2.5)
	draw_line(Vector2(1.0, surface_size.y - 2.0), Vector2(surface_size.x - 1.0, surface_size.y - 2.0), CozyTheme.ESPRESSO_INK, 3.0)
	draw_rect(Rect2(Vector2(2.5, 2.5), surface_size - Vector2(5.0, 6.0)), Color(CozyTheme.PAPYRUS.r, CozyTheme.PAPYRUS.g, CozyTheme.PAPYRUS.b, 0.22), false, 1.0)

func draw_drop_highlight(target: Rect2, active: bool) -> void:
	if not active:
		return
	draw_rect(target, Color(CozyTheme.MINT.r, CozyTheme.MINT.g, CozyTheme.MINT.b, 0.14))
	draw_dashed_line(target.position, Vector2(target.end.x, target.position.y), CozyTheme.AMBER, 2.5, 6.0)
	draw_dashed_line(Vector2(target.end.x, target.position.y), target.end, CozyTheme.AMBER, 2.5, 6.0)
	draw_dashed_line(target.end, Vector2(target.position.x, target.end.y), CozyTheme.AMBER, 2.5, 6.0)
	draw_dashed_line(Vector2(target.position.x, target.end.y), target.position, CozyTheme.AMBER, 2.5, 6.0)

func draw_feedback_ripple(center: Vector2, radius: float, strength: float) -> void:
	if strength <= 0.0:
		return
	draw_arc(center, radius * (1.0 - 0.55 * strength), 0, TAU, 32, Color(1.0, 0.91, 0.72, strength * 0.85), 2.0, true)

func draw_feedback_steam(center: Vector2, spread: float) -> void:
	if not ambient_heat:
		return
	var frame := "steam_0" if fposmod(ambient_phase * 3.0, 2.0) < 1.0 else "steam_1"
	draw_station_sprite(frame, Rect2(center - Vector2(spread * 1.4, 34.0), Vector2(spread * 2.8, 38.0)), Color(1, 1, 1, 0.72))

func draw_mastery_sparkles(center: Vector2) -> void:
	var s := mastery_fraction()
	if s <= 0.0:
		return
	var progress := 1.0 - s
	# Warm golden halo expansion (soft glow wash + expanding amber lantern ring)
	var halo_r := 14.0 + progress * 44.0
	draw_circle(center, halo_r * 0.72, Color(CozyTheme.AMBER.r, CozyTheme.AMBER.g, CozyTheme.AMBER.b, s * 0.16))
	draw_arc(center, halo_r, 0.0, TAU, 32, Color(CozyTheme.AMBER.r, CozyTheme.AMBER.g, CozyTheme.AMBER.b, s * 0.72), 2.4, true)
	draw_arc(center, halo_r * 0.68, 0.0, TAU, 24, Color(1.0, 0.95, 0.78, s * 0.50), 1.4, true)
	# Gentle drifting golden sparkles (zero per-frame allocations)
	var key := "sparkle_1" if s > 0.5 else "sparkle_0"
	var spread := progress * 30.0 + 10.0
	var drift_y := -progress * 14.0
	for i in range(4):
		var ang := float(i) * (TAU * 0.25) - PI * 0.35 + progress * 0.45
		var pos := center + Vector2.from_angle(ang) * spread + Vector2(0.0, drift_y)
		var mote_r := (2.6 if i % 2 == 0 else 1.8) * s
		draw_circle(pos, mote_r, Color(1.0, 0.94, 0.72, s * 0.85))
		draw_station_sprite(key, Rect2(pos - Vector2(12, 12), Vector2(24, 24)), Color(1.0, 0.95, 0.72, s * 0.95))
