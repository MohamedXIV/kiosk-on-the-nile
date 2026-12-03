class_name PaymentPanel
extends PanelContainer
signal completed(result: ActionResult)
var _session: GameSession
var _text: UiText
var _order_id: StringName
var _item_id: StringName
var _heading := SheetControls.label()
var _description := SheetControls.label()
var _feedback := SheetControls.label()
var _choices := VBoxContainer.new()
var _elapsed: float=0
var _alternative_accepted: bool=false
func configure(text: UiText, session: GameSession) -> void:
 _session=session;_text=text;theme=text.make_theme()
 SheetControls.shell(self,720)
 theme_type_variation="ReceiptSheet"
 var box := VBoxContainer.new();box.add_theme_constant_override("separation",14);add_child(box)
 SheetControls.header(box,_heading,text,hide)
 var summary := VBoxContainer.new();box.add_child(summary)
 var emblem := TextureRect.new();emblem.texture=CozyTheme.icon_texture("money");emblem.custom_minimum_size=Vector2(44,44);emblem.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;emblem.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;emblem.size_flags_horizontal=Control.SIZE_SHRINK_CENTER;summary.add_child(emblem)
 summary.add_child(_description)
 var scroll := SheetControls.scroll(_choices);scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;box.add_child(scroll)
 _feedback.visible=false;box.add_child(_feedback)
 visibility_changed.connect(func():if not visible:_session.service.end_decision(_order_id))
 LocaleService.current.changed.connect(func():if visible:_refresh())
 hide()
func present(order_id: StringName) -> void:
 _session.service.end_decision(_order_id)
 _order_id=order_id;_feedback.text="";_feedback.visible=false;_alternative_accepted=false
 var item := _session.cooking.held_item()
 _item_id=item.id if item!=null else &""
 if not _valid():hide();return
 _session.service.begin_decision(_order_id)
 _refresh();show()
func _process(delta: float) -> void:
 if not visible:return
 _elapsed+=delta
 if _elapsed<0.25:return
 _elapsed=0
 if not _valid():hide()
func _valid() -> bool:
 var order := _session.service.order(_order_id)
 if order==null or not order.status in [&"pending",&"delivered"] or order.settlement!=&"pending" or not _session.visitors.is_available(order.visit_id):return false
 var visit: VisitState=_session.visitors.visits[str(order.visit_id)]
 return _session.location_id==visit.pose.location_id and _session.player_ground.distance_to(visit.pose.ground)<=float(_session.config.section("visitors").interaction_radius)
func _refresh() -> void:
 if not _valid():hide();return
 var order := _session.service.order(_order_id)
 var visit: VisitState=_session.visitors.visits[str(order.visit_id)]
 var actor_name := NotebookView.name(str(visit.character_id),str(_session.visitors.character(visit.character_id).name))
 _heading.text=_text.text("payment_heading",{"name":actor_name})
 var already_served := order.status==&"delivered"
 var description := "payment_unsettled_promised" if order.gift_promised else "payment_unsettled"
 if not already_served:description="payment_promised" if order.gift_promised else "payment_choose"
 _description.text=_text.text(description,{"food":OutingText.serving(_session,order.quote)})
 SheetControls.clear(_choices)
 var item := _session.cooking.held_item()
 var mismatch := not already_served and item!=null and not _session.menu.matches(item,order.quote)
 if mismatch:
  _description.text+="\n"+_text.text("payment_actual_food",{"food":OutingText.serving(_session,item.snapshot())})
  if not _session.menu.bread_alternative(item,order.quote):
   _description.text+="\n"+_text.text("payment_alternative_wrong")
   _choices.add_child(SheetControls.button(_text.text("payment_remake"),hide))
   UiText.refresh_tree(self);return
  if not _alternative_accepted:
   _choices.add_child(SheetControls.button(_text.text("payment_offer_alternative"),_ask_alternative))
   _choices.add_child(SheetControls.button(_text.text("payment_remake"),hide))
   UiText.refresh_tree(self);return
  _description.text+="\n"+_text.text("payment_alternative_accepted",{"name":actor_name})
 var quality: int=int(_session.cooking.freshness(item).grade) if order.status==&"pending" and item!=null else order.served_quality
 var amount: int=order.base_price+int(order.tips[clampi(quality,0,3)])
 if not order.gift_promised:
  var paid := SheetControls.button(_text.text("payment_paid_settle" if already_served else "payment_paid",{"amount":NotebookView.money(amount)}),_choose.bind(&"paid"))
  SheetControls.primary(paid);_choices.add_child(paid)
 if order.gift_promised or _session.can_offer_hospitality(order.visit_id):_choices.add_child(SheetControls.button(_text.text("payment_gift_settle" if already_served else "payment_gift"),_choose.bind(&"gift")))
 var later := SheetControls.button(_text.text("payment_later"),hide);later.theme_type_variation="QuietButton";_choices.add_child(later)
 for button in _choices.get_children():button.custom_minimum_size=Vector2(0,44)
 UiText.refresh_tree(self)
func _ask_alternative() -> void:
 if not _valid():hide();return
 var order := _session.service.order(_order_id)
 var item := _session.cooking.held_item()
 if item==null or item.id!=_item_id:hide();return
 if not _session.service.can_substitute(order,item):
  _feedback.text=_text.text("payment_alternative_declined");_feedback.visible=true;return
 _alternative_accepted=true;_feedback.visible=false;_refresh()
func _choose(mode: StringName) -> void:
 if not _valid():hide();return
 var result := _session.complete_service(_order_id,mode,_item_id,_alternative_accepted)
 if not result.ok:_feedback.text=_text.outcome(result);_feedback.visible=true;return
 hide();completed.emit(result)
