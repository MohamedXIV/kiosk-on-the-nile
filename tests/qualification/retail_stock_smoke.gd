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
  panel._selected_items[str(bag)]=entry.goods.item_id
  panel.open();UiText.refresh_tree(hud);hud.suppress_prompts()
  for frame in range(12):await process_frame
  var destination:=str(entry.host.item_id)+":"+str(entry.kind)
  var stock: Button
  for button in panel._rows.find_children("*","Button",true,false):
   if button.get_meta("inventory_focus","")=="stock:"+str(entry.goods.item_id)+":"+destination:stock=button;break
  if not _require(is_instance_valid(stock) and not stock.disabled,"stock button "+entry.lang):return
  panel._scroll.ensure_control_visible(stock)
  for frame in range(6):await process_frame
  var rect:=stock.get_global_rect()
  if not _require(rect.size.y>=44 and panel._scroll.get_global_rect().grow(1).encloses(rect) and root.get_visible_rect().grow(1).encloses(panel.get_global_rect()),"compact action bounds "+entry.lang):return
  if not _require(stock.text.begins_with("Stock" if entry.lang=="en" else "رصّ"),"localized action"):return
  var out:=OS.get_environment("RETAIL_CAPTURE_DIR")
  if not out.is_empty():
   await RenderingServer.frame_post_draw
   if not _require(root.get_texture().get_image().save_png(out.path_join("retail-"+entry.lang+".png"))==OK,"capture"):return
  for pressed in [true,false]:
   var event:=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.pressed=pressed;event.position=rect.get_center();event.global_position=event.position
   root.push_input(event,true);await process_frame
  for frame in range(6):await process_frame
  if not _require(session.items.get_item(StringName(entry.goods.item_id)).container_id==destination and int(session.items.get_item(StringName(entry.goods.item_id)).quantity)==entry.count and session.wallet.balance==initial_balance,"actual stock transfer "+entry.lang):return
  print("RETAIL_UI_PASS ",entry.lang," ",rect.size," stock=",entry.count)
  panel.hide()
 if not _require(IngredientLots.validate_session(session).ok,"lot conservation"):return
 print("RETAIL_SMOKE_PASS")
 hud.queue_free();session.queue_free();store.queue_free();await process_frame;quit()
