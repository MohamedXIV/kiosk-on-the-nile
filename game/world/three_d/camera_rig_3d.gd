class_name CameraRig3D
extends RefCounted
## Clamped orthographic orbit/zoom/pan camera rig for all 3D locations.
## Strictly enforces per-location safe envelopes so zero void is ever exposed.

const NEAR := 1.0
const FAR := 95.0
const ORBIT_RADIUS := 22.0
const DAMP_RATE := 10.0
const FOLLOW_RATE := 4.0
const CUTAWAY_SIZE_THRESHOLD := 7.2
const DEFAULT_LOCATION := &"kiosk"

const ENVELOPES := {
	&"kiosk": {
		"base": Vector3(0.3, 0.15, 0.1),
		"default_yaw": 45.0,
		"default_pitch": 30.0,
		"default_size": 10.0,
		"yaw_range": Vector2(-42.0, 52.0),
		"pitch_range": Vector2(22.0, 46.0),
		"size_range": Vector2(5.0, 11.8),
		"pan_x": Vector2(-6.0, 6.0),
		"pan_z": Vector2(-1.5, 1.8),
	},
	&"rooftop": {
		"base": Vector3(0.0, 0.15, 0.55),
		"default_yaw": 45.0,
		"default_pitch": 30.0,
		"default_size": 11.2,
		"yaw_range": Vector2(-50.0, 55.0),
		"pitch_range": Vector2(22.0, 46.0),
		"size_range": Vector2(5.2, 13.0),
		"pan_x": Vector2(-5.0, 5.0),
		"pan_z": Vector2(-2.6, 3.4),
	},
	&"apartments": {
		"base": Vector3(0.0, -2.65, 0.55),
		"default_yaw": 45.0,
		"default_pitch": 30.0,
		"default_size": 12.8,
		"yaw_range": Vector2(-50.0, 55.0),
		"pitch_range": Vector2(24.0, 48.0),
		"size_range": Vector2(5.4, 13.5),
		"pan_x": Vector2(-5.0, 5.0),
		"pan_z": Vector2(-2.6, 3.4),
	},
	&"market": {
		"base": Vector3(0.0, 1.15, -1.0),
		"default_yaw": 28.0,
		"default_pitch": 28.0,
		"default_size": 9.6,
		"yaw_range": Vector2(-16.0, 38.0),
		"pitch_range": Vector2(22.0, 40.0),
		"size_range": Vector2(6.0, 10.8),
		"pan_x": Vector2(-7.2, 7.2),
		"pan_z": Vector2(-1.0, 1.2),
	},
}

var _location_key: StringName = DEFAULT_LOCATION
var _anchor_id: StringName = &"iso"
var _base: Vector3 = Vector3(0.3, 0.15, 0.1)

var _target_yaw: float = 45.0
var _target_pitch: float = 30.0
var _target_size: float = 10.0
var _target_pan: Vector2 = Vector2.ZERO

var _current_yaw: float = 45.0
var _current_pitch: float = 30.0
var _current_size: float = 10.0
var _current_pan: Vector2 = Vector2.ZERO


func _init() -> void:
	set_location(DEFAULT_LOCATION, true)


func set_location(loc_key: StringName, snap: bool = true) -> void:
	var resolved := loc_key if ENVELOPES.has(loc_key) else DEFAULT_LOCATION
	var env: Dictionary = ENVELOPES[resolved]
	_location_key = resolved
	_base = env.base
	_anchor_id = &"iso"
	_target_yaw = _clamp_yaw(float(env.default_yaw))
	_target_pitch = _clamp_pitch(float(env.default_pitch))
	_target_size = _clamp_size(float(env.default_size))
	_target_pan = Vector2.ZERO
	if snap:
		_current_yaw = _target_yaw
		_current_pitch = _target_pitch
		_current_size = _target_size
		_current_pan = _target_pan


func apply_preset(preset_id: StringName) -> void:
	var env := _env()
	var def_size := float(env.default_size)
	match preset_id:
		&"front":
			_anchor_id = &"front"
			_target_yaw = _clamp_yaw(0.0)
			_target_pitch = _clamp_pitch(24.0)
			_target_size = _clamp_size(minf(def_size * 0.80, 8.6))
		&"build_top":
			_anchor_id = &"build_top"
			_target_yaw = _clamp_yaw(30.0)
			_target_pitch = _clamp_pitch(44.0)
			_target_size = _clamp_size(def_size)
		_:
			_anchor_id = &"iso"
			_target_yaw = _clamp_yaw(float(env.default_yaw))
			_target_pitch = _clamp_pitch(float(env.default_pitch))
			_target_size = _clamp_size(def_size)


func cycle_anchor() -> StringName:
	var next: StringName = &"front" if _anchor_id == &"iso" else &"iso"
	apply_preset(next)
	return next


func current_anchor() -> StringName:
	return _anchor_id


func orbit(delta_yaw_deg: float, delta_pitch_deg: float) -> void:
	_target_yaw = _clamp_yaw(_target_yaw + delta_yaw_deg)
	_target_pitch = _clamp_pitch(_target_pitch + delta_pitch_deg)


func zoom_by(delta_size: float) -> void:
	set_target_size(_target_size + delta_size)


func set_target_size(s: float) -> void:
	_target_size = _clamp_size(s)


