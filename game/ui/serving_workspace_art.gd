class_name ServingWorkspaceArt
extends CookingFeedbackSurface
## Tactile pixel-art serving & layered sandwich assembly preview. Never owns stock.
const SURFACE:=Vector2(420,136)
const BOARD:=Rect2(172,10,232,116)
const CENTER:=Vector2(288,68)
const PAN_SOURCE:=Rect2(12,16,144,104)
const PAN_CENTER:=Vector2(82,64)
const MAX_DISPLAYED_PIECES:=24
const PIECES_PER_PORTION:=4
var accepts: Callable
var transfer: Callable
var scoop_payload: Callable
var _remaining:=0
var _scoop_action: String=""
var food_id: String=""
var _draft: Dictionary={}
func _init() -> void:
 custom_minimum_size.y=148;mouse_filter=Control.MOUSE_FILTER_STOP
func update_state(draft: Dictionary,remaining: int=0,scoop_action: String="") -> void:
 if _draft==draft and _remaining==remaining and _scoop_action==scoop_action:return
 _draft=draft.duplicate(true);_remaining=remaining;_scoop_action=scoop_action;queue_redraw()
func _factor() -> float:return minf(size.x/SURFACE.x,size.y/SURFACE.y)
func _point(position: Vector2) -> Vector2:return (position-(size-SURFACE*_factor())*0.5)/maxf(0.001,_factor())
func surface_position(point: Vector2) -> Vector2:return (size-SURFACE*_factor())*0.5+point*_factor()
func _scoop_payload_at(position: Vector2) -> Dictionary:
 if _factor()<=0.0 or not PAN_SOURCE.has_point(_point(position)) or not scoop_payload.is_valid():return {}
 return scoop_payload.call()
func _get_drag_data(position: Vector2) -> Variant:
 var payload:=_scoop_payload_at(position)
 if payload.is_empty():return null
 var preview:=ItemGlyph.new()
 preview.configure({},"sausage" if food_id=="sausage" else "kebda_portion");preview.size=Vector2(56,56)
 set_drag_preview(preview)
 return payload
func _can_drop_data(position: Vector2,data: Variant) -> bool:
 var ok: bool = _factor()>0.0 and BOARD.has_point(_point(position)) and accepts.is_valid() and bool(accepts.call(data))
 set_drop_highlight(ok)
 return ok
func _drop_data(position: Vector2,data: Variant) -> void:
 set_drop_highlight(false)
 if _can_drop_data(position,data) and transfer.is_valid():
  pulse("add")
  transfer.call(data)
func _oval(center: Vector2,radii: Vector2,color: Color) -> void:
 var points:=PackedVector2Array()
 for i in range(48):points.append(center+Vector2.from_angle(TAU*float(i)/48)*radii)
 draw_colored_polygon(points,color)
func _draw_pan() -> void:
 # Preview only: remove the staged amount from the pictured source,
 # while the real batch remains unchanged until confirmation.
 if not _scoop_action.is_empty():
  draw_rect(PAN_SOURCE,Color("#efdbb3"));draw_rect(PAN_SOURCE,Color("#56796c"),false,2)
 draw_line(Vector2(44,85),Vector2(20,109),Color("#523d30"),12,true)
 _oval(PAN_CENTER,Vector2(58,42),Color("#51443b"))
 _oval(PAN_CENTER-Vector2(0,3),Vector2(53,36),Color("#242b2b"))
 var staged:=int(_draft.get("filling_units",1)) if _draft.get("scooped",false) else 0
 for i in range(mini(MAX_DISPLAYED_PIECES,maxi(0,_remaining-staged)*PIECES_PER_PORTION)):
  var point:=PAN_CENTER+Vector2.from_angle(float(i)*2.4)*sqrt(float(i+1))*Vector2(10,6)
  draw_rect(Rect2(point-Vector2(5,3),Vector2(10,6)),Color("#a45c37" if food_id=="sausage" else "#925f39"))
  if i%4==0:draw_circle(point,3,Color("#85934d"))
 draw_line(Vector2(103,61),Vector2(133,32),Color("#bcbdb0"),6,true)
 _oval(Vector2(96,68),Vector2(15,10),Color("#bcbdb0"))
 _oval(Vector2(96,67),Vector2(11,6),Color("#796f60"))
 if not _scoop_action.is_empty():
  draw_line(Vector2(142,68),Vector2(164,68),Color("#56796c"),3,true)
  draw_polyline(PackedVector2Array([Vector2(157,61),Vector2(164,68),Vector2(157,75)]),Color("#56796c"),3,true)
