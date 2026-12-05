class_name CookingFeedbackSurface
extends Control
## Ephemeral presentation only. No simulation clocks, inventory or input ownership.
signal feedback_started(kind: String)
const PULSE_SECONDS := 0.32
const REDRAW_INTERVAL := 1.0 / 12.0
var feedback_kind := ""
var feedback_subject := ""
var feedback_remaining := 0.0
var ambient_heat := false
var ambient_phase := 0.0
var _redraw_elapsed := 0.0

func _ready() -> void:
 visibility_changed.connect(_sync_feedback_processing)
 _sync_feedback_processing()

func _exit_tree() -> void:
 _clear_transient_feedback()
 set_process(false)

func _clear_transient_feedback() -> void:
 feedback_kind="";feedback_subject="";feedback_remaining=0.0;ambient_phase=0.0;_redraw_elapsed=0.0

func pulse(kind: String, subject: String = "") -> void:
 if not is_visible_in_tree() or is_queued_for_deletion():return
 feedback_kind=kind;feedback_subject=subject;feedback_remaining=PULSE_SECONDS
 _redraw_elapsed=0.0;queue_redraw();_sync_feedback_processing()
 feedback_started.emit(kind)

func set_ambient_heat(enabled: bool) -> void:
 if enabled==ambient_heat:return
 ambient_heat=enabled;ambient_phase=0.0;queue_redraw();_sync_feedback_processing()

func _sync_feedback_processing() -> void:
 if not is_visible_in_tree():
  _clear_transient_feedback()
 set_process(is_visible_in_tree() and (ambient_heat or feedback_remaining>0.0))

func _process(delta: float) -> void:
 if not is_visible_in_tree():
  _sync_feedback_processing();return
 var had_pulse:=feedback_remaining>0.0
 feedback_remaining=maxf(0.0,feedback_remaining-delta)
 if ambient_heat:ambient_phase=fposmod(ambient_phase+delta,2.0)
 _redraw_elapsed+=delta
 if had_pulse and feedback_remaining==0.0:
  feedback_kind="";feedback_subject="";queue_redraw()
 elif _redraw_elapsed>=REDRAW_INTERVAL:
  _redraw_elapsed=fposmod(_redraw_elapsed,REDRAW_INTERVAL);queue_redraw()
 if not ambient_heat and feedback_remaining==0.0:set_process(false)

func pulse_fraction(kind: String) -> float:
 return feedback_remaining/PULSE_SECONDS if feedback_kind==kind else 0.0

func draw_feedback_ripple(center: Vector2, radius: float, strength: float) -> void:
 if strength<=0.0:return
 draw_arc(center,radius*(1.0-0.6*strength),0,TAU,32,Color(1.0,0.91,0.72,strength*0.75),1.7,true)

func draw_feedback_steam(center: Vector2, spread: float) -> void:
 if not ambient_heat:return
 for n in range(3):
  var phase:=fposmod(ambient_phase/2.0+float(n)/3.0,1.0)
  var start:=center+Vector2((n-1)*spread,-phase*18.0)
  var points:=PackedVector2Array()
  for segment in range(5):
   points.append(start+Vector2(sin(float(segment)*1.1+phase*TAU)*3.0,-float(segment)*4.0))
  draw_polyline(points,Color(1.0,0.96,0.86,sin(phase*PI)*0.65),2.0,true)
