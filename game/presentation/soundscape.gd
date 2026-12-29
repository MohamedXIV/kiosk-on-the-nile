class_name Soundscape
extends Node
## Polyphonic ambience, SFX, UI, and dialogue voice-blip manager for Kiosk on the Nile.

const POOL_SIZE := 8
const PITCH_JITTER := 0.05
const MASTERY_COOLDOWN_MS := 45
const MASTERY_BLOOM_DELAY := 0.055
const BLIP_RATE_LIMIT_MS := 55
const DUCK_CUTOFF_OPEN := 20500.0
const DUCK_CUTOFF_MODAL := 1400.0
const DUCK_ATTENUATION_DB := -4.0
const DUCK_LERP_SPEED := 8.0

const UI_ALIASES := {
	&"tap": &"ui_tap_wood",
	&"ui_tap": &"ui_tap_wood",
	&"confirm": &"ui_confirm",
	&"denied": &"ui_denied",
	&"tab": &"ui_tab_paper",
	&"open": &"panel_wood_open",
	&"wood": &"panel_wood_open",
	&"paper": &"page_turn",
	&"bag": &"bag_open",
	&"close": &"panel_close",
	&"page": &"page_turn",
	&"scribble": &"pen_scribble",
	&"save": &"ui_save",
	&"stamp": &"receipt_stamp",
	&"coin": &"coin_gain",
	&"hospitality": &"hospitality_warm",
	&"drop": &"build_place_thud",
	&"ui_drop": &"ui_drop",
}

const UI_BUS_CUES := {
	"ui_tap_wood": true,
	"ui_confirm": true,
	"ui_denied": true,
	"ui_tab_paper": true,
	"panel_wood_open": true,
	"panel_close": true,
	"bag_open": true,
	"page_turn": true,
	"pen_scribble": true,
	"ui_save": true,
	"order_note": true,
	"ui_tap": true,
	"ui_drop": true,
}

const SPEAKER_PITCHES := {
	"farid": 0.85,
	"amgad": 0.88,
	"fathi": 0.91,
	"mahmoud": 0.95,
	"hassan": 0.98,
	"player": 1.00,
	"samir": 1.03,
	"dina": 1.14,
}

const MARKET_LOCATIONS := {
	"market": true,
	"appliances": true,
	"homewares": true,
	"attar": true,
	"cookware": true,
	"second_hand": true,
	"district": true,
}

static var _active: Soundscape = null

var _data: Dictionary = {}
var _players: Dictionary = {}
var _targets: Dictionary = {}
var _cues: Dictionary = {}
var _cue_streams: Dictionary = {}
var _muted: bool = false
var _cooking_cues: Dictionary = {}
var _cooking_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _pool_cursor: int = 0
var _delayed_queue: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _last_cooking_ms: int = 0
var _last_blip_ms: int = 0
var _modal_ducking: bool = false
var _duck_blend: float = 0.0
var _radio_initialized: bool = false
var _radio_was_on: bool = false
var _apartment_view: bool = false


func _ready() -> void:
	_active = self
	_rng.seed = 2004
	_ensure_pool()


func _ensure_pool() -> void:
	if not _sfx_pool.is_empty():
		return
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SfxPoolVoice%d" % i
		p.bus = _resolve_bus("SFX")
		add_child(p)
		_sfx_pool.append(p)


func _resolve_bus(preferred: String) -> String:
	if AudioServer.get_bus_index(preferred) >= 0:
		return preferred
	if preferred == "Radio":
		return "Ambience" if AudioServer.get_bus_index("Ambience") >= 0 else "Master"
	if preferred in ["UI", "Voice"]:
		return "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	return "Master"


func _acquire_voice() -> AudioStreamPlayer:
	_ensure_pool()
	for p in _sfx_pool:
		if is_instance_valid(p) and not p.playing:
			return p
	var idx := _pool_cursor % _sfx_pool.size()
	_pool_cursor = (_pool_cursor + 1) % _sfx_pool.size()
	return _sfx_pool[idx]


