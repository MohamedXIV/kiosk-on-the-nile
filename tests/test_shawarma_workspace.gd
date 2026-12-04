extends RefCounted
const Fixture=preload("res://tests/support/shawarma_fixture.gd")
func run(check,tree) -> void:
 check.case("shawarma_workspace_uses_real_marination_spit_slice_and_assembly")
 var store:=ContentStore.new();check.is_true(store.load_directory("res://content").ok)
 var locale:=LocaleService.new();check.is_true(locale.configure(store.bundle()).ok)
 var config:=SessionConfig.new(Fixture.known_bundle(store.bundle()),store.fingerprint,store.source_root)
 var session:=GameSession.new();tree.root.add_child(session);check.is_true(session.configure(config).ok);session.start_new();session.location_id=&"kiosk"
 var equipped:=Fixture.equip(session);check.is_true(equipped.ok)
 if not equipped.ok:print("EQUIP ",equipped.message_key,equipped.details);session.queue_free();store.free();return
 check.is_true(session.knowledge.has(&"KNOWN_SHAWARMA_BASICS"))
 Fixture.approach(session,Fixture.COUNTER)
 var before:=session.inventory.stock_count(&"kiosk",&"chicken")
 var started:=session.workflow.start(&"shawarma_batch",&"kiosk",PackedStringArray([str(Fixture.COUNTER),str(Fixture.FRIDGE),str(Fixture.SPIT)]));check.is_true(started.ok)
 if not started.ok:print("START ",started.message_key,started.details);session.queue_free();store.free();return
 var id:=StringName(started.details.job_id)
 check.equal(session.inventory.stock_count(&"kiosk",&"chicken"),before-300)
 var panel:=RecipePanel.new();tree.root.add_child(panel);panel.configure(UiText.new(store.section("ui")),session);panel.present(Fixture.COUNTER)
 var workspace:=_workspace(panel);check.is_true(workspace!=null)
 if workspace==null:panel.queue_free();session.queue_free();store.free();return
 check.equal(workspace._kind,"prepare");check.is_true(workspace._advance.disabled);check.is_true(not panel.get_meta("gameplay_overlay"))
 Fixture.advance(session,3);panel._update_progress();check.is_true(not workspace._advance.disabled);workspace._advance.pressed.emit()
 var batch:=StringName(session.workflow.job(id).bowl_id);check.equal(session.inventory.held_id(),batch)
 Fixture.advance(session,5);check.equal(session.workflow.progress_view(id).elapsed,0.0)
 Fixture.approach(session,Fixture.FRIDGE);panel.present(Fixture.FRIDGE);workspace=_workspace(panel);check.equal(workspace._transfer_kind,"store")
 var payload:=workspace._source.payload.duplicate(true);var stale:=payload.duplicate(true);stale.item_id="wrong"
 workspace._art.size=Vector2(360,140);check.is_true(workspace._art._can_drop_data(Vector2(180,70),payload));check.is_true(not workspace._art._can_drop_data(Vector2(10,10),payload));check.is_true(not workspace._accepts(stale))
 workspace._art._drop_data(Vector2(180,70),payload);panel._refresh();workspace=_workspace(panel);check.equal(workspace._transfer_kind,"take");check.equal(session.items.get_item(batch).container_id,"kiosk_fridge:cold")
 Fixture.advance(session,7);check.equal(session.workflow.progress_view(id).elapsed,7.0)
 workspace._advance.pressed.emit();check.equal(session.inventory.held_id(),batch)
 Fixture.approach(session,Fixture.SPIT);panel.present(Fixture.SPIT);workspace=_workspace(panel);check.equal(workspace._transfer_kind,"load");check.is_true(workspace._advance.disabled);check.is_true(not workspace._accepts(workspace._source.payload))
 Fixture.advance(session,8);check.equal(session.workflow.progress_view(id).elapsed,7.0)
 Fixture.approach(session,Fixture.FRIDGE);panel.present(Fixture.FRIDGE);workspace=_workspace(panel);workspace._advance.pressed.emit();panel._refresh();Fixture.advance(session,8);panel._update_progress();workspace=_workspace(panel)
 check.equal(workspace._status.text,UiText.localized("shawarma.status.marinated"));workspace._advance.pressed.emit()
 Fixture.approach(session,Fixture.SPIT);panel.present(Fixture.SPIT);workspace=_workspace(panel);check.is_true(not workspace._advance.disabled)
 var load_payload:=workspace._source.payload.duplicate(true);var ground:=session.player_ground;session.player_ground+=Vector2(100,100);check.is_true(not workspace._accepts(load_payload));session.player_ground=ground
 workspace._art.size=Vector2(360,140);check.is_true(workspace._art._can_drop_data(Vector2(180,70),load_payload))
 workspace._advance.pressed.emit();panel._refresh();workspace=_workspace(panel);check.equal(workspace._kind,"batch_heat");check.equal(session.inventory.held_id(),&"");check.equal(session.items.get_item(batch).container_id,str(Fixture.SPIT)+":batch");check.is_true(workspace._advance.disabled)
 Fixture.advance(session,20);panel._update_progress();check.is_true(not workspace._advance.disabled);check.is_true(not session.workflow.progress_view(id).heat_on)
 workspace._advance.pressed.emit();panel._refresh();workspace=_workspace(panel);check.is_true(workspace._advance.disabled);check.is_true(session.workflow.progress_view(id).slicing)
 Fixture.advance(session,1);panel._refresh();check.equal(session.workflow.progress_view(id).portions,2);var filling:=session.items.get_item(session.inventory.held_id());check.equal(filling.get("definition_id"),"shawarma_filling")
 Fixture.approach(session,Fixture.COUNTER);var assembled:=session.workflow.start(&"shawarma_assemble",&"kiosk",PackedStringArray([str(Fixture.COUNTER)]));check.is_true(assembled.ok)
 if assembled.ok:
  panel.present(Fixture.COUNTER);workspace=_workspace(panel);check.equal(workspace._kind,"assemble");Fixture.advance(session,2);panel._update_progress();check.is_true(not workspace._advance.disabled);workspace._advance.pressed.emit()
  var held:=session.cooking.held_item();check.is_true(held!=null)
  if held!=null:check.equal(held.food_id,&"shawarma")
  var codec:=SaveCodec.new();tree.root.add_child(codec);var decoded:=SaveCodec.decode_text(StableJson.stringify(codec.encode(session)));check.is_true(decoded.ok)
  if decoded.ok:
   var restored:=await codec.create_candidate(decoded.details.data,config,tree.root);check.is_true(restored.ok)
   if restored.ok:
    var candidate:GameSession=restored.details.session;check.equal(candidate.workflow.progress_view(id).portions,2);check.equal(candidate.cooking.held_item().food_id,&"shawarma")
    check.is_true(candidate.inventory.discard_held().ok)
    Fixture.approach(candidate,Fixture.SPIT)
    Fixture.advance(candidate,1440)
    check.is_true(not candidate.workflow.progress_view(id).sellable)
    panel.queue_free();panel=RecipePanel.new();tree.root.add_child(panel);panel.configure(UiText.new(store.section("ui")),candidate);panel.present(Fixture.SPIT)
    workspace=_workspace(panel);check.is_true(workspace._advance.disabled)
    var unchanged:=candidate.items.snapshot();workspace._advance.pressed.emit();check.equal(candidate.items.snapshot(),unchanged);check.equal(candidate.workflow.progress_view(id).portions,2)
    candidate.queue_free()
   else:print("RESTORE ",restored.message_key,restored.details)
  codec.queue_free()
 panel.queue_free();session.queue_free();store.free();await tree.process_frame
func _workspace(panel: RecipePanel) -> ShawarmaWorkspace:
 return panel._progress[0].get("shawarma_workspace") as ShawarmaWorkspace if not panel._progress.is_empty() else null
