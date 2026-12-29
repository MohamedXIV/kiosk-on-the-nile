class_name ModalCoordinator
extends RefCounted
## One blocking sheet and a weak return-focus target; no domain state is duplicated.
## Manages the warm dusk modal scrim, UiJuice transitions, and Soundscape ducking.

const SCRIM_COLOR := Color("#0E1A20", 0.48)
const WORLD_INTERACTIVE_IDS := ["build", "decor_3d"]

var _entries: Dictionary = {}
var _active: String = ""
var _scrim: ColorRect = null


func register(id: String, panel: Control, close: Callable = Callable()) -> void:
	_entries[id] = {"panel": panel, "close": close, "return_focus": null}
	panel.focus_mode = Control.FOCUS_ALL
	var panel_ref: WeakRef = weakref(panel)
	panel.visibility_changed.connect(func() -> void:
		var p: Control = panel_ref.get_ref() as Control
		if not is_instance_valid(p):
			return
		if p.visible:
			activate(id)
		elif _active == id:
			_active = ""
			UiJuice.close_modal(p, _scrim if is_instance_valid(_scrim) else null)
			_set_modal_ducking(false)
			_restore_focus(id)
	)


func activate(id: String) -> void:
	if not _entries.has(id) or _active == id:
		return
	var entry: Dictionary = _entries[id]
	var panel: Control = entry.panel
	var viewport: Viewport = panel.get_viewport() if is_instance_valid(panel) else null
	var owner: Control = viewport.gui_get_focus_owner() if viewport != null else null
	var previous := _active
	if previous != "" and _entries.has(previous) and owner != null and (_entries[previous].panel == owner or _entries[previous].panel.is_ancestor_of(owner)):
		var saved: Variant = _entries[previous].return_focus
		owner = saved.get_ref() if saved is WeakRef else null
	entry.return_focus = weakref(owner) if owner != null else null
	_active = id
	if previous != "" and _entries.has(previous):
		_close(previous)
	for key in _entries:
		if key != id and is_instance_valid(_entries[key].panel) and _entries[key].panel.visible:
			_close(str(key))

	var scrim: ColorRect = null
	if id in WORLD_INTERACTIVE_IDS:
		_hide_scrim_immediate()
	else:
		scrim = _ensure_scrim_behind(panel)

	UiJuice.open_modal(panel, scrim, _material_for(id))
	_set_modal_ducking(not (id in WORLD_INTERACTIVE_IDS))
	SheetControls.focus_first.call_deferred(panel)


func _close(id: String) -> void:
	var entry: Dictionary = _entries[id]
	if is_instance_valid(entry.panel):
		_kill_modal_tween(entry.panel)
		entry.panel.scale = Vector2.ONE
		entry.panel.modulate.a = 1.0
	if entry.close.is_valid():
		entry.close.call()
	elif is_instance_valid(entry.panel):
		entry.panel.hide()


func _restore_focus(id: String) -> void:
	var saved: Variant = _entries[id].return_focus
	var target: Control = saved.get_ref() if saved is WeakRef else null
	if is_instance_valid(target) and target.is_visible_in_tree():
		target.grab_focus()


func close_active() -> void:
	if _active != "" and _entries.has(_active):
		_close(_active)


func blocking() -> bool:
	return _active != "" and _entries.has(_active) and is_instance_valid(_entries[_active].panel) and _entries[_active].panel.visible


func active_id() -> String:
	return _active


func _material_for(id: String) -> StringName:
	if id == "notebook":
		return &"paper"
	if id == "inventory":
		return &"bag"
	return &"wood"


func _ensure_scrim_behind(panel: Control) -> ColorRect:
	if not is_instance_valid(panel) or not panel.is_inside_tree():
		return null
	var parent: Node = panel.get_parent()
	if not is_instance_valid(parent):
		return null
	if not is_instance_valid(_scrim):
		_scrim = ColorRect.new()
		_scrim.name = "ModalScrim"
		_scrim.color = Color(SCRIM_COLOR.r, SCRIM_COLOR.g, SCRIM_COLOR.b, 0.0)
		_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_scrim.visible = false
	if _scrim.get_parent() != parent:
		if _scrim.get_parent() != null:
			_scrim.get_parent().remove_child(_scrim)
		parent.add_child(_scrim)
		parent.move_child(_scrim, panel.get_index())
	else:
		var p_idx := panel.get_index()
		var s_idx := _scrim.get_index()
		var target_idx := p_idx - 1 if s_idx < p_idx else p_idx
		if s_idx != target_idx:
			parent.move_child(_scrim, maxi(0, target_idx))
	_scrim.z_index = panel.z_index
	return _scrim


func _hide_scrim_immediate() -> void:
	if is_instance_valid(_scrim):
		_kill_modal_tween(_scrim)
		_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_scrim.color.a = 0.0
		_scrim.visible = false


static func _kill_modal_tween(node: Node) -> void:
	if is_instance_valid(node) and node.has_meta(&"_ui_juice_modal_tw"):
		var tw: Variant = node.get_meta(&"_ui_juice_modal_tw")
		if tw is Tween and is_instance_valid(tw):
			(tw as Tween).kill()
		node.remove_meta(&"_ui_juice_modal_tw")


static func _set_modal_ducking(active: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var ss: Object = Soundscape
	if ss.has_method("set_modal_ducking"):
		ss.call("set_modal_ducking", active)
