class_name ConversationSession
extends RefCounted
const CNE_FREE_CHAT_ENCOUNTER := &"cne_free_chat"
const CNE_AMBIENT_ENCOUNTER := &"cne_ambient"
var id: StringName
var encounter_id: StringName
var participants := PackedStringArray()
var runtime: InkRuntime
var current := NarrativeTypes.Frame.new()
var beat: int = 0
var heard_beat: int = 0
var elapsed: float = 0
var choice_elapsed: float = 0
var optional: bool = false
var finished: bool = false
var context_extra: Dictionary = {}
var topic_selection: Dictionary = {}
var is_cne: bool = false
var cne_channel: String = ""
var cne_last_intent_id: String = ""
var cne_prompts: Array[Dictionary] = []
var cne_last_reply: Dictionary = {}
func choice_id(choice: Dictionary) -> StringName:
 return StringName("%s:%d:%s" % [id,beat,choice.id])
func is_cne_session() -> bool:
 return is_cne or encounter_id in [CNE_FREE_CHAT_ENCOUNTER,CNE_AMBIENT_ENCOUNTER]
func snapshot() -> Dictionary:
 var rt: Dictionary = runtime.snapshot() if runtime else {}
 if is_cne_session():
  rt = {"cne":true,"channel":cne_channel,"last_intent_id":cne_last_intent_id,"prompts":cne_prompts.duplicate(true),"frame":current.to_dict()}
 return {"id":str(id),"encounter_id":str(encounter_id),"participants":Array(participants),"beat":beat,"heard_beat":heard_beat,"elapsed":elapsed,"choice_elapsed":choice_elapsed,"optional":optional,"finished":finished,"topic_selection":topic_selection.duplicate(true),"context_extra":context_extra.duplicate(true),"runtime":rt}
