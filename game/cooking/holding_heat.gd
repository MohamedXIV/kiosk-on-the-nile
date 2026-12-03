class_name HoldingHeat
extends RefCounted
## Lazy thermal checkpoint on the actual batch. No per-frame inventory writes.
## Warmth is a gameplay fraction, not a real food-safety temperature.
static func valid_profile(profile: Variant) -> bool:
 if not profile is Dictionary or not CharacterLifeValidation.keys(profile,["medium_damage","high_damage","cool_minutes","reheat_minutes","dry_at"]):return false
 return ContentValidation.bounded(profile.medium_damage,0.01,10) and ContentValidation.bounded(profile.high_damage,float(profile.medium_damage)+0.01,20) and ContentValidation.bounded(profile.cool_minutes,1,180) and ContentValidation.bounded(profile.reheat_minutes,1,180) and ContentValidation.bounded(profile.dry_at,1,99)
static func valid_spec(definition: Dictionary) -> bool:
 return not definition.has("holding_heat") or (RecipeProcesses.supports(definition) and valid_profile(definition.holding_heat))
static func begin(profile: Dictionary, at: float, heat: String) -> Dictionary:
 return {"profile":profile.duplicate(true),"at":at,"heat":heat,"damage":0.0,"warmth":1.0}
static func valid(state: Variant, ready: float, now: float) -> bool:
 if not state is Dictionary or not CharacterLifeValidation.keys(state,["profile","at","heat","damage","warmth"]) or not valid_profile(state.profile):return false
 if not ContentValidation.bounded(state.at,ready,now) or not state.heat in RecipeProcesses.HEATS:return false
 return ContentValidation.bounded(state.warmth,0,1) and ContentValidation.bounded(state.damage,0,minf(100,(float(state.at)-ready)*float(state.profile.high_damage)+0.001))
static func view(state: Dictionary, now: float) -> Dictionary:
 var elapsed:=maxf(0,now-float(state.at))
 var profile: Dictionary=state.profile
 var rate:=float(profile.high_damage) if state.heat=="high" else float(profile.medium_damage) if state.heat=="medium" else 0.0
 var warmth:=clampf(float(state.warmth)+(-elapsed/float(profile.cool_minutes) if state.heat=="off" else elapsed/float(profile.reheat_minutes)),0,1)
 return {"damage":minf(100,float(state.damage)+elapsed*rate),"warmth":warmth}
static func transition(state: Dictionary, now: float, heat: String) -> Dictionary:
 var value:=view(state,now)
 return {"profile":state.profile.duplicate(true),"at":now,"heat":heat,"damage":value.damage,"warmth":value.warmth}
static func damage(attributes: Dictionary, now: float) -> float:
 return float(view(attributes.holding,now).damage) if attributes.has("holding") else 0.0
static func quality(base: float, damage_amount: float) -> float:
 return maxf(0,base-damage_amount)
