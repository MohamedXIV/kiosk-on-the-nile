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

static func build() -> Dictionary:
 var streams: Dictionary={}
 for kind in PROFILES:
  var profile: Dictionary=PROFILES[kind]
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
