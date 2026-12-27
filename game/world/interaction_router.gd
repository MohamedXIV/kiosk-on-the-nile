class_name InteractionRouter
extends RefCounted
var _session: GameSession
var _room: Node
var _target_provider: Callable
var _text: UiText
var touch_controls: bool=false
var context_action_provider: Callable = Callable()
func _init(session: GameSession, room: Node, text: UiText, provider: Callable = Callable()) -> void:
 _session = session
 _room = room
 _text = text
 _target_provider=provider
func nearest() -> InteractionTarget:
 if _room==null or not _session.locations.is_physical(_session.location_id):return null
 var raw_targets: Array[InteractionTarget] = _target_provider.call(true) if _target_provider.is_valid() else _room.interaction_targets(true)
 var targets: Array[InteractionTarget] = []
 for candidate in raw_targets:
  if _can_reach_target(candidate.ground, str(candidate.id)):
   targets.append(candidate)
 var balance: Dictionary = _session.config.section("balance")
 var format: Dictionary = {}
 for key in balance:
  if key.ends_with("_price") or key=="daily_rent": format[key] = str(float(balance[key])/100.0)
  elif key in ["supply_tea","supply_kebda"]: format[key] = balance[key]
 for target in targets:
  target.primary = target.primary.format(format)
  target.secondary = target.secondary.format(format)
  var station := _session.cooking.job(target.id)
  if station!=null:
   target.primary = StationController.new(_session.cooking,"A" if touch_controls else str(_text.data.input.interact_primary[0])).status_label(target.id)
   if station.stage!=&"EMPTY": target.secondary="" if _session.cooking.legacy_busy(target.id) else _text.text("station_options")
   elif station.recipe.rules_id==&"tea" or _session.cooking.process_status(target.id).get("process",false):target.secondary=_text.text("station_options")
  if target.id==&"sign": target.primary=_text.text("close_kiosk") if _session.kiosk_open else _text.text("open_kiosk")
 if _session.locations.is_physical(_session.location_id):
  var person_radius := float(_session.config.section("visitors").interaction_radius)
  for visit in _session.presence.at(_session.location_id):
   if _session.player_ground.distance_squared_to(visit.pose.ground)>person_radius*person_radius:continue
   if not _can_reach_target(visit.pose.ground): continue
   if not _session.presence.is_available(visit.id): continue
   var target := InteractionTarget.new(visit.id,visit.pose.ground,person_radius)
   target.visit_id = visit.id
   var character := _session.presence.profile(visit.character_id)
   var display_name := NotebookView.name(str(visit.character_id),str(character.name))
   var item := _session.cooking.held_item()
   var order := _session.service.pending_for(visit.id)
   var unsettled := _session.service.unsettled_for(visit.id)
   if not (item and order and order.food_id==item.food_id) and order==null and unsettled==null and not _session.narrative.can_talk(visit.id) and not _session.personal.can_open(visit.id): continue
   target.primary = _text.text("serve",{"item":ItemText.instance(_session,_session.items.get_item(StringName(item.id))),"name":display_name}) if item and order and order.food_id==item.food_id else _text.text("talk",{"name":display_name})
   if item and order and item.food_id!=order.food_id and _payment_order(visit.id)!=null:target.primary=_text.text("payment_review_order",{"name":display_name})
   if unsettled!=null:target.primary=_text.text("payment_recover",{"name":display_name})
   targets.append(target)
 for point in _session.contact.points():
  if point.location_id!=str(_session.location_id):continue
  if _session.player_ground.distance_squared_to(point.ground)>pow(float(_session.config.section("suppliers").phone_radius),2):continue
  if not _can_reach_target(point.ground): continue
  var phone := InteractionTarget.new(StringName("phone:"+str(point.host_id)),point.ground,float(_session.config.section("suppliers").phone_radius))
  phone.primary=_text.text("supplier_phone")
  targets.append(phone)
 for slot in _session.visitors.seat_catalog.entries(_session.location_id):
  if _session.player_ground.distance_to(slot.access)>0.65:continue
  if not _can_reach_target(slot.access): continue
  if _session.seat_use.player_slot().get("id","")==slot.id:
   var target := InteractionTarget.new(&"stand",_session.player_ground,0.7);target.primary=_text.text("stand");targets.push_front(target)
  elif _session.seat_use.available(slot):
   var target := InteractionTarget.new(StringName("sit:"+str(slot.id)),slot.access,0.65);target.primary=_text.text("sit");targets.push_front(target)
 var selected := InteractionSelector.nearest(_session.player_ground,targets)
 var people: Array[InteractionTarget]=[]
 for target in targets:
  if not target.visit_id.is_empty():people.append(target)
 var person := InteractionSelector.nearest(_session.player_ground,people)
 if person!=null and selected!=null and selected.visit_id.is_empty():
  var item := _session.cooking.held_item()
  var order := _session.service.pending_for(person.visit_id)
  if item and order and item.food_id==order.food_id:return person
  selected.secondary=person.primary
  selected.secondary_visit_id=person.visit_id
 # General 2-slot automatic distributor: when primary target has no secondary action,
 # automatically assign a second distinct nearby target (or 3D context action like bath/stairs/TV) to [F].
 var ctx: Dictionary = context_action_provider.call() if context_action_provider.is_valid() else {}
 if selected == null:
  if not ctx.is_empty():
   var ctx_target := InteractionTarget.new(&"__world_context__", _session.player_ground, 1.5)
   ctx_target.primary = str(ctx.get("label", ""))
   return ctx_target
  return null
 if selected.secondary.is_empty():
  if not ctx.is_empty():
   selected.secondary = str(ctx.get("label", ""))
   selected.secondary_is_context = true
  else:
   var others: Array[InteractionTarget] = []
   for t in targets:
    if t != selected and t.id != selected.id and not t.primary.is_empty():
     others.append(t)
   var second := InteractionSelector.nearest(_session.player_ground, others)
   if second != null:
    selected.secondary = second.primary
    selected.secondary_target_id = second.id
    selected.secondary_visit_id = second.visit_id
 return selected
