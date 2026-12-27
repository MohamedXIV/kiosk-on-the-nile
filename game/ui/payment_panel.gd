class_name PaymentPanel
extends PanelContainer
signal completed(result: ActionResult)
signal withdrawn(result: ActionResult)
var _session: GameSession
var _text: UiText
var _order_id: StringName
var _item_id: StringName
var _heading := SheetControls.label()
var _description := SheetControls.label()
var _feedback := SheetControls.label()
var _choices := VBoxContainer.new()
var _scroll: ScrollContainer
var _elapsed: float=0
var _alternative_accepted: bool=false
var _alternative_declined: bool=false
var _remake_reply: String=""
var _problem: StringName
var _confirm_withdraw: bool=false
func configure(text: UiText, session: GameSession) -> void:
 _session=session;_text=text;theme=text.make_theme()
 SheetControls.dialog(self,560,340)
 theme_type_variation="ReceiptSheet"
 var box := VBoxContainer.new();box.add_theme_constant_override("separation",14);add_child(box)
 SheetControls.header(box,_heading,text,hide)
 var summary := VBoxContainer.new()
 var emblem := TextureRect.new();emblem.texture=CozyTheme.icon_texture("money");emblem.custom_minimum_size=Vector2(44,44);emblem.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;emblem.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;emblem.size_flags_horizontal=Control.SIZE_SHRINK_CENTER;summary.add_child(emblem)
 summary.add_child(_description)
 _feedback.visible=false;summary.add_child(_feedback);summary.add_child(_choices)
 _scroll=SheetControls.scroll(summary);_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;box.add_child(_scroll)
 visibility_changed.connect(func():if not visible:_session.service.end_decision(_order_id))
 LocaleService.current.changed.connect(func():if visible:_refresh())
 hide()
func present(order_id: StringName) -> void:
 _session.service.end_decision(_order_id)
 _order_id=order_id;_feedback.text="";_feedback.visible=false;_alternative_accepted=false;_alternative_declined=false;_remake_reply="";_problem=&"";_confirm_withdraw=false
 var item := _session.cooking.held_item()
 _item_id=item.id if item!=null else &""
 if not _valid():hide();return
 _session.service.begin_decision(_order_id)
 _refresh();show();_scroll.scroll_vertical=0
func _process(delta: float) -> void:
 if not visible:return
 _elapsed+=delta
 if _elapsed<0.25:return
 _elapsed=0
 if not _valid():hide();return
 var order := _session.service.order(_order_id)
 if _session.service.recovery_reason(order,_session.cooking.held_item())!=_problem:_refresh()
func _valid() -> bool:
 var order := _session.service.order(_order_id)
 if order==null or not order.status in [&"pending",&"delivered"] or order.settlement!=&"pending" or not _session.visitors.is_available(order.visit_id):return false
 if order.status==&"pending":
  var item := _session.cooking.held_item()
  if (item.id if item!=null else &"")!=_item_id:return false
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
 var problem := _session.service.recovery_reason(order,item)
 if problem!=_problem:
  _alternative_accepted=false;_alternative_declined=false;_remake_reply="";_feedback.visible=false;_confirm_withdraw=false
  _problem=problem
 if _confirm_withdraw and not already_served and not order.gift_promised:
  _description.text=_text.text("payment_withdraw_confirm",{"food":OutingText.serving(_session,order.quote)})
  _withdraw_button("payment_withdraw_yes",_withdraw_order)
  _withdraw_button("payment_withdraw_back",_back_from_withdraw)
  UiText.refresh_tree(self);return
 if not already_served and item==null:
  _description.text=_text.text("payment_requested_food",{"food":OutingText.serving(_session,order.quote)})
  _add_withdraw(order)
  _choices.add_child(SheetControls.button(_text.text("payment_later"),hide))
  UiText.refresh_tree(self);return
 if problem!=&"":
  _description.text=_text.text("payment_requested_food",{"food":OutingText.serving(_session,order.quote)})
  _description.text+="\n"+_text.text("payment_actual_food",{"food":OutingText.serving(_session,item.snapshot())})
  if not _remake_reply.is_empty():
   _description.text+="\n"+_text.text("payment_remake_keep_food")
   _feedback.text=_text.text(_remake_reply,{"name":actor_name});_feedback.visible=true
   _choices.add_child(SheetControls.button(_text.text("payment_remake"),hide))
   UiText.refresh_tree(self);_scroll.ensure_control_visible.call_deferred(_feedback);return
  var bread_offer := problem==&"wrong_order" and _session.menu.bread_alternative(item,order.quote)
  if not (_alternative_accepted and bread_offer and _session.service.can_substitute(order,item)):
   _alternative_accepted=false
   if problem==&"food_unservable":_description.text+="\n"+_text.text("payment_recovery_unservable")
   elif problem==&"personal_food":_description.text+="\n"+_text.text("payment_recovery_personal")
   elif not bread_offer:_description.text+="\n"+_text.text("payment_alternative_wrong")
   if _alternative_declined and bread_offer:
    _feedback.text=_text.text("payment_alternative_declined");_feedback.visible=true
   if bread_offer and not _alternative_declined:_choices.add_child(SheetControls.button(_text.text("payment_offer_alternative"),_ask_alternative))
   _choices.add_child(SheetControls.button(_text.text("payment_apologize_remake"),_apologize_remake))
   _add_withdraw(order)
   if not bread_offer or _alternative_declined:_choices.add_child(SheetControls.button(_text.text("payment_later"),hide))
   UiText.refresh_tree(self);return
  _description.text+="\n"+_text.text("payment_alternative_accepted",{"name":actor_name})
 var quality: int=int(_session.cooking.freshness(item).grade) if order.status==&"pending" and item!=null else order.served_quality
 var amount: int=order.base_price+int(order.tips[clampi(quality,0,3)])
 if not order.gift_promised:
  var paid := SheetControls.button(_text.text("payment_paid_settle" if already_served else "payment_paid",{"amount":NotebookView.money(amount)}),_choose.bind(&"paid"))
  SheetControls.primary(paid);_choices.add_child(paid)
  var discount := OrderState.voluntary_discount(order.base_price)
  if discount>0:
   _choices.add_child(SheetControls.button(_text.text("payment_discount_settle" if already_served else "payment_discount",{"percent":OrderState.VOLUNTARY_DISCOUNT_PERCENT,"amount":NotebookView.money(amount-discount)}),_choose.bind(&"paid",true)))
 if order.gift_promised or _session.can_offer_hospitality(order.visit_id):_choices.add_child(SheetControls.button(_text.text("payment_gift_settle" if already_served else "payment_gift"),_choose.bind(&"gift")))
 _add_withdraw(order)
 var later := SheetControls.button(_text.text("payment_later"),hide);later.theme_type_variation="QuietButton";_choices.add_child(later)
 for button in _choices.get_children():button.custom_minimum_size=Vector2(0,44)
 UiText.refresh_tree(self)
