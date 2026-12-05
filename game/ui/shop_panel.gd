class_name ShopPanel
extends PanelContainer
signal market_closed
var _hub_navigation: bool=false
var _back: Button
var _session: GameSession
var _text: UiText
var _shop_id: StringName
var _cards := HFlowContainer.new()
var _selection_art: ItemGlyph
var _details := SheetControls.label()
var _heading := SheetControls.label()
var _feedback := SheetControls.label()
var _wallet := SheetControls.label()
var _search := LineEdit.new()
var _quantity := SpinBox.new()
var _confirm: Button
var _add: Button
var _review_button: Button
var _switch_page: Button
var _browse: VBoxContainer
var _basket_page: VBoxContainer
var _basket_rows: VBoxContainer
var _basket_scroll: ScrollContainer
var _basket_total: Label
# A draft belongs to a single store within one outing. It is never saved,
# and never grants items or debits money: ShopService is the authority.
var _baskets: Dictionary={}
var _basket: Dictionary={}
var _known_offers: Dictionary={}
var _quantity_text_dirty: bool=false
var _selected: Dictionary={}
var _offers: Array[Dictionary]=[]
var _quote: ShopQuote
var _request_id: StringName
var _revision: int=-1
var _locale_revision: int=-1
var _journey_id: String=""
var _last_result: ActionResult
var _bought: bool=false
var _updating: bool=false
func configure(text: UiText, session: GameSession) -> void:
 _session=session;_text=text;theme=text.make_theme()
 SheetControls.shell(self)
 theme_type_variation="ShopBoard"
 var column := VBoxContainer.new();column.theme_type_variation="ContentStack";add_child(column)
 var heading_row := SheetControls.banner(column,"bag","SectionOlive")
 SheetControls.title(_heading);_heading.add_theme_color_override("font_color",CozyTheme.IVORY);heading_row.add_child(_heading)
 _wallet.theme_type_variation="PriceTag";_wallet.add_theme_color_override("font_color",CozyTheme.IVORY);heading_row.add_child(_wallet)
 _switch_page=SheetControls.button("",_toggle_basket);_switch_page.custom_minimum_size.x=110;heading_row.add_child(_switch_page)
 _browse=VBoxContainer.new();_browse.theme_type_variation="ContentStack";_browse.size_flags_vertical=Control.SIZE_EXPAND_FILL;column.add_child(_browse)
 _search.placeholder_text=OutingText.t("search")
 _search.clear_button_enabled=true
 _search.custom_minimum_size.y=44
 _search.text_changed.connect(func(_value):_render_cards())
 _browse.add_child(_search)
 var body := SheetControls.columns(_browse,0)
 var scroll := ScrollContainer.new()
 scroll.follow_focus=true;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;scroll.size_flags_stretch_ratio=1.35;scroll.custom_minimum_size.y=60
 _cards.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 _cards.add_theme_constant_override("h_separation",8);_cards.add_theme_constant_override("v_separation",8)
 scroll.add_child(_cards);body.add_child(scroll)
 var detail_panel := PanelContainer.new();detail_panel.theme_type_variation="ItemDetail";detail_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL;detail_panel.size_flags_vertical=Control.SIZE_EXPAND_FILL;body.add_child(detail_panel)
 var detail_column := VBoxContainer.new()
 var detail_scroll := SheetControls.scroll(detail_column);detail_scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL;detail_panel.add_child(detail_scroll)
 var detail_heading := SheetControls.label(UiText.localized("cozy.product_details",{},"Your selection"));UiText.bind_control(detail_heading,"cozy.product_details");detail_heading.theme_type_variation="ShopHeading";detail_column.add_child(detail_heading)
 detail_column.add_theme_constant_override("separation",6)
 _selection_art=ItemGlyph.new()
 _selection_art.custom_minimum_size=Vector2(88,88)
 _selection_art.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
 detail_column.add_child(_selection_art)
 detail_column.add_child(_details)
 var checkout := PanelContainer.new();checkout.theme_type_variation="OrderSlip";_browse.add_child(checkout)
 var checkout_row := HFlowContainer.new();checkout.add_child(checkout_row)
 var quantity_group := HBoxContainer.new();quantity_group.size_flags_vertical=Control.SIZE_SHRINK_CENTER;checkout_row.add_child(quantity_group)
 var quantity_label := text.key_label("shop_quantity");quantity_group.add_child(quantity_label)
 _quantity.tooltip_text=text.text("shop_quantity")
 _quantity.min_value=1;_quantity.max_value=1;_quantity.step=1;_quantity.value=1
 _quantity.value_changed.connect(func(_value):
  if not _updating:
   _quantity_text_dirty=false
   _update_details())
 _quantity.get_line_edit().text_changed.connect(func(_value):
  if not _updating:_quantity_text_dirty=true)
 _quantity.custom_minimum_size.y=44
 _quantity.get_line_edit().text_direction=Control.TEXT_DIRECTION_LTR
 _quantity.custom_minimum_size.x=100
 quantity_group.add_child(_quantity)
 _add=SheetControls.key_button(text,"basket_add",_add_selected);SheetControls.primary(_add);_add.custom_minimum_size.x=140;checkout_row.add_child(_add)
 _basket_page=VBoxContainer.new();_basket_page.theme_type_variation="ContentStack";_basket_page.size_flags_vertical=Control.SIZE_EXPAND_FILL;column.add_child(_basket_page)
 _basket_rows=VBoxContainer.new()
 _basket_scroll=SheetControls.scroll(_basket_rows);_basket_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;_basket_scroll.custom_minimum_size.y=60;_basket_page.add_child(_basket_scroll)
 _basket_total=SheetControls.label();_basket_page.add_child(_basket_total)
 var basket_actions := HBoxContainer.new();basket_actions.theme_type_variation="BannerRow";_basket_page.add_child(basket_actions)
 _review_button=SheetControls.key_button(text,"shop_review",_review);_review_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;basket_actions.add_child(_review_button)
 _confirm=SheetControls.key_button(text,"shop_confirm",_purchase);_confirm.disabled=true;SheetControls.primary(_confirm);_confirm.size_flags_horizontal=Control.SIZE_EXPAND_FILL;basket_actions.add_child(_confirm)
 _basket_page.hide()
 column.add_child(_feedback);_feedback.hide()
 var footer := HBoxContainer.new();column.add_child(footer)
 var back := SheetControls.key_button(text,"journey_return",_return);_back=back;back.custom_minimum_size.x=130;back.theme_type_variation="QuietButton";footer.add_child(back)
 # Hiding a shop may retain its draft, but never its confirmation authority.
 visibility_changed.connect(func():
  if not visible:_invalidate();_update_feedback())
 var fit := func():
  var compact := CozyTheme.compact_for(get_viewport_rect().size)
  column.add_theme_constant_override("separation",5 if compact else 12)
  var short_landscape := CozyTheme.short_landscape_for(get_viewport_rect().size)
  quantity_label.visible=size.x>=800 and not short_landscape
  # Keep the same return command but remove a full fixed footer in short landscape.
  var return_parent: Control=footer
  if short_landscape:return_parent=basket_actions if _basket_page.visible else checkout_row
  if back.get_parent()!=return_parent:back.reparent(return_parent,false)
  footer.visible=not short_landscape
  body.vertical=false
  _selection_art.custom_minimum_size=Vector2.ONE*(44.0 if compact else 88.0)
  detail_heading.visible=not compact
  _quantity.get_line_edit().alignment=HORIZONTAL_ALIGNMENT_CENTER
 resized.connect(fit)
 _basket_page.visibility_changed.connect(fit)
 hide()
