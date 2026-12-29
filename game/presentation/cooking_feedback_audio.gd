class_name CookingFeedbackAudio
extends RefCounted
## Original deterministic, warm tactile one-shots. Generated once by Soundscape, never per gesture.
const RATE := 22050
const GAIN_DB := -16.0
const PROFILES := {
	"measure": {"seconds": 0.12, "frequency": 980.0, "harmonic": 1.62, "noise": 0.72, "decay": 26.0, "cutoff": 0.28, "seed": 17},
	"cut": {"seconds": 0.10, "frequency": 250.0, "harmonic": 2.15, "noise": 0.48, "decay": 40.0, "cutoff": 0.24, "seed": 23},
	"stir": {"seconds": 0.20, "frequency": 420.0, "harmonic": 1.50, "noise": 0.68, "decay": 15.0, "cutoff": 0.22, "seed": 31},
	"add": {"seconds": 0.16, "frequency": 185.0, "harmonic": 1.85, "noise": 0.64, "decay": 22.0, "cutoff": 0.20, "seed": 47},
}
const EXTENDED_PROFILES := {
	"sizzle": {"seconds": 0.24, "frequency": 820.0, "harmonic": 1.73, "noise": 0.88, "decay": 11.0, "cutoff": 0.34, "seed": 59},
	"fry": {"seconds": 0.22, "frequency": 560.0, "harmonic": 1.64, "noise": 0.84, "decay": 12.5, "cutoff": 0.30, "seed": 67},
	"oven_ding": {"seconds": 0.30, "frequency": 1318.5, "harmonic": 2.01, "noise": 0.06, "decay": 8.5, "cutoff": 0.42, "seed": 73},
	"clink": {"seconds": 0.11, "frequency": 1480.0, "harmonic": 1.56, "noise": 0.16, "decay": 28.0, "cutoff": 0.38, "seed": 83},
	"ui_tap": {"seconds": 0.055, "frequency": 540.0, "harmonic": 2.15, "noise": 0.32, "decay": 54.0, "cutoff": 0.26, "seed": 97},
	"ui_drop": {"seconds": 0.095, "frequency": 310.0, "harmonic": 1.75, "noise": 0.38, "decay": 32.0, "cutoff": 0.22, "seed": 101},
	"mastery": {"seconds": 0.34, "frequency": 587.33, "harmonic": 1.50, "noise": 0.04, "decay": 7.5, "cutoff": 0.45, "seed": 113},
}


static func _build_from(source: Dictionary) -> Dictionary:
	var streams: Dictionary = {}
	for kind in source:
		var profile: Dictionary = source[kind]
		var count := roundi(float(profile.seconds) * RATE)
		var samples := PackedByteArray()
		samples.resize(count * 2)
		var rng := RandomNumberGenerator.new()
		rng.seed = int(profile.seed)
		var lp1 := 0.0
		var lp2 := 0.0
		var cutoff := float(profile.get("cutoff", 0.26))
		var base_f := float(profile.frequency)
		var harm_ratio := float(profile.get("harmonic", 2.0))
		var noise_mix := float(profile.noise)
		var decay := float(profile.decay)
		var is_mastery := str(kind) == "mastery"
		for i in range(count):
			var t := float(i) / RATE
			var w := rng.randf_range(-1.0, 1.0)
			# 2-pole warm smoothing filter for natural wood/paper/liquid texture
			lp1 = lerpf(lp1, w, cutoff)
			lp2 = lerpf(lp2, lp1, cutoff)
			var filtered := lp2 * 1.45
			var f_inst := base_f * (1.0 - 0.08 * minf(1.0, t * 14.0)) if str(kind) in ["cut", "add", "ui_tap", "ui_drop"] else base_f
			var tone := sin(TAU * f_inst * t) * 0.74 + sin(TAU * f_inst * harm_ratio * t) * 0.26 * exp(-t * decay * 0.45)
			if is_mastery and t >= 0.065:
				var t2 := t - 0.065
				tone = tone * 0.65 + sin(TAU * (base_f * 1.5) * t2) * 0.45 * minf(1.0, t2 / 0.008)
			var envelope := minf(1.0, minf(float(i) / 90.0, float(count - 1 - i) / 140.0)) * exp(-t * decay)
			var sample := lerpf(tone, filtered, noise_mix) * envelope * 0.60
			if i == 0 or i == count - 1:
				sample = 0.0
			samples.encode_s16(i * 2, roundi(clampf(sample, -0.64, 0.64) * 32767.0))
		var stream := AudioStreamWAV.new()
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = RATE
		stream.stereo = false
		stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
		stream.data = samples
		streams[kind] = stream
	return streams


static func build() -> Dictionary:
	return _build_from(PROFILES)


static func build_extended() -> Dictionary:
	return _build_from(EXTENDED_PROFILES)
