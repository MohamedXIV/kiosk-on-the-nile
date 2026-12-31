class_name KioskStationHud3D
extends Node3D
## Lightweight 3D floating cooking-status badges above active Kiosk stations.
## Zero extra draw calls when idle; renders crisp billboard Label3D pills
## ("🔥 68%" / "✨ Ready!") above active cooking stations in the 3D world.

var _badges: Dictionary = {}
var _steam_phase: float = 0.0
var _saved_ortho_size: float = -1.0


func sync_active_stations(session: GameSession, station_positions: Dictionary, delta: float) -> void:
	_steam_phase += delta * 2.8
	var seen: Dictionary = {}
	if session != null and session.workflow != null:
		for inst_id in station_positions.keys():
			var job: Dictionary = session.workflow.active_at(StringName(str(inst_id)))
			if job.is_empty():
				continue
			seen[str(inst_id)] = true
			var view: Dictionary = session.workflow.progress_view(StringName(str(job.get("id", ""))))
			var ratio := clampf(float(view.get("progress", 0.0)), 0.0, 1.0)
			var ready := bool(view.get("ready", false)) or ratio >= 0.99
			var badge: Label3D = _ensure_badge(str(inst_id))
			var base_pos: Vector3 = station_positions[inst_id]
			badge.position = base_pos + Vector3(0.0, 1.45 + sin(_steam_phase) * 0.04, 0.0)
			if ready:
				badge.text = "✨ جاهز!" if WorldDishCatalog.is_arabic() else "✨ Ready!"
				badge.modulate = Color(1.0, 0.88, 0.36)
			else:
				badge.text = "🔥 %d%%" % int(round(ratio * 100.0))
				badge.modulate = Color(1.0, 0.72, 0.38)
			badge.visible = true

	# Hide inactive badges without freeing/allocating every frame
	for k in _badges.keys():
		if not seen.has(k):
			var b: Label3D = _badges[k]
			if is_instance_valid(b):
				b.visible = false


func show_demo_badge(key: String, world_pos: Vector3, text: String, col: Color = Color(1.0, 0.88, 0.36)) -> void:
	var badge := _ensure_badge(key)
	badge.position = world_pos + Vector3(0.0, 1.48, 0.0)
	badge.text = text
	badge.modulate = col
	badge.visible = true


func clear_demo_badges() -> void:
	for k in _badges.keys():
		var b: Label3D = _badges[k]
		if is_instance_valid(b):
			b.visible = false


func _ensure_badge(key: String) -> Label3D:
	if _badges.has(key) and is_instance_valid(_badges[key]):
		return _badges[key]
	var lbl := Label3D.new()
	lbl.name = "StationBadge_" + key
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.pixel_size = 0.011
	lbl.font_size = 28
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.10, 0.07, 0.05, 0.92)
	lbl.visible = false
	add_child(lbl)
	_badges[key] = lbl
	return lbl


func set_camera_focus(camera_rig: CameraRig3D, active: bool) -> void:
	if camera_rig == null:
		return
	if active:
		if _saved_ortho_size < 0.0:
			var st: Dictionary = camera_rig.get_state()
			_saved_ortho_size = float(st.get("size", 8.2))
		camera_rig.set_target_size(6.6)
	elif _saved_ortho_size > 0.0:
		camera_rig.set_target_size(_saved_ortho_size)
		_saved_ortho_size = -1.0