func present(market_selection: Variant=null) -> void:
 var route := _session.travel.route()
 var hub_navigation := market_selection!=null and MarketHub.browsing(_session)
 if _hub_navigation!=hub_navigation:
  _hub_navigation=hub_navigation
  UiText.bind_control(_back,"market.back" if _hub_navigation else "ui.journey_return")
 var shop_id := StringName(str(market_selection)) if _hub_navigation else StringName(str(route.get("shop_id","")))
 var journey_id := str(_session.travel.journey.data.get("id",""))
 if _session.travel.journey.data.get("phase")!="browsing":
  _baskets.clear();_basket={};_known_offers.clear();_shop_id=&"";_revision=-1
 visible=_session.travel.can_shop(shop_id)
 if not visible:_invalidate();return
 if journey_id!=_journey_id:
  _journey_id=journey_id;_baskets.clear();_known_offers.clear();_shop_id=&"";_revision=-1
 if shop_id!=_shop_id:
  _shop_id=shop_id
  if not _baskets.has(str(shop_id)):_baskets[str(shop_id)]={}
  _basket=_baskets[str(shop_id)]
  _selected={};_search.text="";_invalidate();_revision=-1
  _set_basket_page(false)
 var revision := _session.shops.revision()
 var locale_revision := LocaleService.current.revision
 if revision!=_revision:
  _revision=revision;_offers=_session.shops.offers(_shop_id);_remember_offers();_invalidate();_refresh_selection();_render_cards();_update_details();_render_basket()
 if locale_revision!=_locale_revision:
  _quantity.tooltip_text=_text.text("shop_quantity")
  _locale_revision=locale_revision;_search.placeholder_text=OutingText.t("search");_render_cards();_update_details();_render_basket();UiText.refresh_tree(self)
 _heading.text=MarketHub.shop_title(_shop_id) if _hub_navigation else OutingText.route(route,str(_session.travel.journey.data.get("route_id","")))
 _wallet.text=OutingText.t("wallet",{"amount":"%.2f" % (_session.wallet.balance/100.0)})
 _update_total()