func _add_withdraw(order: OrderState) -> void:
 if order.status==&"pending" and not order.gift_promised:
  _withdraw_button("payment_withdraw",_ask_withdraw)
func _withdraw_button(key: String, action: Callable) -> void:
 var button := SheetControls.button(_text.text(key),action)
 button.custom_minimum_size=Vector2(0,44);_choices.add_child(button)
func _ask_withdraw() -> void:
 if not _valid():hide();return
 var order := _session.service.order(_order_id)
 if order.status!=&"pending" or order.gift_promised:return
 _confirm_withdraw=true;_feedback.visible=false;_refresh();_scroll.scroll_vertical=0
func _back_from_withdraw() -> void:
 _confirm_withdraw=false;_refresh();_scroll.scroll_vertical=0
func _withdraw_order() -> void:
 if not _valid():hide();return
 if not _confirm_withdraw:return
 var result := _session.withdraw_order(_order_id)
 if not result.ok:_feedback.text=_text.outcome(result);_feedback.visible=true;return
 _confirm_withdraw=false;hide();withdrawn.emit(result)
func _ask_alternative() -> void:
 if not _valid():hide();return
 if _confirm_withdraw or not _remake_reply.is_empty() or _alternative_declined:return
 var order := _session.service.order(_order_id)
 var item := _session.cooking.held_item()
 if item==null or item.id!=_item_id:hide();return
 if _session.service.recovery_reason(order,item)!=&"wrong_order" or not _session.menu.bread_alternative(item,order.quote):_refresh();return
 if not _session.service.can_substitute(order,item):
  _alternative_declined=true;_refresh();return
 _alternative_accepted=true;_feedback.visible=false;_refresh()
func _apologize_remake() -> void:
 if not _valid():hide();return
 if _confirm_withdraw or not _remake_reply.is_empty():return
 var result := _session.apologize_and_remake(_order_id,_item_id)
 if not result.ok:_feedback.text=_text.outcome(result);_feedback.visible=true;return
 _alternative_accepted=false;_alternative_declined=false
 _problem=StringName(result.details.reason)
 _remake_reply="payment_remake_reply_familiar" if result.details.familiar else "payment_remake_reply_fresh" if result.details.reason=="food_unservable" else "payment_remake_reply"
 _refresh()
func _choose(mode: StringName, discounted: bool=false) -> void:
 if not _valid():hide();return
 if _confirm_withdraw or not _remake_reply.is_empty() or _alternative_declined:return
 var result := _session.complete_service(_order_id,mode,_item_id,_alternative_accepted,discounted)
 if not result.ok:
  _refresh();_feedback.text=_text.outcome(result);_feedback.visible=true;return
 hide();completed.emit(result)
