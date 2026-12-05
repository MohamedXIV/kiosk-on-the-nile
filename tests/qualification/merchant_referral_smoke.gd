extends SceneTree
## Controlled native compact panel input with actual Ink hearing, not device acceptance.
const Fixture=preload("res://tests/test_retail_stock.gd")
func _initialize()->void:call_deferred("_run")
func _require(ok:bool,stage:String)->bool:
 if not ok:push_error("REFERRAL_SMOKE_FAILED: "+stage);quit(1)
 return ok
func _frames(n:int=6)->void:
 for i in range(n):await process_frame
func _press(button:Button,lang:String)->bool:
 if not is_instance_valid(button) or button.disabled or not button.is_visible_in_tree():return false
 var ancestor:=button.get_parent()
 while ancestor!=null:
  if ancestor is ScrollContainer:ancestor.ensure_control_visible(button)
  ancestor=ancestor.get_parent()
 await _frames()
 var rect:=button.get_global_rect()
 if rect.size.y<40 or not root.get_visible_rect().grow(1).encloses(rect):return false
 for pressed in [true,false]:
  if lang=="ar_EG":
   var touch:=InputEventScreenTouch.new();touch.index=0;touch.pressed=pressed;touch.position=rect.get_center();Input.parse_input_event(touch)
  else:
   var event:=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.pressed=pressed;event.position=rect.get_center();event.global_position=event.position;root.push_input(event,true)
  await _frames(2)
 await _frames()
 return true
func _capture(name:String)->bool:
 var out:=OS.get_environment("REFERRAL_CAPTURE_DIR")
 if out.is_empty():return true
 await RenderingServer.frame_post_draw
 return root.get_texture().get_image().save_png(out.path_join(name+".png"))==OK
func _run()->void:
 root.size=Vector2i(844,390);root.content_scale_size=root.size
 var store:=ContentStore.new();root.add_child(store)
 if not _require(store.load_directory("res://content").ok,"content"):return
 var locale:=LocaleService.new()
 if not _require(locale.configure(store.bundle()).ok,"locale"):return
 var config:=SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var fixture:=Fixture.new()
 for lang in ["en","ar_EG"]:
  if not _require(locale.set_locale(lang).ok,"locale "+lang):return
  var session:=GameSession.new();root.add_child(session)
  if not _require(session.configure(config).ok,"session"):return
  session.start_new();session.running=false
  if not _require(session.travel.depart(&"market").ok,"market"):return
  fixture._finish_leg(session)
  var text:=UiText.new(store.section("ui"))
  var hud:=Hud.new();root.add_child(hud);hud.configure(text);hud.bind(session)
  var panel:=ShopPanel.new();hud.add_child(panel);panel.configure(text,session);panel.present(&"appliances");hud.suppress_prompts()
  await _frames(12)
  if not _require(panel.visible and panel._offer("amgad_fan").is_empty(),"unheard offer hidden "+lang):return
  panel.hide();hud.queue_free();await _frames()
  if not _require(session.travel.begin_return(&"kiosk").ok,"return"):return
  fixture._finish_leg(session);session.clock.elapse_minutes(1440)
  var guest:=session.visitors.spawn(&"amgad")
  if not _require(guest!=null,"guest"):return
  guest.pose.ground=guest.destination;session.visitors._arrived(guest);session.player_ground=guest.pose.ground
  var opened:=await session.narrative.start(&"amgad",PackedStringArray([str(guest.id)]),{"requested_topic":"fan_referral","mode":0})
  if not _require(opened.ok and session.shops.referral_known(&"KNOWN_CHEAP_FAN"),"heard source "+lang):return
  session.narrative.cancel_all()
  if not _require(session.supplies.buy_fan().ok,"phone journey "+lang):return
  fixture._finish_leg(session)
  hud=Hud.new();root.add_child(hud);hud.configure(text);hud.bind(session)
  panel=ShopPanel.new();hud.add_child(panel);panel.configure(text,session);panel.present();hud.suppress_prompts()
  panel._search.text="fan";panel._render_cards();await _frames(12)
  var card:ProductCard
  for child in panel._cards.get_children():
   if child is ProductCard and child.get_meta("offer_id","")=="amgad_fan":card=child
  if not _require(card!=null and await _press(card._button,lang),"offer reachable "+lang):return
  if not _require(panel._selected.get("id")=="amgad_fan" and "35.00" in panel._details.text,"visible exact price "+lang):return
  if not _require(await _capture("referral-offer-"+lang),"capture offer"):return
  if not _require(await _press(panel._add,lang),"add "+lang):return
  if not _require(await _press(panel._switch_page,lang),"basket "+lang):return
  if not _require(await _press(panel._review_button,lang),"review "+lang):return
  if not _require(panel._quote!=null and panel._quote.total_minor==3500 and panel._quote.lines[0].pricing_source.speaker=="amgad","quote "+lang):return
  if not _require(await _capture("referral-quote-"+lang),"capture quote"):return
  var wallet:=session.wallet.balance
  if not _require(await _press(panel._confirm,lang),"confirm "+lang):return
  if not _require(panel._bought and session.wallet.balance==wallet-3500 and session.items.instances(&"fan").size()==1,"settlement "+lang):return
  if not _require(panel._quote==null and panel._confirm.disabled and panel._offer("amgad_fan").is_empty(),"one purchase "+lang):return
  print("REFERRAL_UI_PASS ",lang," amount=3500 input=","screen-touch" if lang=="ar_EG" else "mouse")
  hud.queue_free();session.queue_free();await _frames()
 store.queue_free();await _frames();print("REFERRAL_SMOKE_PASS");quit(0)