func configure(data: Dictionary) -> void:
	UserSettings.ensure_audio_buses()
	_ensure_pool()
	_data = data.duplicate(true)
	_radio_initialized = false
	_radio_was_on = false
	var layers: Dictionary = data.get("layers", {})
	for id in layers:
		var player := AudioStreamPlayer.new()
		var loaded: Variant = load(layers[id].path)
		if loaded is AudioStream:
			player.stream = loaded.duplicate()
		player.bus = _resolve_bus("Radio" if str(id) == "radio" else "Ambience")
		if player.stream is AudioStreamWAV:
			player.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			player.stream.loop_begin = 0
			player.stream.loop_end = roundi(player.stream.get_length() * player.stream.mix_rate)
		player.volume_db = -80.0
		add_child(player)
		_players[id] = player
		_targets[id] = 0.0
	var cues: Dictionary = data.get("cues", {})
	for id in cues:
		var stream: Variant = load(cues[id])
		if stream is AudioStream:
			_cue_streams[str(id)] = stream
		var player := AudioStreamPlayer.new()
		if stream is AudioStream:
			player.stream = stream
		player.bus = _resolve_bus("UI" if UI_BUS_CUES.has(str(id)) else "SFX")
		add_child(player)
		_cues[id] = player
	_cooking_cues = CookingFeedbackAudio.build()
	var extended := CookingFeedbackAudio.build_extended()
	for key in extended:
		_cooking_cues[key] = extended[key]
	# Prefer high-craft WAV assets when registered in atmosphere.json while
	# preserving CookingFeedbackAudio fallbacks when cues dict is minimal.
	var wav_overrides := {
		"cut": "chop_crisp",
		"oven_ding": "oven_bell_ding",
		"mastery": "mastery_chime",
		"clink": "cookware_clank",
		"ui_tap": "ui_tap_wood",
	}
	for cook_key in wav_overrides:
		var wav_key: String = wav_overrides[cook_key]
		if _cue_streams.has(wav_key):
			_cooking_cues[cook_key] = _cue_streams[wav_key]
	if is_instance_valid(_cooking_player):
		_cooking_player.queue_free()
	_cooking_player = AudioStreamPlayer.new()
	_cooking_player.name = "CookingFeedbackPlayer"
	_cooking_player.bus = _resolve_bus("SFX")
	_cooking_player.volume_db = CookingFeedbackAudio.GAIN_DB
	add_child(_cooking_player)


func _location_gain(layer: Dictionary, location: StringName) -> float:
	var loc := str(location)
	if loc == "rooftop" and _apartment_view and layer.has("apartment_gain"):
		return float(layer.get("apartment_gain", 0.0))
	if loc in ["apartment", "apartments"]:
		return float(layer.get("apartment_gain", layer.get("rooftop_gain", 0.0)))
	if MARKET_LOCATIONS.has(loc):
		return float(layer.get("market_gain", 0.0))
	return float(layer.get(loc + "_gain", 0.0))


