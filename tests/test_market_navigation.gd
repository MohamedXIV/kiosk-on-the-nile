extends RefCounted

func run(check, tree) -> void:
 var store := ContentStore.new()
 var loaded := store.load_directory("res://content")
 check.case("market_hub_content_and_route")
 check.is_true(loaded.ok)
 if not loaded.ok:
  print(loaded.message_key,loaded.details);store.free();return
 var locale := LocaleService.new();check.is_true(locale.configure(store.bundle()).ok)
 var text := UiText.new(store.section("ui"))
 var session := GameSession.new();tree.root.add_child(session)
 var configured := session.configure(SessionConfig.new(store.bundle(),store.fingerprint,store.source_root))
 check.is_true(configured.ok)
 if not configured.ok:
  session.queue_free();store.free();return
 session.start_new()
 var viewport := SubViewport.new();viewport.size=Vector2i(1280,720);tree.root.add_child(viewport)
 var host := Control.new();viewport.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var backdrop := MarketBackdrop.mount(host)
 var hub := MarketHub.new();host.add_child(hub);hub.configure(text,session)
 var shop := ShopPanel.new();host.add_child(shop);shop.configure(text,session);shop.market_closed.connect(hub.close_shop)
 hub.present();backdrop.present(session);check.is_true(not hub.visible and not backdrop.visible)
 check.is_true(session.travel.depart(&"market").ok)
 hub.present();check.is_true(not hub.visible)
 var remaining := float(session.travel.journey.data.due_at)-session.clock.world_minutes
 session.clock.elapse_minutes(remaining);session.travel.tick({});session.running=false
 hub.present();shop.present(hub.selected_shop)
 backdrop.present(session)
 check.is_true(backdrop.visible and backdrop.mouse_filter==Control.MOUSE_FILTER_IGNORE)
 check.is_true(hub.visible and not shop.visible)
 check.equal(hub._buttons.size(),6)
 for id in hub._buttons:
  check.equal(hub._buttons[id].disabled,not session.travel.can_shop(id))
 check.is_true(hub.choose_shop(&"attar"))
 hub.close_shop()
 check.is_true(not hub.choose_shop(&"unknown_store"))
 check.case("market_bilingual_layout_and_reachable_storefronts")
 for language in ["en","ar_EG"]:
  locale.set_locale(language)
  for extent in [Vector2i(1280,720),Vector2i(640,540),Vector2i(844,390)]:
   viewport.size=extent;hub.present();UiText.refresh_tree(host)
   for frame in range(8):await tree.process_frame
   check.is_true(Rect2(Vector2.ZERO,Vector2(extent)).grow(1).encloses(hub.get_global_rect()))
   check.equal(backdrop.size,Vector2(extent))
   for button in hub._buttons.values():
    check.is_true(button.size.x>=44 and button.size.y>=44)
    check.is_true(hub.get_global_rect().grow(1).encloses(button.get_global_rect()))
   for button in hub._return_buttons.values():
    check.is_true(hub.get_global_rect().grow(1).encloses(button.get_global_rect()))
 check.case("store_drafts_survive_navigation_but_quotes_do_not")
 var balance := session.wallet.balance
 var time := session.clock.world_minutes
 hub._buttons[&"market"].pressed.emit();shop.present(hub.selected_shop)
 check.is_true(shop.visible and not hub.visible)
 check.equal(shop._shop_id,&"market")
 shop._select("tea_portion");shop._quantity.set_value_no_signal(2);shop._add.pressed.emit()
 check.equal(shop._basket.get("tea_portion"),2)
 shop._switch_page.pressed.emit();shop._review_button.pressed.emit()
 check.is_true(shop._quote!=null)
 shop._back.pressed.emit()
 check.is_true(hub.visible and not shop.visible)
 check.is_true(shop._quote==null)
 shop._confirm.pressed.emit();check.equal(session.wallet.balance,balance)
 hub._buttons[&"homewares"].pressed.emit();shop.present(hub.selected_shop)
 check.equal(shop._shop_id,&"homewares");check.is_true(shop._basket.is_empty())
 shop._select("counter");shop._quantity.set_value_no_signal(1);shop._add.pressed.emit()
 check.equal(shop._basket.get("counter"),1)
 shop._back.pressed.emit()
 hub._buttons[&"market"].pressed.emit();shop.present(hub.selected_shop)
 check.equal(shop._basket.get("tea_portion"),2)
 check.is_true(not shop._basket.has("counter"))
 shop._switch_page.pressed.emit();shop._review_button.pressed.emit();shop._confirm.pressed.emit()
 check.equal(session.wallet.balance,balance-200)
 check.is_true(shop._basket.is_empty())
 shop._back.pressed.emit()
 hub._buttons[&"homewares"].pressed.emit();shop.present(hub.selected_shop)
 check.equal(shop._basket.get("counter"),1)
 shop._switch_page.pressed.emit();shop._review_button.pressed.emit();shop._confirm.pressed.emit()
 check.equal(session.wallet.balance,balance-1200)
 check.equal(session.shops.snapshot().receipts.size(),2)
 check.near(session.clock.world_minutes,time)
 shop._back.pressed.emit()
 check.case("explicit_return_from_hub")
 hub._return_buttons[&"kiosk"].pressed.emit();shop.present(hub.selected_shop)
 check.equal(session.travel.journey.data.phase,"returning")
 check.equal(session.travel.journey.data.return_location,"kiosk")
 backdrop.present(session)
 check.is_true(not hub.visible and not shop.visible and not backdrop.visible)
 check.is_true(shop._baskets.is_empty())
 viewport.queue_free();session.queue_free();store.free()
 await tree.process_frame