func _can_reach_target(target_ground: Vector2, target_id: String = "") -> bool:
 if _session == null or _session.spaces == null: return true
 var ignore_id := ""
 if _room != null and _room.definition != null:
  for data in _room.definition.data.interactions:
   if str(data.get("id","")) == target_id and str(data.get("action","")) == "door":
    ignore_id = str(data.get("door_id",""))
    break
 return _session.spaces.interaction_line_clear(_session.location_id, _session.player_ground, target_ground, ignore_id)
func _payment_order(visit_id: StringName) -> OrderState:
 var pending := _session.service.pending_for(visit_id)
 var item := _session.cooking.held_item()
 if pending!=null and item!=null and (item.food_id==pending.food_id or not _session.service.personal_item.call(item.id)):return pending
 return _session.service.unsettled_for(visit_id)
func execute(secondary: bool) -> ActionResult:
 var target := nearest()
 if target != null and ((not secondary and target.id == &"__world_context__") or (secondary and target.secondary_is_context)):
  return ActionResult.success({"trigger_world_context": true})
 if secondary and target!=null and not target.secondary_visit_id.is_empty():
  _session.hygiene.interrupt_clean()
  var payment := _payment_order(target.secondary_visit_id)
  if payment!=null:return ActionResult.success({"show_payment":str(payment.id)})
  return await _session.person_interaction(target.secondary_visit_id)
 if secondary and target != null and not target.secondary_target_id.is_empty():
  return await _execute_target_by_id(target.secondary_target_id, false)
 if secondary and _session.cooking.held_item() and (target==null or target.secondary.is_empty()): return _session.life.consume_held()
 if target==null: return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"no_target")
 if not target.visit_id.is_empty():
  if secondary: return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"no_secondary")
  var payment := _payment_order(target.visit_id)
  if payment!=null:return ActionResult.success({"show_payment":str(payment.id)})
  var held_before := _session.cooking.held_item()
  var order_before := _session.service.pending_for(target.visit_id)
  var was_serving := held_before != null and order_before != null and order_before.food_id == held_before.food_id
  var pres := await _session.person_interaction(target.visit_id)
  if pres.ok and was_serving: pres.details["physical_hand"] = true
  return pres
 return await _execute_target_by_id(target.id, secondary, not target.secondary.is_empty())
func _execute_target_by_id(target_id: StringName, secondary: bool, has_secondary: bool = false) -> ActionResult:
 if target_id==&"stand" and not secondary:_session.seat_use.stand();return ActionResult.success()
 if str(target_id).begins_with("sit:") and not secondary:return _session.seat_use.sit(str(target_id).trim_prefix("sit:"))
 var station := _session.cooking.job(target_id)
 if secondary and station!=null and (station.stage!=&"EMPTY" or _session.cooking.process_status(target_id).get("process",false)) and not _session.cooking.legacy_busy(target_id):return ActionResult.success({"show_recipes":str(target_id)})
 if str(target_id).begins_with("phone:") and not secondary:return await _session.contact.begin(str(target_id).trim_prefix("phone:"))
 var record: Dictionary = {}
 for data in _room.definition.data.interactions:
  if data.id==str(target_id): record=data;break
 var action: String = record.get("secondary_action","") if secondary and has_secondary else record.get("action","") if not secondary else ""
 if action!="clean":_session.hygiene.interrupt_clean()
 match action:
  "clean":return _with_hand(_session.hygiene.begin_clean(StringName(record.instance_id)))
  "recipes":return ActionResult.success({"show_recipes":str(record.instance_id)})
  "inventory":
   if _session.items.get_container(StringName(record.container_id)).get("kind")=="cold" and _session.items.get_item(_session.inventory.held_id()).get("kind") in ["batch","prepared"]:return _with_hand(_session.inventory.store_held(StringName(record.container_id)))
   return ActionResult.success({"show_inventory":true})
  "toggle_equipment":
   var id := StringName(record.instance_id)
   return _with_hand(_session.equipment.set_enabled(id,not _session.equipment.enabled(id)))
  "surface":
   var result := _session.inventory.put_down(StringName(record.slot_id)) if not _session.inventory.held_id().is_empty() else _session.inventory.pick_up(StringName(record.slot_id))
   if result.ok: _session.cooking.held_changed.emit()
   return _with_hand(result)
  "door": return _with_hand(_session.spaces.set_door_open(StringName(record.door_id),not bool(record.opened)))
  "cook": return _with_hand(_session.cooking.act(StringName(record.station_id)))
  "sugar": return ActionResult.success({"show_recipes":str(record.station_id)})
  "buy_stock": return _session.supplies.buy_stock()
  "buy_fan": return _with_hand(_session.supplies.buy_fan())
  "snack": return _with_hand(_session.life.snack())
  "toggle_fan": return _with_hand(_session.life.toggle_fan())
  "toggle_kiosk": return _with_hand(_session.life.toggle_kiosk())
  "river": return _session.life.look_at_river()
  "travel": return ActionResult.success({"transition":true,"destination":record.destination})
  "sleep":
   _session.routine.bed_id=StringName(str(record.get("instance_id","bed")))
   return ActionResult.success({"choose_sleep":true})
 return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"no_secondary")
func _with_hand(res: ActionResult) -> ActionResult:
 if res != null and res.ok: res.details["physical_hand"] = true
 return res