func present(location: StringName, cooking: CookingService, home: HomeService, items: ItemStore = null, spaces: SpaceService = null, workflow: RecipeWorkflow = null) -> void:
	var active_grill := false
	var active_tea := false
	for station_id in cooking.station_ids():
		# The workflow is inspected below with its actual location and heat switch.
		# Its legacy-facing display job is not an independent audible appliance.
		if not cooking.legacy_busy(StringName(station_id)):
			continue
		if spaces != null:
			var placement := spaces.placement(StringName(station_id))
			if placement.is_empty() or placement.location_id != str(location):
				continue
		elif location != &"kiosk":
			continue
		var job := cooking.job(StringName(station_id))
		if job == null:
			continue
		if job.recipe.rules_id == &"kebda" and job.stage != &"EMPTY":
			active_grill = true
		if job.recipe.rules_id == &"tea" and job.stage in [&"HEATING", &"BREWING"]:
			active_tea = true
	var active_oven := false
	if workflow != null:
		for state in workflow.heating_states(location):
			if state.capability == "heat_water" or state.method in ["boil", "simmer", "brew"]:
				active_tea = true
			elif state.capability in ["fry", "griddle", "roast_rotisserie"] or state.method == "saute":
				active_grill = true
			if state.capability == "bake":
				active_oven = true
	var radio_on := false
	if items != null and spaces != null:
		for radio in items.instances(&"radio"):
			var placement := spaces.placement(StringName(radio.id))
			if not placement.is_empty() and placement.location_id == str(location) and radio.attributes.get("enabled", false):
				radio_on = true
				break
	if _radio_initialized and radio_on and not _radio_was_on and not _muted:
		_play_named_cue("radio_tune", "SFX", -4.0, 1.0, 0.02)
	_radio_initialized = true
	_radio_was_on = radio_on
	for id in _players:
		var layer: Dictionary = _data.layers[id]
		var gain := _location_gain(layer, location)
		if id == "sizzle":
			gain = gain if active_grill else 0.0
		elif id == "oven":
			gain = gain if active_oven else 0.0
		elif id == "kettle":
			gain = gain if active_tea else 0.0
		elif id == "fan":
			gain = gain if (home.has_fan and home.fan_on) else 0.0
		elif id == "radio":
			gain = gain if radio_on else 0.0
		_targets[id] = 0.0 if _muted else gain


func _play_stream_pooled(stream: AudioStream, bus_name: String = "SFX", volume_db: float = 0.0, pitch_scale: float = 1.0, jitter: float = PITCH_JITTER, delay_sec: float = 0.0) -> AudioStreamPlayer:
	if _muted or stream == null:
		return null
	if delay_sec > 0.0:
		_delayed_queue.append({
			"remaining": delay_sec,
			"stream": stream,
			"bus": bus_name,
			"volume_db": volume_db,
			"pitch_scale": pitch_scale,
			"jitter": jitter,
		})
		return null
	var voice := _acquire_voice()
	if not is_instance_valid(voice):
		return null
	voice.bus = _resolve_bus(bus_name)
	voice.stream = stream
	voice.volume_db = volume_db
	var factor := 1.0 + _rng.randf_range(-jitter, jitter) if jitter > 0.0 else 1.0
	voice.pitch_scale = clampf(pitch_scale * factor, 0.5, 2.0)
	voice.play()
	return voice


func _resolve_cue_stream(cue_name: String) -> AudioStream:
	if _cue_streams.has(cue_name):
		return _cue_streams[cue_name]
	if _cooking_cues.has(cue_name):
		return _cooking_cues[cue_name]
	return null


func _play_named_cue(cue_name: String, bus_override: String = "", volume_db: float = 0.0, pitch_scale: float = 1.0, jitter: float = PITCH_JITTER, delay_sec: float = 0.0) -> void:
	if _muted or cue_name.is_empty():
		return
	var stream := _resolve_cue_stream(cue_name)
	if stream == null:
		return
	var bus_name := bus_override if not bus_override.is_empty() else ("UI" if UI_BUS_CUES.has(cue_name) else "SFX")
	_play_stream_pooled(stream, bus_name, volume_db, pitch_scale, jitter, delay_sec)


func play_action(result: ActionResult) -> void:
	if not result.ok or _muted:
		return
	var cue_name := str(result.details.get("cue", ""))
	if cue_name.is_empty():
		return
	if _cue_streams.has(cue_name):
		_play_named_cue(cue_name, "", -2.0, 1.0, PITCH_JITTER)
	elif _cues.has(cue_name):
		_cues[cue_name].play()


