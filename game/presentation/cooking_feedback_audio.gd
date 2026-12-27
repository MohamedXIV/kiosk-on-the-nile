class_name CookingFeedbackAudio
extends RefCounted
## Original deterministic, quiet one-shots. Generated once by Soundscape, never per gesture.
const RATE := 22050
const GAIN_DB := -16.0
const PROFILES := {
 "measure": {"seconds":0.12,"frequency":1250.0,"noise":0.82,"decay":26.0,"seed":17},
 "cut": {"seconds":0.10,"frequency":230.0,"noise":0.55,"decay":42.0,"seed":23},
 "stir": {"seconds":0.20,"frequency":470.0,"noise":0.78,"decay":14.0,"seed":31},
 "add": {"seconds":0.16,"frequency":160.0,"noise":0.75,"decay":22.0,"seed":47},
}
const EXTENDED_PROFILES := {
 "sizzle": {"seconds":0.24,"frequency":900.0,"noise":0.95,"decay":10.0,"seed":59},
 "fry": {"seconds":0.22,"frequency":620.0,"noise":0.92,"decay":12.0,"seed":67},
 "oven_ding": {"seconds":0.30,"frequency":1480.0,"noise":0.08,"decay":9.0,"seed":73},
 "clink": {"seconds":0.11,"frequency":1820.0,"noise":0.18,"decay":28.0,"seed":83},
 "ui_tap": {"seconds":0.05,"frequency":780.0,"noise":0.25,"decay":55.0,"seed":97},
 "ui_drop": {"seconds":0.09,"frequency":420.0,"noise":0.35,"decay":32.0,"seed":101},
 "mastery": {"seconds":0.32,"frequency":1180.0,"noise":0.06,"decay":8.0,"seed":113},
}

static func _build_from(source: Dictionary) -> Dictionary:
 var streams: Dictionary={}
 for kind in source:
  var profile: Dictionary=source[kind]
  var count:=roundi(float(profile.seconds)*RATE)
  var samples:=PackedByteArray();samples.resize(count*2)
  var rng:=RandomNumberGenerator.new();rng.seed=int(profile.seed)
  var filtered:=0.0
  for i in range(count):
   var t:=float(i)/RATE
   filtered=lerpf(filtered,rng.randf_range(-1.0,1.0),0.32)
   var tone:=sin(TAU*float(profile.frequency)*t)
   var envelope:=minf(1.0,minf(float(i)/100.0,float(count-1-i)/140.0))*exp(-t*float(profile.decay))
   var sample:=lerpf(tone,filtered,float(profile.noise))*envelope*0.65
   samples.encode_s16(i*2,roundi(clampf(sample,-1.0,1.0)*32767.0))
  var stream:=AudioStreamWAV.new()
  stream.format=AudioStreamWAV.FORMAT_16_BITS;stream.mix_rate=RATE;stream.stereo=false
  stream.loop_mode=AudioStreamWAV.LOOP_DISABLED;stream.data=samples
  streams[kind]=stream
 return streams

static func build() -> Dictionary:
 return _build_from(PROFILES)

static func build_extended() -> Dictionary:
 return _build_from(EXTENDED_PROFILES)
