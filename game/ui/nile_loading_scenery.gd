class_name NileLoadingScenery
extends Control
## Full-bleed animated twilight Nile Corniche illustration for LoadingScreen
## and LocationTransition. Pure procedural _draw() so it scales crisply at
## every mobile/desktop landscape resolution with zero heavy assets.

var _time: float = 0.0
var _active: bool = true

const STARS := [
	Vector3(0.08, 0.12, 1.4), Vector3(0.16, 0.07, 1.1), Vector3(0.24, 0.18, 1.8),
	Vector3(0.32, 0.09, 1.2), Vector3(0.41, 0.15, 1.5), Vector3(0.49, 0.06, 1.1),
	Vector3(0.58, 0.14, 1.6), Vector3(0.66, 0.08, 1.3), Vector3(0.75, 0.19, 1.0),
	Vector3(0.84, 0.10, 1.7), Vector3(0.92, 0.16, 1.2), Vector3(0.13, 0.25, 1.0),
	Vector3(0.37, 0.24, 1.3), Vector3(0.62, 0.23, 1.1), Vector3(0.88, 0.26, 1.4),
]

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_active(active: bool) -> void:
	_active = active
	set_process(active and is_visible_in_tree())

func _ready() -> void:
	visibility_changed.connect(func(): set_process(_active and is_visible_in_tree()))
	set_process(_active and is_visible_in_tree())

func _process(delta: float) -> void:
	_time = fmod(_time + delta, 120.0)
	queue_redraw()

func _draw() -> void:
	var w := maxf(1.0, size.x)
	var h := maxf(1.0, size.y)
	var horizon_y := h * 0.50
	var water_bottom := h * 0.78

	# 1. Dusk-to-indigo sky gradient bands
	var sky_stops: Array = [
		[0.00, Color("#0f1e2e")],
		[0.30, Color("#1a3548")],
		[0.62, Color("#2c5b6e")],
		[0.84, Color("#b8754b")],
		[1.00, Color("#f0be74")],
	]
	var bands := 28
	for i in range(bands):
		var t0 := float(i) / float(bands)
		var t1 := float(i + 1) / float(bands)
		var col := _sample_gradient(sky_stops, (t0 + t1) * 0.5)
		draw_rect(Rect2(0.0, horizon_y * t0, w, horizon_y * (t1 - t0) + 1.5), col)

	# 2. Twinkling stars in upper sky
	for idx in range(STARS.size()):
		var st: Vector3 = STARS[idx]
		var twinkle := 0.52 + 0.48 * sin(_time * (1.8 + float(idx % 5) * 0.45) + float(idx) * 2.1)
		var star_pos := Vector2(w * st.x, h * st.y)
		var r := st.z * (0.85 + 0.3 * twinkle)
		draw_circle(star_pos, r, Color(1.0, 0.95, 0.80, twinkle * 0.85))
		if st.z > 1.45:
			draw_line(star_pos - Vector2(r * 2.2, 0), star_pos + Vector2(r * 2.2, 0), Color(1.0, 0.96, 0.84, twinkle * 0.45), 1.0)
			draw_line(star_pos - Vector2(0, r * 2.2), star_pos + Vector2(0, r * 2.2), Color(1.0, 0.96, 0.84, twinkle * 0.45), 1.0)

	# 3. Crescent moon + silky soft golden glow halo
	var moon_pos := Vector2(w * 0.74, h * 0.19)
	var moon_r := clampf(h * 0.048, 22.0, 36.0)
	_draw_soft_glow(moon_pos, moon_r * 3.4, Color(1.0, 0.90, 0.62), 0.18, 12)
	draw_circle(moon_pos, moon_r, Color("#ffe8a6"))
	draw_circle(moon_pos + Vector2(moon_r * 0.34, -moon_r * 0.22), moon_r * 0.86, Color("#183447"))

	# 4. Warm soft sunset horizon haze glow (elliptical bands, zero hard circle rim)
	draw_set_transform(Vector2(w * 0.38, horizon_y), 0.0, Vector2(1.4, 0.42))
	_draw_soft_glow(Vector2.ZERO, w * 0.32, Color(0.98, 0.76, 0.44), 0.22, 14)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 5. Far Cairo skyline (silhouetted domes, minarets, buildings & palms)
	var far_col := Color("#1f3542")
	var mid_col := Color("#172731")
	_draw_skyline(w, horizon_y, far_col, mid_col)

	# 6. Animated Nile water surface
	var water_stops: Array = [
		[0.00, Color("#2c5864")],
		[0.25, Color("#214a56")],
		[0.70, Color("#183742")],
		[1.00, Color("#10252e")],
	]
	var wbands := 18
	for i in range(wbands):
		var t0 := float(i) / float(wbands)
		var t1 := float(i + 1) / float(wbands)
		var col := _sample_gradient(water_stops, (t0 + t1) * 0.5)
		draw_rect(Rect2(0.0, lerpf(horizon_y, water_bottom, t0), w, (water_bottom - horizon_y) * (t1 - t0) + 1.5), col)

	# Horizon shoreline shimmer line
	draw_rect(Rect2(0.0, horizon_y - 1.0, w, 2.5), Color("#f2c883", 0.38))

	# Golden moon reflection path on water
	for r in range(14):
		var frac := float(r) / 14.0
		var ry := lerpf(horizon_y + 4.0, water_bottom - 6.0, frac)
		var sway := sin(_time * 1.4 + float(r) * 0.85) * (8.0 + frac * 14.0)
		var rw := lerpf(18.0, 96.0, frac) * (0.75 + 0.25 * cos(_time * 1.7 + float(r)))
		var alpha := lerpf(0.38, 0.08, frac)
		draw_rect(Rect2(moon_pos.x + sway - rw * 0.5, ry, rw, 2.2 + frac * 2.0), Color(1.0, 0.88, 0.56, alpha))

	# Gentle Nile ripples across width
	for i in range(18):
		var row := float(i % 6) / 6.0
		var ry := lerpf(horizon_y + 8.0, water_bottom - 8.0, row * 0.92)
		var rx := fposmod(float(i) * 173.0 + _time * (14.0 + float(i % 3) * 6.0), w + 120.0) - 60.0
		var rlen := 26.0 + float(i % 4) * 16.0
		draw_line(Vector2(rx, ry), Vector2(rx + rlen, ry), Color(0.76, 0.90, 0.90, 0.16), 1.6)

	# 7. Drifting Felucca sailboat
	var boat_x := fposmod(w * 0.28 + _time * 14.0, w + 160.0) - 80.0
	var boat_y := horizon_y + (water_bottom - horizon_y) * 0.34 + sin(_time * 1.8) * 2.8
	_draw_felucca(Vector2(boat_x, boat_y), clampf(h / 720.0, 0.65, 1.25))

	# 8. Foreground stone Cairo corniche balustrade
	_draw_balustrade(w, h, water_bottom)

	# 9. Cozy brass lantern (left-center) with warm radial glow
	var lantern_pos := Vector2(w * 0.16, water_bottom - 4.0)
	_draw_lantern(lantern_pos, clampf(h / 720.0, 0.65, 1.15))

	# 10. Classic steaming Egyptian tea glass (right-center) resting on balustrade
	var tea_pos := Vector2(w * 0.83, water_bottom + 2.0)
	_draw_tea_glass(tea_pos, clampf(h / 720.0, 0.65, 1.15))