func play_cooking_feedback(kind: String, delay_sec: float = 0.0) -> void:
	var stream: AudioStream = _cooking_cues.get(kind, _cue_streams.get(kind, null))
	if stream == null:
		return
	var is_mastery := kind == "mastery" or kind == "mastery_chime"
	if _muted:
		if not is_mastery and is_instance_valid(_cooking_player):
			_cooking_player.stream = stream
		return
	var now_ms := Time.get_ticks_msec()
	var effective_delay := delay_sec
	if is_mastery and effective_delay <= 0.0 and _last_cooking_ms > 0 and (now_ms - _last_cooking_ms) <= MASTERY_COOLDOWN_MS:
		effective_delay = MASTERY_BLOOM_DELAY
	if effective_delay > 0.0:
		var vol := (CookingFeedbackAudio.GAIN_DB + 4.0) if is_mastery else CookingFeedbackAudio.GAIN_DB
		_play_stream_pooled(stream, "SFX", vol, 1.0, 0.03, effective_delay)
		return
	_last_cooking_ms = now_ms
	if not is_instance_valid(_cooking_player):
		_play_stream_pooled(stream, "SFX", CookingFeedbackAudio.GAIN_DB, 1.0, PITCH_JITTER)
		return
	# Hand off any currently playing cooking sound to a free polyphonic pool voice
	# so consecutive cues (e.g. stir/cut + mastery) never cut each other off.
	if _cooking_player.playing and _cooking_player.stream != null:
		var pos := _cooking_player.get_playback_position()
		var handoff := _acquire_voice()
		if is_instance_valid(handoff):
			handoff.bus = _cooking_player.bus
			handoff.stream = _cooking_player.stream
			handoff.volume_db = _cooking_player.volume_db
			handoff.pitch_scale = _cooking_player.pitch_scale
			handoff.play(pos)
	_cooking_player.stream = stream
	_cooking_player.volume_db = CookingFeedbackAudio.GAIN_DB
	_cooking_player.pitch_scale = clampf(1.0 + _rng.randf_range(-PITCH_JITTER, PITCH_JITTER), 0.5, 2.0)
	_cooking_player.play()


func play_ui_cue(kind: String, pitch_scale: float = 1.0) -> void:
	if _muted or kind.is_empty():
		return
	var canonical := str(UI_ALIASES.get(StringName(kind), StringName(kind)))
	var stream := _resolve_cue_stream(canonical)
	if stream == null and canonical != kind:
		stream = _resolve_cue_stream(kind)
	if stream == null:
		return
	var bus_name := "UI" if UI_BUS_CUES.has(canonical) else "SFX"
	var vol := -6.0 if bus_name == "UI" else -3.0
	_play_stream_pooled(stream, bus_name, vol, pitch_scale, PITCH_JITTER)