func _refresh_selection() -> void:
 var found := false
 for value in _offers:
  if value.id==_selected.get("id"):_selected=value;found=true;break
 if not found:_selected=_offers[0] if not _offers.is_empty() else {}
func _render_cards() -> void:
 SheetControls.clear(_cards)
 var count := 0
 for value in _offers:
  var original := str(value.label)
  var names := LocaleService.current.source_variants("shop."+str(_shop_id)+".offer."+str(value.id)+".label",original)
  if not _search.text.strip_edges().is_empty() and not _search.text.strip_edges().to_lower() in "\n".join(names).to_lower():continue
  count+=1
  var card := ProductCard.new();_cards.add_child(card)
  card.configure(value,_session.items.definition(StringName(value.contents[0].definition_id)),_text,_shop_id)
  card.set_meta("offer_id",str(value.id));card.set_selected(value.id==_selected.get("id"))
  var offer_id := str(value.id)
  card.selected.connect(func(_id):_select(offer_id))
 if count==0:_cards.add_child(SheetControls.label(OutingText.t("empty_offers")))
func _select(id: String) -> void:
 for value in _offers:
  if value.id==id:
   if _selected.get("id")!=id:_quantity_text_dirty=false;_quantity.set_value_no_signal(1)
   _selected=value;_update_details();_mark_selection();return
func _invalidate() -> void:
 _quote=null;_last_result=null;_bought=false
 if _confirm!=null:_confirm.disabled=true