func _draw_skyline(w: float, hy: float, far_col: Color, mid_col: Color) -> void:
	# Distant buildings band
	var blocks := [
		[0.00, 0.08, 28], [0.07, 0.06, 46], [0.12, 0.07, 34], [0.22, 0.09, 52],
		[0.31, 0.06, 30], [0.46, 0.08, 42], [0.54, 0.07, 56], [0.62, 0.09, 36],
		[0.78, 0.08, 48], [0.86, 0.07, 38], [0.92, 0.09, 50],
	]
	for b in blocks:
		var bx := float(b[0]) * w
		var bw := float(b[1]) * w
		var bh := float(b[2]) * (hy / 360.0)
		draw_rect(Rect2(bx, hy - bh, bw, bh + 2.0), far_col)
		# Tiny distant warm window lights
		if bh > 26.0:
			draw_rect(Rect2(bx + bw * 0.25, hy - bh * 0.62, 3.0, 3.0), Color("#f5c878", 0.52))
			draw_rect(Rect2(bx + bw * 0.62, hy - bh * 0.42, 3.0, 3.0), Color("#f5c878", 0.36))

	# Iconic mosque dome + twin slender minaret silhouette (left-center)
	var dome_x := w * 0.40
	var dome_r := clampf(w * 0.032, 24.0, 44.0)
	draw_rect(Rect2(dome_x - dome_r * 1.15, hy - dome_r * 0.8, dome_r * 2.3, dome_r * 0.85), mid_col)
	draw_circle(Vector2(dome_x, hy - dome_r * 0.8), dome_r * 0.85, mid_col)
	draw_line(Vector2(dome_x, hy - dome_r * 1.65), Vector2(dome_x, hy - dome_r * 2.05), mid_col, 2.5)
	var min_x := dome_x + dome_r * 1.35
	draw_rect(Rect2(min_x - 5.0, hy - dome_r * 2.8, 10.0, dome_r * 2.8 + 2.0), mid_col)
	draw_rect(Rect2(min_x - 8.0, hy - dome_r * 2.1, 16.0, 4.0), mid_col)
	draw_line(Vector2(min_x, hy - dome_r * 2.8), Vector2(min_x, hy - dome_r * 3.35), mid_col, 2.5)

	# Swaying Nile palm silhouettes
	_draw_palm(Vector2(w * 0.19, hy), hy * 0.24, mid_col, 0.2)
	_draw_palm(Vector2(w * 0.72, hy), hy * 0.29, mid_col, 1.5)
	_draw_palm(Vector2(w * 0.76, hy), hy * 0.20, mid_col, 2.4)

