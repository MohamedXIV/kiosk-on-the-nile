class_name Haptics
extends RefCounted
## Rate-limited, settings-aware Android tactile haptics helper.
## Strictly guarded against headless CI and non-mobile runtimes.

const COOLDOWN_MS := 35
static var _last_msec: int = -1000


static func _is_enabled() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	if not OS.has_feature("mobile"):
		return false
	if UserSettings.current != null:
		var enabled: Variant = UserSettings.current.get("haptics_enabled")
		if enabled != null and not bool(enabled):
			return false
	return true


static func trigger(duration_ms: int, amplitude: float = -1.0) -> void:
	if not _is_enabled():
		return
	var now := Time.get_ticks_msec()
	if now - _last_msec < COOLDOWN_MS:
		return
	_last_msec = now
	Input.vibrate_handheld(maxi(1, duration_ms), amplitude)


static func light() -> void:
	trigger(10, 0.35)


static func medium() -> void:
	trigger(18, 0.60)


static func stamp() -> void:
	trigger(25, 0.80)


static func denied() -> void:
	trigger(15, 0.50)