static func play_ui(kind: StringName, pitch_scale: float = 1.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _active == null or not is_instance_valid(_active) or _active._muted:
		return
	_active.play_ui_cue(str(kind), pitch_scale)


static func _speaker_pitch(speaker_id: String) -> float:
	var key := speaker_id.strip_edges().to_lower()
	if SPEAKER_PITCHES.has(key):
		return float(SPEAKER_PITCHES[key])
	if key.is_empty():
		return 1.0
	# Deterministic FNV-1a hash mapped smoothly into [0.84, 1.18]
	var h: int = 2166136261
	for i in range(key.length()):
		h = int((h ^ key.unicode_at(i)) * 16777619) & 0x7fffffff
	var t := float(h % 1000) / 999.0
	return lerpf(0.84, 1.18, t)


static func play_voice_blip(speaker_id: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _active == null or not is_instance_valid(_active) or _active._muted:
		return
	if UserSettings.current != null:
		var blips_enabled: Variant = UserSettings.current.get("dialogue_blips")
		if blips_enabled != null and not bool(blips_enabled):
			return
	var now_ms := Time.get_ticks_msec()
	if _active._last_blip_ms > 0 and (now_ms - _active._last_blip_ms) < BLIP_RATE_LIMIT_MS:
		return
	_active._last_blip_ms = now_ms
	var stream := _active._resolve_cue_stream("voice_blip_warm")
	if stream == null:
		stream = _active._resolve_cue_stream("ui_tap_wood")
	if stream == null:
		return
	var base_pitch := _speaker_pitch(speaker_id)
	_active._play_stream_pooled(stream, "Voice", -10.0, base_pitch, 0.03)


static func set_modal_ducking(active: bool) -> void:
	if _active == null or not is_instance_valid(_active):
		return
	_active._modal_ducking = active


static func set_apartment_view(active: bool) -> void:
	if _active == null or not is_instance_valid(_active):
		return
	_active._apartment_view = active


func set_muted(value: bool) -> void:
	_muted = value
	if value:
		_delayed_queue.clear()
		if is_instance_valid(_cooking_player):
			_cooking_player.stop()
		for p in _sfx_pool:
			if is_instance_valid(p):
				p.stop()
		for p in _cues.values():
			if is_instance_valid(p):
				p.stop()


func _update_modal_ducking(delta: float) -> void:
	var target := 1.0 if _modal_ducking else 0.0
	_duck_blend = lerpf(_duck_blend, target, 1.0 - exp(-delta * DUCK_LERP_SPEED))
	if absf(_duck_blend - target) < 0.002:
		_duck_blend = target
	if DisplayServer.get_name() == "headless":
		return
	var amb_idx := AudioServer.get_bus_index("Ambience")
	if amb_idx < 0:
		return
	var count := AudioServer.get_bus_effect_count(amb_idx)
	for i in range(count):
		var effect := AudioServer.get_bus_effect(amb_idx, i)
		if effect is AudioEffectLowPassFilter:
			effect.cutoff_hz = DUCK_CUTOFF_OPEN * pow(DUCK_CUTOFF_MODAL / DUCK_CUTOFF_OPEN, _duck_blend)
			break


func _drain_delayed_queue(delta: float) -> void:
	if _delayed_queue.is_empty():
		return
	var i := _delayed_queue.size() - 1
	while i >= 0:
		var item: Dictionary = _delayed_queue[i]
		item["remaining"] = float(item["remaining"]) - delta
		if float(item["remaining"]) <= 0.0:
			_delayed_queue.remove_at(i)
			if not _muted:
				_play_stream_pooled(
					item["stream"],
					str(item["bus"]),
					float(item["volume_db"]),
					float(item["pitch_scale"]),
					float(item["jitter"]),
					0.0
				)
		i -= 1


func _process(delta: float) -> void:
	_update_modal_ducking(delta)
	_drain_delayed_queue(delta)
	var fade_speed := float(_data.get("fade_speed", 4.0))
	var duck_linear := db_to_linear(DUCK_ATTENUATION_DB * _duck_blend)
	for id in _players:
		var player: AudioStreamPlayer = _players[id]
		var current := db_to_linear(float(player.volume_db))
		var base_target := 0.0 if _muted else float(_targets.get(id, 0.0))
		var target := base_target * duck_linear
		var gain := lerpf(current, target, 1.0 - exp(-delta * fade_speed))
		player.volume_db = linear_to_db(maxf(gain, 0.0001))
		if gain > 0.0002 and not player.playing and not _muted:
			player.play()
		elif gain <= 0.0002 and player.playing:
			player.stop()


func _exit_tree() -> void:
	if _active == self:
		_active = null
	_modal_ducking = false
	_duck_blend = 0.0
	if DisplayServer.get_name() != "headless":
		var amb_idx := AudioServer.get_bus_index("Ambience")
		if amb_idx >= 0:
			for i in range(AudioServer.get_bus_effect_count(amb_idx)):
				var effect := AudioServer.get_bus_effect(amb_idx, i)
				if effect is AudioEffectLowPassFilter:
					effect.cutoff_hz = DUCK_CUTOFF_OPEN
					break
	_delayed_queue.clear()
	for player in _players.values():
		if is_instance_valid(player):
			player.stop()
	for player in _cues.values():
		if is_instance_valid(player):
			player.stop()
	for player in _sfx_pool:
		if is_instance_valid(player):
			player.stop()
	_players.clear()
	_cues.clear()
	_cue_streams.clear()
	_sfx_pool.clear()
	if is_instance_valid(_cooking_player):
		_cooking_player.stop()
	_cooking_cues.clear()