func _draw() -> void:
 var factor:=_factor();draw_set_transform((size-SURFACE*factor)*0.5,0,Vector2.ONE*factor)
 draw_rect(Rect2(Vector2.ZERO,SURFACE),Color("#cbb18a"))
 for y in [17,51,85,119]:draw_line(Vector2(0,y),Vector2(SURFACE.x,y),Color("#b59b75"),1)
 _draw_pan()
 draw_rect(BOARD,Color("#e2cdab"));draw_rect(BOARD,Color("#8b755a"),false,1.5)
 var format: String=_draft.get("format","")
 if format.is_empty():
  draw_arc(CENTER,40,0,TAU,48,Color("#a68c68"),2,true);draw_line(CENTER-Vector2(10,0),CENTER+Vector2(10,0),Color("#a68c68"),2);draw_line(CENTER-Vector2(0,10),CENTER+Vector2(0,10),Color("#a68c68"),2)
  draw_stage_border(SURFACE)
  return
 if format=="sandwich":
  _oval(CENTER,Vector2(86,39),Color("#92663f"));_oval(CENTER-Vector2(0,3),Vector2(83,36),Color("#d5a15d"));_oval(CENTER-Vector2(0,4),Vector2(74,27),Color("#f3d69e"))
 elif format=="sandwich_fino":
  _oval(CENTER,Vector2(92,29),Color("#98683d"));_oval(CENTER-Vector2(0,3),Vector2(89,26),Color("#d3a05f"));_oval(CENTER-Vector2(0,4),Vector2(80,17),Color("#f2d7a0"))
 else:
  _oval(CENTER,Vector2(72,50),Color("#8a8e87"));_oval(CENTER-Vector2(0,3),Vector2(69,47),Color("#f0eee2"));_oval(CENTER-Vector2(0,3),Vector2(56,36),Color("#c9cbc1"))
 if _draft.get("scooped",false):
  for i in range(24+12*(int(_draft.get("filling_units",1))-1)):
   var p:=CENTER+Vector2.from_angle(i*2.39996)*sqrt(float(i+1))*Vector2(12,5.5)
   draw_set_transform((size-SURFACE*factor)*0.5+p*factor,float(i)*0.71,Vector2.ONE*factor)
   if food_id=="sausage" and i%5!=0:
    draw_line(Vector2(-5,0),Vector2(5,0),Color("#63351f"),9,true)
    draw_line(Vector2(-5,0),Vector2(5,0),Color("#a45c37"),7,true)
   else:
    draw_rect(Rect2(-7,-4,14,8),Color("#738447" if i%5==0 else "#79452c"));draw_rect(Rect2(-7,-4,14,8),Color("#513824"),false,0.7)
  draw_set_transform((size-SURFACE*factor)*0.5,0,Vector2.ONE*factor)
  if "cheese" in _draft.get("additions",[]):
   for x in [-35,-12,12,35]:draw_line(CENTER+Vector2(x,-15),CENTER+Vector2(x+10,13),Color("#f3d58a"),4,true)
  if "chili" in _draft.get("additions",[]):
   for x in [-40,-20,0,20,40]:draw_circle(CENTER+Vector2(x,6*sin(float(x))),3.5,Color("#ae422b"))
  if "tahini" in _draft.get("additions",[]):
   for x in [-42,-21,0,21,42]:draw_line(CENTER+Vector2(x,-10),CENTER+Vector2(x+7,8),Color("#e5d5af"),4,true)
  if "pickles" in _draft.get("additions",[]):
   for x in [-32,-8,16,40]:
    draw_circle(CENTER+Vector2(x,5),7,Color("#667f37"));draw_circle(CENTER+Vector2(x,5),4,Color("#adba69"))
 if _draft.get("takeaway",false):
  draw_colored_polygon(PackedVector2Array([CENTER+Vector2(-86,-28),CENTER+Vector2(-30,32),CENTER+Vector2(62,32),CENTER+Vector2(86,-24),CENTER+Vector2(86,48),CENTER+Vector2(-86,48)]),Color("#ece4cf"))
  draw_line(CENTER+Vector2(-86,-28),CENTER+Vector2(-30,32),Color("#ad9e82"),1.5);draw_line(CENTER+Vector2(86,-24),CENTER+Vector2(62,32),Color("#ad9e82"),1.5)
 draw_drop_highlight(BOARD, drop_highlight)
 draw_feedback_ripple(CENTER, 56.0, pulse_fraction("add"))
 draw_mastery_sparkles(CENTER)
 draw_stage_border(SURFACE)
