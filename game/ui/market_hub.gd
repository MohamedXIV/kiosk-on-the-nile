class_name MarketHub
extends PanelContainer
## Ephemeral navigation only. TravelService authorizes stores and returns.
const STORES := ["market","attar","cookware","homewares","appliances","second_hand"]
const ATLAS=preload("res://assets/ui/nile/market_fronts.svg")
var selected_shop: StringName=&""
var _session: GameSession
var _text: UiText
var _journey_id: String=""
var _locale_revision: int=-1
var _buttons: Dictionary={}
var _labels: Dictionary={}
var _return_buttons: Dictionary={}
var _feedback := SheetControls.label()
var _grid: GridContainer

static func browsing(session: GameSession) -> bool:
 return session.travel.journey.data.get("route_id")=="market" and not session.travel.available_shops().is_empty()

static func shop_title(id: StringName) -> String:
 return UiText.localized("market.shop."+str(id),{},str(id))

func configure(text: UiText, session: GameSession) -> void:
 _session=session;_text=text;theme=text.make_theme()
 SheetControls.shell(self,920,132,12)
 theme_type_variation="ShopBoard"
 var column := VBoxContainer.new();column.theme_type_variation="ContentStack";add_child(column)
 var header := SheetControls.banner(column,"outings","SectionOlive")
 var title := SheetControls.label();SheetControls.title(title);title.add_theme_color_override("font_color",CozyTheme.IVORY)
 UiText.bind_control(title,"market.title");header.add_child(title)
 var scroll := ScrollContainer.new();scroll.follow_focus=true;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;column.add_child(scroll)
 _grid=GridContainer.new();_grid.columns=3;_grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL;_grid.size_flags_vertical=Control.SIZE_EXPAND_FILL;scroll.add_child(_grid)
 for index in range(STORES.size()):
  var id := StringName(STORES[index])
  var button := UiText.button("",func():choose_shop(id));button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;button.size_flags_vertical=Control.SIZE_EXPAND_FILL;button.theme_type_variation="QuietButton";_grid.add_child(button)
  var content := VBoxContainer.new();content.mouse_filter=Control.MOUSE_FILTER_IGNORE;content.add_theme_constant_override("separation",2);button.add_child(content);content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);content.offset_left=8;content.offset_right=-8;content.offset_top=5;content.offset_bottom=-9
  var image := TextureRect.new();image.mouse_filter=Control.MOUSE_FILTER_IGNORE;image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;image.size_flags_vertical=Control.SIZE_EXPAND_FILL;content.add_child(image)
  var texture := AtlasTexture.new();texture.atlas=ATLAS;texture.region=Rect2(index*120,0,120,80);texture.filter_clip=true;image.texture=texture
  var label := SheetControls.label();label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;label.set_meta("centered",true);label.mouse_filter=Control.MOUSE_FILTER_IGNORE;content.add_child(label)
  _buttons[id]=button;_labels[id]=label
 _feedback.hide();column.add_child(_feedback)
 var footer := HBoxContainer.new();footer.theme_type_variation="BannerRow";column.add_child(footer)
 for destination in [&"kiosk",&"rooftop"]:
  var button := SheetControls.button("",func():return_to(destination));button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;SheetControls.primary(button);UiText.bind_control(button,"market.return."+str(destination));footer.add_child(button);_return_buttons[destination]=button
 get_viewport().size_changed.connect(_fit)
 _fit();hide()

func _fit() -> void:
 var extent := get_viewport_rect().size
 var height := 76.0 if CozyTheme.short_landscape_for(extent) else 110.0 if CozyTheme.compact_for(extent) else 150.0
 for button in _buttons.values():button.custom_minimum_size=Vector2(104,height)

func present() -> void:
 var journey_id := str(_session.travel.journey.data.get("id",""))
 if journey_id!=_journey_id:
  _journey_id=journey_id;selected_shop=&"";_feedback.hide()
 var active := browsing(_session)
 if not active or not _session.travel.can_shop(selected_shop):selected_shop=&""
 visible=active and selected_shop.is_empty()
 if not visible:return
 var locale_revision := LocaleService.current.revision
 if _locale_revision!=locale_revision:
  _locale_revision=locale_revision;UiText.refresh_tree(self)
 for id in _buttons:
  var allowed := _session.travel.can_shop(id)
  var button: Button=_buttons[id]
  button.disabled=not allowed
  var title := shop_title(id)
  var label: Label=_labels[id]
  label.text=title if allowed else title+" · "+UiText.localized("market.later")
  button.tooltip_text=label.text
 var options := _session.travel.return_options()
 for id in _return_buttons:_return_buttons[id].disabled=not options.has(str(id))

func choose_shop(id: StringName) -> bool:
 if not visible or not browsing(_session) or not _session.travel.can_shop(id) or not id in _buttons:return false
 selected_shop=id;_feedback.hide();hide()
 return true

func close_shop() -> void:
 selected_shop=&"";present()

func return_to(destination: StringName) -> void:
 if not visible or not browsing(_session) or not selected_shop.is_empty():return
 var result := _session.travel.begin_return(destination)
 if result.ok:present()
 else:_feedback.text=_text.outcome(result);_feedback.show()