func _update_details() -> void:
 _update_feedback()
 _selection_art.visible=not _selected.is_empty()
 if _selected.is_empty():_details.text=OutingText.t("choose_offer");_quantity.editable=false;_add.disabled=true;return
 var selected_definition := str(_selected.contents[0].definition_id)
 _selection_art.configure(_session.items.definition(StringName(selected_definition)),selected_definition)
 var lines := PackedStringArray([OutingText.offer(_shop_id,_selected,"label"),OutingText.offer(_shop_id,_selected,"description"),_text.text("shop_price",{"price":"%.2f" % (int(_selected.price_minor)/100.0),"stock":_selected.available})])
 for part in _selected.contents:
  var definition := _session.items.definition(StringName(part.definition_id))
  lines.append(OutingText.t("contents",{"name":ItemText.definition(_session,str(part.definition_id)),"quantity":ItemText.quantity(_session,str(part.definition_id),part.quantity)}))
  if definition.has("footprint"):lines.append(_text.text("shop_size",{"width":float(definition.footprint[0])*0.25,"depth":float(definition.footprint[1])*0.25}))
  if definition.get("mountable",false):lines.append(_text.text("shop_requires_counter"))
  for capability in _session.config.section("equipment").get(part.definition_id,{}).get("capabilities",[]):lines.append(ItemText.capability(str(capability)))
 _details.text="\n".join(lines)
 var remaining := maxi(0,int(_selected.available)-int(_basket.get(str(_selected.id),0)))
 _updating=true;_quantity.max_value=maxi(1,remaining);_quantity.editable=remaining>0;_updating=false
 _add.disabled=remaining<=0
func _remember_offers() -> void:
 for offer in _offers:_known_offers[str(_shop_id)+":"+str(offer.id)]=offer

func _offer(id: String) -> Dictionary:
 for offer in _offers:
  if str(offer.id)==id:return offer
 return {}

func _add_selected() -> void:
 if not visible or _selected.is_empty():return
 # apply() on an unchanged SpinBox can parse its previous rendered text.
 # Only commit actual user edits, otherwise use the authoritative value.
 if _quantity_text_dirty:
  var raw := _quantity.get_line_edit().text.strip_edges()
  if not raw.is_valid_int() or int(raw)<1 or int(raw)>int(_quantity.max_value):
   _last_result=ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"invalid_shop_quantity");_update_feedback();return
  _quantity.apply()
  _quantity_text_dirty=false
 var id := str(_selected.id)
 _set_quantity(id,int(_basket.get(id,0))+int(_quantity.value))

func _set_quantity(id: String, quantity: int) -> void:
 if not visible:return
 var offer := _offer(id)
 if quantity>int(_basket.get(id,0)) and (offer.is_empty() or quantity>int(offer.available)):
  _invalidate();_last_result=ActionResult.failure(ActionResult.Code.OUT_OF_STOCK,&"out_of_stock");_update_feedback();return
 _invalidate()
 if quantity<=0:_basket.erase(id)
 else:_basket[id]=quantity
 _update_details();_render_basket()

func _toggle_basket() -> void:
 _set_basket_page(not _basket_page.visible)

func _set_basket_page(value: bool) -> void:
 _invalidate()
 _browse.visible=not value
 _basket_page.visible=value
 _render_basket()
 _update_feedback()