func pan_world(delta_xz: Vector2) -> void:
	_target_pan = _clamp_pan(_target_pan + delta_xz)


func pan_screen(screen_delta_norm: Vector2, cam: Camera3D) -> void:
	if screen_delta_norm.is_zero_approx():
		return
	var right_xz: Vector2
	var up_xz: Vector2
	var span_y := _current_size
	var aspect := 16.0 / 9.0
	if cam != null and is_instance_valid(cam):
		var basis := cam.global_basis if cam.is_inside_tree() else cam.basis
		right_xz = Vector2(basis.x.x, basis.x.z)
		up_xz = Vector2(basis.y.x, basis.y.z)
		span_y = cam.size if cam.size > 0.0 else _current_size
		var vp := cam.get_viewport()
		if vp != null:
			var rect := vp.get_visible_rect()
			if rect.size.y > 0.0:
				aspect = rect.size.x / rect.size.y
	else:
		var yaw_rad := deg_to_rad(_current_yaw)
		right_xz = Vector2(cos(yaw_rad), -sin(yaw_rad))
		up_xz = Vector2(-sin(yaw_rad), -cos(yaw_rad))
	if right_xz.length_squared() < 0.0001:
		right_xz = Vector2.RIGHT
	else:
		right_xz = right_xz.normalized()
	if up_xz.length_squared() < 0.0001:
		up_xz = Vector2(0.0, -1.0)
	else:
		up_xz = up_xz.normalized()
	var span_x := span_y * aspect
	var world_delta := -right_xz * (screen_delta_norm.x * span_x) + up_xz * (screen_delta_norm.y * span_y)
	pan_world(world_delta)


func recenter(focus_xz: Vector2 = Vector2.ZERO) -> void:
	_target_pan = _clamp_pan(focus_xz)


func set_focus_x(x: float) -> void:
	var px: Vector2 = _env().pan_x
	_target_pan.x = clampf(x, px.x, px.y)


func update_follow(player_world_pos: Vector3, player_moving: bool, in_build_mode: bool, delta: float) -> void:
	if not player_moving or in_build_mode or delta <= 0.0:
		return
	var desired := _clamp_pan(Vector2(player_world_pos.x - _base.x, player_world_pos.z - _base.z))
	var alpha := 1.0 - exp(-FOLLOW_RATE * delta)
	_target_pan = _clamp_pan(_target_pan.lerp(desired, alpha))


func wants_interior_cutaway() -> bool:
	return _current_size < CUTAWAY_SIZE_THRESHOLD


func camera_direction() -> Vector3:
	return _direction_for(_current_yaw, _current_pitch)


func step_camera(camera: Camera3D, delta: float) -> void:
	var alpha := 1.0 - exp(-DAMP_RATE * maxf(delta, 0.0))
	_current_yaw = _clamp_yaw(lerpf(_current_yaw, _target_yaw, alpha))
	_current_pitch = _clamp_pitch(lerpf(_current_pitch, _target_pitch, alpha))
	_current_size = _clamp_size(lerpf(_current_size, _target_size, alpha))
	_current_pan = _clamp_pan(_current_pan.lerp(_target_pan, alpha))
	if camera == null or not is_instance_valid(camera):
		return
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = NEAR
	camera.far = FAR
	camera.size = _current_size
	var target := _base + Vector3(_current_pan.x, 0.0, _current_pan.y)
	var pos := target + _direction_for(_current_yaw, _current_pitch) * ORBIT_RADIUS
	camera.position = pos
	if camera.is_inside_tree():
		camera.look_at(target, Vector3.UP)
	else:
		camera.basis = Basis.looking_at((target - pos).normalized(), Vector3.UP)


func get_state() -> Dictionary:
	return {
		"location": _location_key,
		"anchor": _anchor_id,
		"base": _base,
		"yaw": _current_yaw,
		"pitch": _current_pitch,
		"size": _current_size,
		"pan": _current_pan,
		"target_yaw": _target_yaw,
		"target_pitch": _target_pitch,
		"target_size": _target_size,
		"target_pan": _target_pan,
		"target": _base + Vector3(_current_pan.x, 0.0, _current_pan.y),
		"direction": camera_direction(),
		"wants_cutaway": wants_interior_cutaway(),
	}


func _env() -> Dictionary:
	return ENVELOPES[_location_key]


func _clamp_yaw(value: float) -> float:
	var r: Vector2 = _env().yaw_range
	return clampf(value, r.x, r.y)


func _clamp_pitch(value: float) -> float:
	var r: Vector2 = _env().pitch_range
	return clampf(value, r.x, r.y)


func _clamp_size(value: float) -> float:
	var r: Vector2 = _env().size_range
	return clampf(value, r.x, r.y)


func _clamp_pan(value: Vector2) -> Vector2:
	var env := _env()
	var rx: Vector2 = env.pan_x
	var rz: Vector2 = env.pan_z
	return Vector2(clampf(value.x, rx.x, rx.y), clampf(value.y, rz.x, rz.y))


static func _direction_for(yaw_deg: float, pitch_deg: float) -> Vector3:
	var yaw := deg_to_rad(yaw_deg)
	var pitch := deg_to_rad(pitch_deg)
	var cp := cos(pitch)
	return Vector3(sin(yaw) * cp, sin(pitch), cos(yaw) * cp).normalized()
