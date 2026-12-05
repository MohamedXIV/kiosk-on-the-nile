class_name PreparedTemperature
extends RefCounted
## Lazy warmth of an individual finished portion, independent of quality and exposure.
## Normalized gameplay warmth, not physical degrees or a food-safety calculation.
const COOL_MINUTES := {"ambient":30.0,"cold":10.0,"warm":30.0}
const OVEN_MINUTES := 8.0
const MICROWAVE_MINUTES := 3.0
const HOT_THRESHOLD := 0.7
const WARM_THRESHOLD := 0.25
const EPSILON := 0.001
static func begin(at: float, warmth: float=1.0) -> Dictionary:
 return {"at":at,"warmth":clampf(warmth,0,1),"active":"","cycles":[]}
static func cooled(warmth: float, minutes: float, context: String="ambient") -> float:
 return maxf(0,warmth-maxf(0,minutes)/float(COOL_MINUTES[context]))
static func duration(mode: String) -> float:
 return MICROWAVE_MINUTES if mode=="microwave" else OVEN_MINUTES
static func heating_warmth(initial: float, minutes: float, mode: String) -> float:
 var target:=duration(mode)
 return cooled(lerpf(initial,1.0,clampf(minutes/target,0,1)),maxf(0,minutes-target))
static func eligible(attributes: Dictionary, definitions: Dictionary) -> bool:
 return attributes.has("temperature") and attributes.get("serving_format")=="plate" and attributes.get("consumption_mode")=="here" and definitions.get(attributes.get("food_id",""),{}).get("oven_reheat",false)
static func slot(device: String) -> String:return device+":reheat"
static func valid(attributes: Dictionary, now: float) -> bool:
 if not attributes.has("temperature"):return true # No invented thermal history for prior saves.
 var state: Variant=attributes.temperature
 var freshness: Variant=attributes.get("freshness")
 if not state is Dictionary or not freshness is Dictionary or not CharacterLifeValidation.keys(state,["at","warmth","active","cycles"]+(["mode"] if state.has("mode") else [])):return false
 if not ContentValidation.number(attributes.get("prepared_at")) or not ContentValidation.number(freshness.get("at")) or not freshness.get("context") in COOL_MINUTES:return false
 if not ContentValidation.bounded(state.at,float(attributes.prepared_at),now) or not is_equal_approx(float(state.at),float(freshness.at)) or not ContentValidation.bounded(state.warmth,0,1) or not state.active is String or not state.cycles is Array:return false
 if state.has("mode") and (state.mode!="microwave" or state.active.is_empty()):return false
 if not state.active.is_empty() and (freshness.context!="ambient" or float(state.warmth)>=HOT_THRESHOLD):return false
 var earliest:=float(attributes.prepared_at)
 for cycle in state.cycles:
  if not cycle is Dictionary or not CharacterLifeValidation.keys(cycle,["device","start","end","warmth"]+(["mode"] if cycle.has("mode") else [])) or not cycle.device is String or cycle.device.is_empty():return false
  if cycle.has("mode") and cycle.mode!="microwave":return false
  if not ContentValidation.bounded(cycle.start,earliest,float(state.at)) or not ContentValidation.bounded(cycle.end,float(cycle.start),float(state.at)) or not ContentValidation.bounded(cycle.warmth,0,HOT_THRESHOLD):return false
  earliest=float(cycle.end)
 return true
static func warmth(attributes: Dictionary, now: float) -> float:
 var state: Dictionary=attributes.temperature
 var elapsed:=maxf(0,now-float(state.at))
 return heating_warmth(float(state.warmth),elapsed,str(state.get("mode","oven"))) if not str(state.active).is_empty() else cooled(float(state.warmth),elapsed,str(attributes.freshness.context))
static func checkpoint(attributes: Dictionary, now: float) -> void:
 if not attributes.has("temperature"):return
 attributes.temperature.warmth=warmth(attributes,now)
 attributes.temperature.at=now