func _render_basket() -> void:
 var focused := get_viewport().gui_get_focus_owner()
 var focus_key := str(focused.get_meta("basket_focus","")) if is_instance_valid(focused) else ""
 SheetControls.clear(_basket_rows)
 var restore: Button
 for raw_id in _basket:
  var id := str(raw_id)
  var offer := _offer(id)
  var available := int(offer.get("available",0))
  var known: Dictionary=offer if not offer.is_empty() else _known_offers.get(str(_shop_id)+":"+id,{})
  var quantity := int(_basket[id])
  var card := SheetControls.card(_basket_rows)
  var row := HBoxContainer.new();row.theme_type_variation="BannerRow";card.add_child(row)
  var info := VBoxContainer.new();info.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(info)
  var title := SheetControls.label(OutingText.offer(_shop_id,known,"label") if not known.is_empty() else id);info.add_child(title)
  var parts := PackedStringArray()
  for part in known.get("contents",[]):
   parts.append(OutingText.t("contents",{"name":ItemText.definition(_session,str(part.definition_id)),"quantity":ItemText.quantity(_session,str(part.definition_id),int(part.quantity)*quantity)}))
  var details := SheetControls.label(" · ".join(parts)+" · "+_text.text("shop_price",{"price":"%.2f" % (int(known.get("price_minor",0))/100.0),"stock":available}));SheetControls.muted(details);info.add_child(details)
  var minus := UiText.button("−",func():_set_quantity(id,int(_basket.get(id,0))-1));minus.custom_minimum_size.x=44;row.add_child(minus)
  var amount := UiText.label(str(quantity));amount.custom_minimum_size.x=38;amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;amount.set_meta("centered",true);row.add_child(amount)
  var plus := UiText.button("+",func():_set_quantity(id,int(_basket.get(id,0))+1));plus.custom_minimum_size.x=44;plus.disabled=quantity>=available;row.add_child(plus)
  var subtotal := UiText.label("%.2f" % (quantity*int(known.get("price_minor",0))/100.0));subtotal.custom_minimum_size.x=66;row.add_child(subtotal)
  var remove := SheetControls.key_button(_text,"basket_remove",func():_set_quantity(id,0))
  # Keep this short action legible; let the button take its text minimum.
  remove.autowrap_mode=TextServer.AUTOWRAP_OFF;remove.custom_minimum_size.x=70;row.add_child(remove)
  for pair in [[minus,"minus"],[plus,"plus"],[remove,"remove"]]:
   var button: Button=pair[0]
   var key := id+":"+str(pair[1])
   button.set_meta("basket_focus",key)
   if key==focus_key and not button.disabled:restore=button
 if _basket.is_empty():_basket_rows.add_child(SheetControls.label(_text.text("basket_empty")))
 _update_total();_update_feedback()
 UiText.refresh_tree(_basket_rows)
 if not focus_key.is_empty():
  if is_instance_valid(restore):restore.grab_focus.call_deferred()
  else:_review_button.grab_focus.call_deferred()

func _update_total() -> void:
 var total := 0
 var known := true
 for id in _basket:
  var offer := _offer(str(id))
  if offer.is_empty():known=false;continue
  total+=int(offer.price_minor)*int(_basket[id])
 if _quote!=null:total=_quote.total_minor
 _basket_total.text=_text.text("basket_total",{"total":"%.2f" % (total/100.0),"left":"%.2f" % ((_session.wallet.balance-total)/100.0)}) if known else _text.text("basket_unavailable")
 if _quote!=null:_basket_total.text=_text.text("basket_reviewed")+" · "+_basket_total.text
 _switch_page.text=_text.text("basket_browse") if _basket_page.visible else _text.text("basket_open",{"count":_basket.size()})
 _review_button.disabled=_basket.is_empty()

func _update_feedback() -> void:
 _confirm.disabled=_quote==null
 _feedback.visible=_bought or (_last_result!=null and not _last_result.ok)
 _feedback.text=_text.text("shop_bought") if _bought else _text.outcome(_last_result) if _last_result!=null and not _last_result.ok else ""

func _review() -> void:
 if not visible or not _basket_page.visible or _basket.is_empty():return
 _invalidate()
 var lines: Array[Dictionary]=[]
 for id in _basket:lines.append({"offer_id":str(id),"quantity":int(_basket[id])})
 _last_result=_session.shops.quote(_shop_id,lines)
 if _last_result.ok:_quote=_last_result.details.quote;_request_id=StringName("purchase:"+_quote.id)
 _update_feedback();_update_total()

func _purchase() -> void:
 if not visible or not _basket_page.visible or _quote==null:return
 var quote := _quote
 _quote=null;_confirm.disabled=true
 var result := _session.shops.purchase(quote,_request_id)
 if result.ok:_basket.clear()
 _revision=_session.shops.revision();_offers=_session.shops.offers(_shop_id);_remember_offers();_refresh_selection();_render_cards()
 _last_result=result;_bought=result.ok;_update_details();_render_basket()

func _return() -> void:
 _invalidate()
 if _hub_navigation:
  hide();market_closed.emit();return
 var result := _session.travel.begin_return()
 if result.ok:_baskets.clear();_basket={};_known_offers.clear();hide()
 else:_last_result=result;_update_feedback()

func _mark_selection() -> void:
 for card in _cards.get_children():
  if card is ProductCard:card.set_selected(str(card.get_meta("offer_id",""))==str(_selected.get("id","")))
