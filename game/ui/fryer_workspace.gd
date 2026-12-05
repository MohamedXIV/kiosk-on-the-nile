class_name FryerWorkspace
extends HeatedBatchWorkspace
## Fryer-specific illustration and copy; shared batch controls remain authoritative.
const Art=preload("res://game/ui/fryer_workspace_art.gd")
func configure(session: GameSession,job: Dictionary,station: StringName,command: Callable,change_heat: Callable) -> void:
 configure_batch(session,job,station,command,change_heat,Art,"fryer","FryerWorkspace")