static func start(attributes: Dictionary, device: String, now: float, mode: String="oven") -> void:
 checkpoint(attributes,now)
 attributes.temperature.active=device
 if mode=="microwave":attributes.temperature.mode=mode
 attributes.freshness=FoodFreshness.transition(attributes.freshness,"ambient",now)
static func finish(attributes: Dictionary, now: float) -> void:
 var state: Dictionary=attributes.temperature
 var cycle: Dictionary={"device":state.active,"start":state.at,"end":now,"warmth":state.warmth}
 if state.has("mode"):cycle.mode=state.mode
 state.cycles.append(cycle)
 checkpoint(attributes,now)
 state.active=""
 state.erase("mode")
 attributes.freshness=FoodFreshness.transition(attributes.freshness,"ambient",now)
static func stage(attributes: Dictionary, now: float) -> String:
 if not attributes.has("temperature") or not valid(attributes,now):return ""
 var value:=warmth(attributes,now)
 return "hot" if value>=HOT_THRESHOLD else "warm" if value>=WARM_THRESHOLD else "cold"
static func _cooling_matches(initial: float, elapsed: float, value: float) -> bool:
 return elapsed>=0 and ContentValidation.bounded(value,maxf(0,cooled(initial,elapsed,"cold")-EPSILON),minf(1,cooled(initial,elapsed)+EPSILON))
static func _same_cycle(a: Dictionary,b: Dictionary) -> bool:
 return a.get("mode","oven")==b.get("mode","oven") and a.device==b.device and is_equal_approx(float(a.start),float(b.start)) and is_equal_approx(float(a.end),float(b.end)) and is_equal_approx(float(a.warmth),float(b.warmth))
static func matches(item: Dictionary, proof: Dictionary) -> bool:
 if item.has("temperature")!=proof.has("temperature"):return false
 if not item.has("temperature"):return true
 if not valid(item,INF) or not valid(proof,INF):return false
 var current: Dictionary=item.temperature
 var original: Dictionary=proof.temperature
 if not str(original.active).is_empty() or current.cycles.size()<original.cycles.size():return false
 for index in range(original.cycles.size()):
  if not _same_cycle(current.cycles[index],original.cycles[index]):return false
 var at:=float(original.at)
 var initial:=float(original.warmth)
 for index in range(original.cycles.size(),current.cycles.size()):
  var cycle: Dictionary=current.cycles[index]
  if not _cooling_matches(initial,float(cycle.start)-at,float(cycle.warmth)):return false
  at=float(cycle.end)
  initial=heating_warmth(float(cycle.warmth),at-float(cycle.start),str(cycle.get("mode","oven")))
 return _cooling_matches(initial,float(current.at)-at,float(current.warmth))
## Commit validation: only real slot loading/unloading may change the heating
## evidence. Ordinary storage checkpoints preserve the projected warmth.
static func transition_valid(before: Dictionary, after: Dictionary, now: float) -> bool:
 var a: Dictionary=before.attributes
 var b: Dictionary=after.attributes
 if a.has("temperature")!=b.has("temperature"):return false
 if not a.has("temperature"):return true
 var old: Dictionary=a.temperature
 var new: Dictionary=b.temperature
 if old.active==new.active:
  if not old.active.is_empty():return before.container_id==after.container_id and old==new and a.freshness==b.freshness
  return old.cycles==new.cycles and is_equal_approx(warmth(a,now),warmth(b,now))
 var expected:=a.duplicate(true)
 if old.active.is_empty():
  if before.container_id!="player_hand" or after.container_id!=slot(str(new.active)) or warmth(a,now)>=HOT_THRESHOLD:return false
  start(expected,str(new.active),now,str(new.get("mode","oven")))
 else:
  if not new.active.is_empty() or before.container_id!=slot(str(old.active)) or after.container_id!="player_hand":return false
  finish(expected,now)
 return expected.temperature==new and expected.freshness==b.freshness
