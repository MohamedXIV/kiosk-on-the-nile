extends SceneTree
## Render the real inventory with purchased and placed stock, then click the
## shipping restock action. Synthetic desktop input, not device acceptance.
const RetailFixture=preload("res://tests/test_retail_stock.gd")
var session: GameSession
var panel: InventoryPanel
func _initialize() -> void:call_deferred("_run")
func _require(ok: bool, stage: String) -> bool:
 if ok:return true
 push_error("RETAIL_SMOKE_FAILED: "+stage);quit(1);return false
func _purchase(shop: StringName, offer: String, request: StringName) -> Dictionary:
 var quote:=session.shops.quote(shop,[{"offer_id":offer,"quantity":1}])
 if not quote.ok:return {}
 var result:=session.shops.purchase(quote.details.quote,request)
 return result.details.receipt.granted[0] if result.ok else {}
func _run() -> void:
 root.size=Vector2i(844,390);root.content_scale_size=root.size
 var store:=ContentStore.new();root.add_child(store)
 if not _require(store.load_directory("res://content").ok,"content"):return
 var locale:=LocaleService.new()
 if not _require(locale.configure(store.bundle()).ok,"locale"):return
 session=GameSession.new();root.add_child(session)
 if not _require(session.configure(SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)).ok,"session"):return
 session.start_new()
 if not _require(session.travel.depart(&"market").ok,"market departure"):return
 var fixture:=RetailFixture.new();fixture._finish_leg(session)
 var shelf:=_purchase(&"homewares","snack_shelf",&"smoke_shelf")
 var cooler:=_purchase(&"appliances","display_cooler",&"smoke_cooler")
 var chips:=_purchase(&"market","retail_chips",&"smoke_chips")
 var water:=_purchase(&"market","retail_water",&"smoke_water")
 if not _require(not shelf.is_empty() and not cooler.is_empty() and not chips.is_empty() and not water.is_empty(),"purchase"):return
 var bag:=StringName(session.travel.journey.data.purchase_container_id)
 if not _require(session.travel.begin_return(&"kiosk").ok,"return"):return
 fixture._finish_leg(session);session.running=false
 for grant in [shelf,cooler]:
  if not _require(fixture._place_floor(session,StringName(grant.item_id)),"place display"):return
 var initial_balance:=session.wallet.balance
 var hud:=Hud.new();root.add_child(hud);hud.configure(UiText.new(store.section("ui")));hud.bind(session)
 panel=InventoryPanel.new();hud.add_child(panel);panel.configure(UiText.new(store.section("ui")),session)
 var cases: Array[Dictionary]=[{"lang":"en","host":shelf,"goods":chips,"kind":"retail_shelf","count":12},{"lang":"ar_EG","host":cooler,"goods":water,"kind":"retail_cooler","count":6}]
 for entry in cases:
  if not _require(locale.set_locale(entry.lang).ok,"language"):return
  fixture._approach(session,StringName(entry.host.item_id))
  panel._filter.select(InventoryPanel.KINDS.find("purchase_bag"))
  panel._active_container_id=str(bag)
  panel._selected_item_id=str(entry.goods.item_id)
  panel.open();UiText.refresh_tree(hud);hud.suppress_prompts()
  for frame in range(12):await process_frame
  var destination:=str(entry.host.item_id)+":"+str(entry.kind)
  var stock: Button
  for button in panel._inspector_box.find_children("*","Button",true,false):
   if button.get_meta("inventory_focus","")=="stock:"+str(entry.goods.item_id)+":"+destination:stock=button;break
  if not _require(is_instance_valid(stock) and not stock.disabled,"stock button "+entry.lang):return
  var insp_scroll := panel._inspector_box.get_parent() as ScrollContainer
  var scroll_host: ScrollContainer = insp_scroll if insp_scroll != null else panel._grid_scroll
  scroll_host.ensure_control_visible(stock)
  for frame in range(6):await process_frame
  var rect:=stock.get_global_rect()
  if not _require(rect.size.y>=44 and scroll_host.get_global_rect().grow(1).encloses(rect) and root.get_visible_rect().grow(1).encloses(panel.get_global_rect()),"compact action bounds "+entry.lang):return
  if not _require(stock.text.begins_with("Stock" if entry.lang=="en" else "رصّ"),"localized action"):return
  var out:=OS.get_environment("RETAIL_CAPTURE_DIR")
  if not out.is_empty():
   await RenderingServer.frame_post_draw
   if not _require(root.get_texture().get_image().save_png(out.path_join("retail-"+entry.lang+".png"))==OK,"capture"):return
  for pressed in [true,false]:
   if entry.lang=="ar_EG":
    # Native screen-touch event with Godot's mouse emulation, not a phone.
    var touch:=InputEventScreenTouch.new();touch.index=0;touch.pressed=pressed;touch.position=rect.get_center()
    Input.parse_input_event(touch)
   else:
    var event:=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.pressed=pressed;event.position=rect.get_center();event.global_position=event.position
    root.push_input(event,true)
   await process_frame
  for frame in range(6):await process_frame
  if not _require(session.items.get_item(StringName(entry.goods.item_id)).container_id==destination and int(session.items.get_item(StringName(entry.goods.item_id)).quantity)==entry.count and session.wallet.balance==initial_balance,"actual stock transfer "+entry.lang):return
  print("RETAIL_UI_PASS ",entry.lang," ",rect.size," stock=",entry.count," input=","screen-touch" if entry.lang=="ar_EG" else "mouse")
  panel.hide()
 # Controlled visitor arrival (not a full movement playthrough). The choice,
 # stock debit, receipt and wallet go through shipping simulation commands.
 session.kiosk_open=true
 var visitor:=session.visitors.spawn(&"youssef")
 if not _require(visitor!=null,"retail visitor"):return
 visitor.pose.ground=visitor.destination;session.visitors._arrived(visitor)
 visitor.decision_remaining=0;session.character_life._rng.seed=14
 session.visitors._consider_purchase(visitor,1000)
 if not _require(visitor.retail_product!=&"","real retail choice"):return
 visitor.pose.ground=visitor.destination;session.visitors._arrived(visitor)
 var receipt:Dictionary=session.service.retail_sales.get(str(visitor.id),{})
 if not _require(not receipt.is_empty() and session.wallet.balance==initial_balance+int(receipt.payment),"retail settlement"):return
 var kind:String=session.items.definition(StringName(receipt.product_id)).retail_display
 var sold_container:=str(receipt.stock.container_id)
 for lang in ["en","ar_EG"]:
  if not _require(locale.set_locale(lang).ok,"sale language"):return
  panel._filter.select(InventoryPanel.KINDS.find(kind))
  panel._active_container_id=sold_container
  panel._selected_item_id=str(receipt.stock.id)
  panel.open();UiText.refresh_tree(hud);hud.suppress_prompts()
  for frame in range(12):await process_frame
  var sale_label:Label
  var price_label:Label
  for label in panel._inspector_box.find_children("*","Label",true,false):
   if label.text.begins_with("Last sale" if lang=="en" else "آخر بيعة"):sale_label=label
   if label.text.begins_with("Sale price" if lang=="en" else "سعر البيع"):price_label=label
  if not _require(is_instance_valid(sale_label) and is_instance_valid(price_label),"retail receipt and price "+lang):return
  var insp_scroll := panel._inspector_box.get_parent() as ScrollContainer
  var scroll_host: ScrollContainer = insp_scroll if insp_scroll != null else panel._grid_scroll
  scroll_host.ensure_control_visible(sale_label)
  for frame in range(6):await process_frame
  if not _require(scroll_host.get_global_rect().grow(1).encloses(sale_label.get_global_rect()),"retail receipt reachable "+lang):return
  var out:=OS.get_environment("RETAIL_CAPTURE_DIR")
  if not out.is_empty():
   await RenderingServer.frame_post_draw
   if not _require(root.get_texture().get_image().save_png(out.path_join("retail-sale-"+lang+".png"))==OK,"sale capture"):return
  print("RETAIL_SALE_UI_PASS ",lang," product=",receipt.product_id," payment=",receipt.payment," display=",receipt.display_id)
  panel.hide()
 if not _require(IngredientLots.validate_session(session).ok,"lot conservation"):return
 print("RETAIL_SMOKE_PASS")
 hud.queue_free();session.queue_free();store.queue_free();await process_frame;quit()
