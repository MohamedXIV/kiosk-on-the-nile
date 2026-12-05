class_name MerchantReferral
extends RefCounted
## Resolve the player-heard source without creating another knowledge ledger.
static func proof(shop_id: String, offer_id: String, offer: Dictionary, knowledge: KnowledgeBook, journal: InteractionJournal, effects: NarrativeEffects, at: float) -> Dictionary:
 if knowledge==null or journal==null or effects==null:return {}
 var policy: Dictionary=offer.get("referral",{})
 if policy.is_empty():return {}
 var fact:=str(offer.required_fact)
 var source:=str(knowledge.record(StringName(fact)).get("source",""))
 var parts:=source.split("/")
 if parts.size()!=3 or not parts[0].begins_with("conversation_") or not parts[0].trim_prefix("conversation_").is_valid_int() or int(parts[0].trim_prefix("conversation_"))<1:return {}
 if not parts[1].is_valid_int() or int(parts[1])<1 or parts[2]!=str(int(policy.effect_index)) or not effects.applied(source):return {}
 var speech_id:=parts[0]+"/"+parts[1]+"/speech"
 var speech:=journal.event(speech_id)
 if speech.get("chapter")!=parts[0] or speech.get("channel")!="speech" or speech.get("actor")!=policy.speaker or speech.get("text_ref")!=policy.text_ref:return {}
 if not ContentValidation.bounded(speech.get("at"),0,at+0.001):return {}
 var heard_price: Variant=speech.get("parameters",{}).get(policy.price_parameter)
 if heard_price!=String.num(float(offer.price_minor)/100.0,2):return {}
 return {"kind":"heard_referral","shop_id":shop_id,"offer_id":offer_id,"fact_id":fact,"speaker":policy.speaker,"speech_id":speech_id,"effect_id":source,"price_minor":int(offer.price_minor)}