func _draw_palm(base: Vector2, height: float, col: Color, phase: float) -> void:
	var sway := sin(_time * 1.1 + phase) * 4.0
	var top := base + Vector2(sway + 6.0, -height)
	var mid := base.lerp(top, 0.52) + Vector2(-4.0, 0.0)
	draw_line(base, mid, col, 4.5)
	draw_line(mid, top, col, 3.0)
	for i in range(6):
		var ang := -PI * 0.92 + float(i) * (PI * 0.84 / 5.0) + sin(_time * 1.3 + phase + float(i)) * 0.05
		var tip := top + Vector2(cos(ang), sin(ang) * 0.65 + 0.25) * (height * 0.42)
		var ctrl := top.lerp(tip, 0.5) + Vector2(0.0, -height * 0.12)
		draw_line(top, ctrl, col, 2.6)
		draw_line(ctrl, tip, col, 1.4)

func _draw_felucca(pos: Vector2, sc: float) -> void:
	# Soft water reflection
	draw_rect(Rect2(pos.x - 24.0 * sc, pos.y + 4.0 * sc, 48.0 * sc, 4.0 * sc), Color(0.95, 0.82, 0.58, 0.14))
	# Wooden hull
	var hull := PackedVector2Array([
		pos + Vector2(-34.0 * sc, -4.0 * sc),
		pos + Vector2(36.0 * sc, -4.0 * sc),
		pos + Vector2(24.0 * sc, 6.0 * sc),
		pos + Vector2(-24.0 * sc, 6.0 * sc),
	])
	draw_colored_polygon(hull, Color("#3a2417"))
	# Mast
	draw_line(pos + Vector2(-2.0 * sc, -4.0 * sc), pos + Vector2(-10.0 * sc, -64.0 * sc), Color("#2d1b11"), 2.2 * sc)
	# Iconic lateen triangular sail catching dusk sunlight
	var sail := PackedVector2Array([
		pos + Vector2(-22.0 * sc, -12.0 * sc),
		pos + Vector2(-8.0 * sc, -62.0 * sc),
		pos + Vector2(24.0 * sc, -14.0 * sc),
	])
	draw_colored_polygon(sail, Color("#f2dfb8"))
	var sail_shade := PackedVector2Array([
		pos + Vector2(-8.0 * sc, -62.0 * sc),
		pos + Vector2(24.0 * sc, -14.0 * sc),
		pos + Vector2(4.0 * sc, -13.0 * sc),
	])
	draw_colored_polygon(sail_shade, Color("#d4b483", 0.55))

func _draw_balustrade(w: float, h: float, top_y: float) -> void:
	var stone_dark := Color("#231c18")
	var stone_body := Color("#4f3e2e")
	var stone_top := Color("#c7a679")
	var stone_hi := Color("#ebd2a8")
	# Solid bottom terrace deck
	draw_rect(Rect2(0.0, top_y, w, h - top_y + 2.0), stone_dark)
	# Upper stone coping rail
	draw_rect(Rect2(0.0, top_y - 8.0, w, 14.0), stone_top)
	draw_rect(Rect2(0.0, top_y - 8.0, w, 3.0), stone_hi)
	draw_rect(Rect2(0.0, top_y + 6.0, w, 4.0), stone_body)
	# Decorative pillars along railing
	var pillar_step := clampf(w / 10.0, 90.0, 150.0)
	var x := 0.0
	while x < w + pillar_step:
		draw_rect(Rect2(x, top_y + 10.0, 22.0, 28.0), stone_body)
		draw_rect(Rect2(x + 2.0, top_y + 10.0, 4.0, 28.0), Color("#705941"))
		x += pillar_step

