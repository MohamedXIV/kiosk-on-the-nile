class_name DecorPersistence3D
extends RefCounted
## Companion JSON persistence for the 3D Mini Sims 4 Build/Decorate layer.
## Stores surface catalog (paints, wallpapers, floors, unlocks, build inventory,
## owned apartments), placed 3D furniture across rooftop/apartments and kiosk,
## official EGP apartment leases, and kiosk customization — strictly separate
## from SaveCodec v4/r29 so 2D save compatibility and checksums stay untouched.

const DEFAULT_SAVE_PATH := "user://decor_3d_state.json"
const FORMAT_VERSION := 1


static func save_state(payload: Dictionary, path: String = DEFAULT_SAVE_PATH) -> bool:
	var doc := {
		"format_version": FORMAT_VERSION,
		"surface_catalog": payload.get("surface_catalog", {}),
		"placed_rooftop": payload.get("placed_rooftop", []),
		"placed_kiosk": payload.get("placed_kiosk", []),
		"leases": payload.get("leases", {}),
		"kiosk_paint_id": str(payload.get("kiosk_paint_id", "classic_green")),
	}
	var json_text := JSON.stringify(doc, "\t")
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(json_text)
	file.close()
	return true


static func load_state(path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var raw := file.get_as_text()
	file.close()
	if raw.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return {}
	var d: Dictionary = parsed
	if int(d.get("format_version", 0)) != FORMAT_VERSION:
		return {}
	return d


static func clear_state(path: String = DEFAULT_SAVE_PATH) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