func _draw_lantern(pos: Vector2, sc: float) -> void:
	var flicker := 0.88 + 0.12 * sin(_time * 6.3) + 0.06 * cos(_time * 11.7)
	# Warm silky radial glow halo
	_draw_soft_glow(pos + Vector2(0, -24.0 * sc), 92.0 * sc * flicker, Color(1.0, 0.80, 0.36), 0.24, 14)
	# Base & cap
	draw_rect(Rect2(pos.x - 14.0 * sc, pos.y - 8.0 * sc, 28.0 * sc, 8.0 * sc), Color("#3d291c"))
	draw_rect(Rect2(pos.x - 11.0 * sc, pos.y - 38.0 * sc, 22.0 * sc, 30.0 * sc), Color("#f5c156", 0.92 * flicker))
	draw_rect(Rect2(pos.x - 5.0 * sc, pos.y - 30.0 * sc, 10.0 * sc, 16.0 * sc), Color("#fff5c2"))
	# Brass frame bars
	for bx in [-11.0, 0.0, 11.0]:
		draw_line(pos + Vector2(bx * sc, -38.0 * sc), pos + Vector2(bx * sc, -8.0 * sc), Color("#3d291c"), 2.2 * sc)
	var cap := PackedVector2Array([
		pos + Vector2(-16.0 * sc, -38.0 * sc),
		pos + Vector2(16.0 * sc, -38.0 * sc),
		pos + Vector2(0.0, -52.0 * sc),
	])
	draw_colored_polygon(cap, Color("#3d291c"))
	draw_circle(pos + Vector2(0, -54.0 * sc), 3.5 * sc, Color("#e5b94e"))

func _draw_tea_glass(pos: Vector2, sc: float) -> void:
	# Saucer
	draw_set_transform(pos + Vector2(0, -3.0 * sc), 0.0, Vector2(1.0, 0.34))
	draw_circle(Vector2.ZERO, 28.0 * sc, Color("#f5e8ce"))
	draw_arc(Vector2.ZERO, 28.0 * sc, 0.0, TAU, 24, Color("#3d291c"), 2.5 * sc)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Glass body & amber tea
	draw_rect(Rect2(pos.x - 15.0 * sc, pos.y - 44.0 * sc, 30.0 * sc, 38.0 * sc), Color("#d7edf0", 0.85))
	draw_rect(Rect2(pos.x - 13.0 * sc, pos.y - 31.0 * sc, 26.0 * sc, 23.0 * sc), Color("#b5581d"))
	draw_rect(Rect2(pos.x - 11.0 * sc, pos.y - 31.0 * sc, 6.0 * sc, 22.0 * sc), Color("#de8535"))
	draw_rect(Rect2(pos.x - 13.0 * sc, pos.y - 33.0 * sc, 26.0 * sc, 3.0 * sc), Color("#e59d4a"))
	draw_rect(Rect2(pos.x - 15.0 * sc, pos.y - 44.0 * sc, 30.0 * sc, 38.0 * sc), Color("#3d291c"), false, 2.2 * sc)
	# Brass spoon
	draw_line(pos + Vector2(5.0 * sc, -18.0 * sc), pos + Vector2(16.0 * sc, -54.0 * sc), Color("#ffe28a"), 2.6 * sc)
	# Rising curling steam wisps
	for i in range(3):
		var sp := fposmod(_time * 0.48 + float(i) * 0.33, 1.0)
		var sy := pos.y - (50.0 + sp * 46.0) * sc
		var sx := pos.x + (-7.0 + float(i) * 7.0 + sin(sp * TAU + _time * 1.4) * 5.0) * sc
		var alpha := sin(sp * PI) * 0.55
		draw_circle(Vector2(sx, sy), (3.5 + sp * 5.0) * sc, Color(1.0, 0.96, 0.88, alpha))

func _draw_soft_glow(center: Vector2, radius: float, col: Color, max_alpha: float, steps: int = 12) -> void:
	for i in range(steps):
		var frac := float(steps - i) / float(steps)
		var alpha := (1.0 - frac) * (max_alpha / float(steps)) * 2.2
		draw_circle(center, radius * frac, Color(col.r, col.g, col.b, clampf(alpha, 0.0, max_alpha)))

func _sample_gradient(stops: Array, t: float) -> Color:
	var clamped := clampf(t, 0.0, 1.0)
	for i in range(stops.size() - 1):
		var a: Array = stops[i]
		var b: Array = stops[i + 1]
		if clamped >= float(a[0]) and clamped <= float(b[0]):
			var span := maxf(0.0001, float(b[0]) - float(a[0]))
			return (a[1] as Color).lerp(b[1] as Color, (clamped - float(a[0])) / span)
	return stops[-1][1] as Color
