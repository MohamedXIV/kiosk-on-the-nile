class_name CozyTheme
extends RefCounted
## Presentation tokens shared by every native game surface. No domain state.
const INK := Color("#543c2b")
const MUTED := Color("#79634e")
const IVORY := Color("#f5e8ce")
const SAGE := Color("#496133")
const LINE := Color("#ac8d66")
# Cairo's default vertical metrics reserve almost twice the nominal font size.
# Preserve the original glyphs/shaping; trim unused metric space, not the font.
const FONT_TOP_TRIM := -4
const FONT_BOTTOM_TRIM := -3
static var _theme: Theme
static func make() -> Theme:
 if _theme!=null:return _theme
 var t := Theme.new()
 var face := FontVariation.new()
 face.base_font=load("res://assets/fonts/Cairo.ttf") as Font
 face.spacing_top=FONT_TOP_TRIM
 face.spacing_bottom=FONT_BOTTOM_TRIM
 t.default_font=face
 t.set_constant("line_spacing","Label",0)
 t.set_constant("line_separation","RichTextLabel",0)
 t.default_font_size=16
 for kind in ["Label","RichTextLabel","Button","OptionButton","CheckBox","LineEdit","TextEdit","SpinBox","TabBar","PopupMenu"]:
  t.set_color("font_color",kind,INK)
  t.set_color("font_hover_color",kind,INK)
  t.set_color("font_pressed_color",kind,INK)
  t.set_color("font_focus_color",kind,INK)
  t.set_color("font_disabled_color",kind,Color("#87928a"))
  t.set_color("font_outline_color",kind,Color.TRANSPARENT)
 t.set_color("default_color","RichTextLabel",INK)
 t.set_stylebox("panel","PanelContainer",box(IVORY,LINE,18,18))
 t.set_type_variation("Sheet","PanelContainer")
 t.set_stylebox("panel","Sheet",box(IVORY,LINE,22,22,true))
 t.set_type_variation("Card","PanelContainer")
 t.set_stylebox("panel","Card",box(Color("#f0f2e9"),Color("#e0e5d9"),14,14))
 t.set_type_variation("Inset","PanelContainer")
 t.set_stylebox("panel","Inset",box(Color("#e8eee2"),Color.TRANSPARENT,12,12))
 t.set_type_variation("Heading","Label")
 t.set_font_size("font_size","Heading",23)
 t.set_type_variation("Muted","Label")
 t.set_color("font_color","Muted",MUTED)
 t.set_font_size("font_size","Muted",14)
 for kind in ["Button","OptionButton"]:
  t.set_stylebox("normal",kind,box(Color("#e8eee2"),LINE,10,12))
  t.set_stylebox("hover",kind,box(Color("#dce7d6"),Color("#a6bca5"),10,12))
  t.set_stylebox("pressed",kind,box(Color("#cbdcc4"),SAGE,10,12))
  t.set_stylebox("disabled",kind,box(Color("#edf0e8"),Color("#e1e5dc"),10,12))
  t.set_stylebox("focus",kind,focus_box())
  for state in ["normal","hover","pressed","disabled","focus"]:t.set_stylebox(state+"_mirrored",kind,t.get_stylebox(state,kind))
  t.set_constant("h_separation",kind,10)
 t.set_type_variation("PrimaryButton","Button")
 for state in ["normal","hover","pressed"]:
  t.set_stylebox(state,"PrimaryButton",box(SAGE if state=="normal" else Color("#365944") if state=="hover" else Color("#2b4938"),Color.TRANSPARENT,10,12))
  t.set_color("font_"+state+"_color","PrimaryButton",IVORY)
 t.set_color("font_color","PrimaryButton",IVORY)
 t.set_color("font_hover_color","PrimaryButton",IVORY)
 t.set_color("font_pressed_color","PrimaryButton",IVORY)
 t.set_color("font_focus_color","PrimaryButton",IVORY)
 for state in ["normal","hover","pressed"]:t.set_stylebox(state+"_mirrored","PrimaryButton",t.get_stylebox(state,"PrimaryButton"))
 t.set_type_variation("QuietButton","Button")
 t.set_stylebox("normal","QuietButton",box(Color.TRANSPARENT,LINE,10,12))
 t.set_stylebox("normal_mirrored","QuietButton",t.get_stylebox("normal","QuietButton"))
 t.set_type_variation("DangerButton","Button")
 t.set_color("font_color","DangerButton",Color("#864d3f"))
 t.set_stylebox("normal","DangerButton",box(Color("#f4e8df"),Color("#e3cfc2"),10,12))
 t.set_stylebox("normal_mirrored","DangerButton",t.get_stylebox("normal","DangerButton"))
 for kind in ["LineEdit","TextEdit"]:
  t.set_stylebox("normal",kind,box(Color("#ffffff"),LINE,10,10))
  t.set_stylebox("read_only",kind,box(Color("#edf0e8"),LINE,10,10))
  t.set_stylebox("focus",kind,focus_box())
  t.set_color("caret_color",kind,SAGE)
  t.set_color("selection_color",kind,Color("#c9ddbd"))
  t.set_color("font_placeholder_color",kind,MUTED)
 t.set_stylebox("background","ProgressBar",box(Color("#dce3d5"),Color.TRANSPARENT,5,0))
 t.set_stylebox("fill","ProgressBar",box(Color("#809b73"),Color.TRANSPARENT,5,0))
 t.set_icon("checked","CheckBox",load("res://assets/ui/cozy/check.svg"))
 t.set_icon("unchecked","CheckBox",load("res://assets/ui/cozy/unchecked.svg"))
 t.set_icon("checked_disabled","CheckBox",load("res://assets/ui/cozy/check.svg"))
 t.set_icon("unchecked_disabled","CheckBox",load("res://assets/ui/cozy/unchecked.svg"))
 t.set_icon("arrow","OptionButton",load("res://assets/ui/cozy/down.svg"))
 t.set_constant("arrow_margin","OptionButton",12)
 t.set_stylebox("panel","PopupPanel",box(IVORY,LINE,18,14,true))
 t.set_stylebox("panel","PopupMenu",box(IVORY,LINE,12,10,true))
 t.set_stylebox("hover","PopupMenu",box(Color("#dce7d6"),Color.TRANSPARENT,8,6))
 t.set_constant("v_separation","PopupMenu",12)
 t.set_stylebox("panel","TabContainer",box(Color.TRANSPARENT,Color.TRANSPARENT,0,8))
 for state in ["tab_selected","tab_hovered","tab_unselected","tab_disabled"]:
  t.set_stylebox(state,"TabBar",box(Color("#dce7d6") if state=="tab_selected" else Color.TRANSPARENT,Color.TRANSPARENT,10,12))
  t.set_stylebox(state,"TabContainer",t.get_stylebox(state,"TabBar"))
 for kind in ["TabBar","TabContainer"]:
  t.set_color("font_selected_color",kind,INK)
  t.set_color("font_unselected_color",kind,MUTED)
  t.set_color("font_hovered_color",kind,INK)
  t.set_font_size("font_size",kind,16)
 t.set_constant("separation","VBoxContainer",12)
 t.set_constant("separation","HBoxContainer",12)
 for kind in ["HFlowContainer","VFlowContainer"]:
  t.set_constant("h_separation",kind,10)
  t.set_constant("v_separation",kind,10)
 for kind in ["HScrollBar","VScrollBar"]:
  t.set_stylebox("scroll",kind,box(Color("#e4e9df"),Color.TRANSPARENT,5,3))
  for state in ["grabber","grabber_highlight","grabber_pressed"]:
   t.set_stylebox(state,kind,box(Color("#93aa87"),Color.TRANSPARENT,5,5))
 _apply_nile_assets(t)
 _apply_story_surfaces(t)
 _apply_work_surfaces(t)
 _apply_daily_surfaces(t)
 _apply_review_surfaces(t)
 _apply_reading_workbench(t)
 _apply_density_stacks(t,8,12,10)
 _theme=t
 return _theme
static func box(fill: Color, border: Color, radius: int, padding: int, elevated: bool=false) -> StyleBoxFlat:
 var style := StyleBoxFlat.new()
 style.bg_color=fill;style.border_color=border
 style.set_border_width_all(1 if border.a>0 else 0)
 style.set_corner_radius_all(radius)
 style.content_margin_left=padding;style.content_margin_right=padding
 style.content_margin_top=padding*0.65;style.content_margin_bottom=padding*0.65
 if elevated:
  style.shadow_color=Color(0.1,0.17,0.12,0.16);style.shadow_size=12;style.shadow_offset=Vector2(0,5)
 return style
static func focus_box() -> StyleBoxFlat:
 var style := box(Color.TRANSPARENT,Color("#769557"),10,0)
 style.set_border_width_all(3)
 style.expand_margin_left=2;style.expand_margin_right=2
 style.expand_margin_top=2;style.expand_margin_bottom=2
 return style

# True pixel-art UI kit generated by Aseprite (assets/ui/pixel/source/build_ui_pixel_art.lua),
# paired with crisp illustrated 48x48 core HUD icons (assets/ui/nile/icons.svg) to harmonize
# with the restored circular Nile clock dial (assets/ui/nile/clock.svg).
const FRAME_ATLAS = preload("res://assets/ui/pixel/frames_9slice_pixel.png")
const ICON_ATLAS = preload("res://assets/ui/pixel/hud_ui_pixel_atlas.png")
const NILE_ICON_ATLAS = preload("res://assets/ui/nile/icons.svg")
const FRAME_CELL := Vector2(48,48)
const FRAME_COLUMNS := 5
const ICON_CELL := 24
const ICON_COLUMNS := 8
const NILE_ICON_CELL := 48
const NILE_ICON_INDEX := {
 "bag":0,"notebook":1,"outings":2,"settings":3,"actions":4,"money":5,"hunger":6,"rest":7,"mood":8
}
const ICON_INDEX := {
 "bag":0,"notebook":1,"outings":2,"settings":3,"actions":4,"money":5,"hunger":6,"rest":7,
 "mood":8,"pause":9,"play":10,"save":11,"close":12,"check":13,"mute":14,"sound":15,
 "dawn":16,"morning":17,"noon":18,"evening":19,"night":20,"flame_off":21,"flame_low":22,"flame_med":23,
 "flame_high":24,"cut":25,"stir":26,"pour":27,"sparkle":28,"warn":29,"info":30,"walls":31,
 "floor":32,"decor":33,"camera":34,"cat_all":35,"cat_ingredient":36,"cat_prepared":37,"cat_equipment":38,"arrow_swap":39
}
static var _icon_cache: Dictionary={}
static func texture_box(index: int, padding: int = 10, vertical_padding: int = 6, corner_margin: int = 9) -> StyleBoxTexture:
 var style := StyleBoxTexture.new()
 style.texture=FRAME_ATLAS
 style.region_rect=Rect2(Vector2(index%FRAME_COLUMNS, floori(float(index)/FRAME_COLUMNS))*FRAME_CELL,FRAME_CELL)
 for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
  style.set_texture_margin(side,corner_margin)
  style.set_content_margin(side,padding if side==SIDE_LEFT or side==SIDE_RIGHT else vertical_padding)
 return style
static func icon_texture(key: String) -> Texture2D:
 var resolved := key if (NILE_ICON_INDEX.has(key) or ICON_INDEX.has(key)) else "info"
 if _icon_cache.has(resolved):return _icon_cache[resolved]
 var result := AtlasTexture.new()
 if NILE_ICON_INDEX.has(resolved):
  var nidx := int(NILE_ICON_INDEX[resolved])
  result.atlas=NILE_ICON_ATLAS
  result.region=Rect2(nidx*NILE_ICON_CELL,0,NILE_ICON_CELL,NILE_ICON_CELL)
 else:
  var idx := int(ICON_INDEX[resolved])
  result.atlas=ICON_ATLAS
  result.region=Rect2((idx%ICON_COLUMNS)*ICON_CELL,floori(float(idx)/ICON_COLUMNS)*ICON_CELL,ICON_CELL,ICON_CELL)
 result.filter_clip=true
 _icon_cache[resolved]=result
 return result
static func pixel_icon(key: String, extent: float = 22.0) -> TextureRect:
 var rect := TextureRect.new()
 rect.texture=icon_texture(key)
 rect.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR if NILE_ICON_INDEX.has(key) else CanvasItem.TEXTURE_FILTER_NEAREST
 rect.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 rect.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
 rect.custom_minimum_size=Vector2.ONE*extent
 rect.size_flags_vertical=Control.SIZE_SHRINK_CENTER
 rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
 return rect
static func _apply_nile_assets(t: Theme) -> void:
 t.set_stylebox("panel","PanelContainer",texture_box(0,12,8))
 t.set_stylebox("panel","Sheet",texture_box(0,14,10))
 t.set_stylebox("panel","Card",texture_box(1,10,8))
 t.set_stylebox("panel","Inset",texture_box(2,8,6))
 t.set_stylebox("panel","PopupPanel",texture_box(0,12,8))
 t.set_stylebox("panel","PopupMenu",texture_box(3,10,7))
 t.set_type_variation("HudBadge","PanelContainer")
 var badge := texture_box(3,8,4,8)
 badge.set_content_margin(SIDE_TOP,3)
 badge.set_content_margin(SIDE_BOTTOM,5)
 t.set_stylebox("panel","HudBadge",badge)
 t.set_type_variation("CompactDialog","PanelContainer")
 t.set_stylebox("panel","CompactDialog",texture_box(0,14,12))
 t.set_type_variation("InteractionPill","PanelContainer")
 t.set_stylebox("panel","InteractionPill",texture_box(25,12,5,8))
 t.set_type_variation("ToastPill","PanelContainer")
 t.set_stylebox("panel","ToastPill",texture_box(24,12,6,8))
 t.set_type_variation("MiniStatusChip","PanelContainer")
 t.set_stylebox("panel","MiniStatusChip",texture_box(26,8,3,7))
 t.set_type_variation("OrderTicket","PanelContainer")
 t.set_stylebox("panel","OrderTicket",texture_box(23,8,8,8))
 t.set_type_variation("DropTargetSlot","PanelContainer")
 t.set_stylebox("panel","DropTargetSlot",texture_box(22,4,4,8))
 t.set_type_variation("MasteryBadge","PanelContainer")
 t.set_stylebox("panel","MasteryBadge",texture_box(27,6,3,7))
 t.set_type_variation("StationTabActive","Button")
 t.set_type_variation("StationTabIdle","Button")
 for pair in [["StationTabActive",28,IVORY],["StationTabIdle",29,INK]]:
  var tab_kind: String=pair[0]
  var style := texture_box(int(pair[1]),10,5,8)
  for state in ["normal","hover","pressed","disabled"]:
   t.set_stylebox(state,tab_kind,style)
   t.set_stylebox(state+"_mirrored",tab_kind,style)
  for prop in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
   t.set_color(prop,tab_kind,pair[2])
  t.set_stylebox("focus",tab_kind,focus_box())
 t.set_type_variation("NileButton","Button")
 for kind in ["Button","OptionButton","PrimaryButton","QuietButton","DangerButton","NileButton"]:
  var start: int={"Button":4,"OptionButton":4,"PrimaryButton":8,"QuietButton":4,"DangerButton":16,"NileButton":12}[kind]
  for index in range(4):
   var state: String=["normal","hover","pressed","disabled"][index]
   var style := texture_box(start+index,10,5,8)
   # The painted face ends above the atlas shadow. Center text in the face.
   style.set_content_margin(SIDE_TOP,4)
   style.set_content_margin(SIDE_BOTTOM,7)
   t.set_stylebox(state,kind,style)
   t.set_stylebox(state+"_mirrored",kind,style)
  var ink := IVORY if kind in ["PrimaryButton","DangerButton","NileButton"] else INK
  for property in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:t.set_color(property,kind,ink)
  t.set_color("font_disabled_color",kind,Color("#756b60"))
  t.set_stylebox("focus",kind,focus_box())
  t.set_stylebox("focus_mirrored",kind,t.get_stylebox("focus",kind))

# Distinct tactile surfaces; the same accessibility and localization primitives.
const NOTEBOOK_ART = preload("res://assets/ui/nile/notebook.svg")
const PAPER_ART = preload("res://assets/ui/nile/paper.svg")
const SPEECH_ART = preload("res://assets/ui/nile/speech.svg")
static func story_box(art: Texture2D,margin: int,padding: int,vertical: int) -> StyleBoxTexture:
 var style := StyleBoxTexture.new()
 style.texture=art
 for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
  style.set_texture_margin(side,margin)
  style.set_content_margin(side,padding if side==SIDE_LEFT or side==SIDE_RIGHT else vertical)
 return style
static func _apply_story_surfaces(t: Theme) -> void:
 for kind in ["NotebookCover","NotebookPage","TitleTray","DialogueFrame","PersonPage"]:
  t.set_type_variation(kind,"PanelContainer")
 t.set_stylebox("panel","NotebookCover",story_box(NOTEBOOK_ART,18,22,16))
 t.set_stylebox("panel","NotebookPage",story_box(PAPER_ART,8,14,12))
 t.set_stylebox("panel","PersonPage",story_box(PAPER_ART,8,14,12))
 t.set_stylebox("panel","TitleTray",texture_box(3,16,12))
 t.set_stylebox("panel","DialogueFrame",box(Color.TRANSPARENT,Color.TRANSPARENT,0,0))
 t.set_type_variation("SpeakerTag","Label")
 t.set_stylebox("normal","SpeakerTag",texture_box(12,14,5))
 t.set_color("font_color","SpeakerTag",IVORY)
 t.set_font_size("font_size","SpeakerTag",18)
 t.set_type_variation("DialogueLine","Label")
 t.set_stylebox("normal","DialogueLine",story_box(SPEECH_ART,18,16,12))
 t.set_font_size("font_size","DialogueLine",17)
 t.set_type_variation("NotebookTabs","TabBar")
 t.set_stylebox("tab_selected","NotebookTabs",texture_box(12,14,6))
 t.set_stylebox("tab_hovered","NotebookTabs",texture_box(5,14,6))
 t.set_stylebox("tab_unselected","NotebookTabs",texture_box(4,14,6))
 t.set_color("font_selected_color","NotebookTabs",IVORY)
 t.set_color("font_unselected_color","NotebookTabs",INK)
 t.set_color("font_hovered_color","NotebookTabs",INK)
 t.set_type_variation("NotebookSection","Label")
 t.set_color("font_color","NotebookSection",Color("#24616b"))
 t.set_font_size("font_size","NotebookSection",20)

# Distinct work surfaces: a storage tray, a seller's board, and recipe paper.
static func _apply_work_surfaces(t: Theme) -> void:
 for kind in ["InventoryBag","ShopBoard","CookingBoard","StorageTray","ItemSlot","SelectedItemSlot","ItemDetail","StationTray","RecipePaper","OrderSlip"]:
  t.set_type_variation(kind,"PanelContainer")
 t.set_stylebox("panel","InventoryBag",texture_box(0,14,10))
 t.set_stylebox("panel","ShopBoard",texture_box(0,14,10))
 t.set_stylebox("panel","CookingBoard",texture_box(0,12,8))
 t.set_stylebox("panel","StorageTray",texture_box(2,8,6))
 t.set_stylebox("panel","ItemSlot",texture_box(20,4,4,8))
 t.set_stylebox("panel","SelectedItemSlot",texture_box(21,4,4,8))
 t.set_stylebox("panel","ItemDetail",texture_box(1,10,8))
 t.set_stylebox("panel","RecipePaper",texture_box(23,10,8,8))
 t.set_stylebox("panel","StationTray",texture_box(2,8,6))
 t.set_stylebox("panel","OrderSlip",texture_box(23,8,8,8))
 t.set_type_variation("ShopHeading","Label")
 t.set_font_size("font_size","ShopHeading",20)
 t.set_color("font_color","ShopHeading",Color("#24616b"))
 t.set_type_variation("PriceTag","Label")
 t.set_font_size("font_size","PriceTag",14)
 t.set_color("font_color","PriceTag",Color("#78562c"))

const RECEIPT_ART=preload("res://assets/ui/nile/receipt.svg")
static func _apply_daily_surfaces(t: Theme) -> void:
 for kind in ["JourneyTicket","ArrangementDock","ReceiptSheet","SupplierLedger","MenuBoard","SleepCard","VisitorNote","SettingsPage"]:
  t.set_type_variation(kind,"PanelContainer")
 t.set_stylebox("panel","JourneyTicket",story_box(PAPER_ART,8,18,14))
 t.set_stylebox("panel","ArrangementDock",texture_box(2,12,7))
 t.set_stylebox("panel","ReceiptSheet",story_box(RECEIPT_ART,12,18,16))
 t.set_stylebox("panel","SupplierLedger",story_box(NOTEBOOK_ART,18,18,12))
 t.set_stylebox("panel","MenuBoard",story_box(NOTEBOOK_ART,18,18,12))
 t.set_stylebox("panel","SleepCard",texture_box(3,14,10))
 t.set_stylebox("panel","VisitorNote",story_box(PAPER_ART,8,14,10))
 t.set_stylebox("panel","SettingsPage",story_box(PAPER_ART,8,12,10))
 t.set_type_variation("Notice","Label")
 t.set_stylebox("normal","Notice",texture_box(24,12,6,8))
 t.set_color("font_color","Notice",IVORY)
 t.set_font_size("font_size","Notice",14)

# The first rendered review exposed a nearly monochrome card treatment.
# Semantic headings give the work surfaces their own identity without new state.
static func _apply_review_surfaces(t: Theme) -> void:
 for entry in [["SectionOlive",8],["SectionNile",12],["SectionClay",16]]:
  var kind: String=entry[0]
  t.set_type_variation(kind,"PanelContainer")
  t.set_stylebox("panel",kind,texture_box(int(entry[1]),12,7))
 t.set_type_variation("NotebookBook","TabContainer")
 t.set_stylebox("panel","NotebookBook",story_box(PAPER_ART,8,14,12))
 for kind in ["TabContainer","NotebookBook"]:
  t.set_stylebox("tab_selected",kind,texture_box(12,14,6))
  t.set_stylebox("tab_hovered",kind,texture_box(5,14,6))
  t.set_stylebox("tab_unselected",kind,texture_box(4,14,6))
  t.set_color("font_selected_color",kind,IVORY)
  t.set_color("font_unselected_color",kind,INK)
  t.set_color("font_hovered_color",kind,INK)
 for kind in ["LineEdit","TextEdit"]:
  t.set_stylebox("normal",kind,box(Color("#fff4df"),LINE,8,9))

# Workbench and notebook details are intentionally different presentation roles.
static func _apply_reading_workbench(t: Theme) -> void:
 t.set_type_variation("StationStatus","PanelContainer")
 t.set_stylebox("panel","StationStatus",texture_box(2,10,5))
 t.set_type_variation("NotebookBookmark","PanelContainer")
 t.set_stylebox("panel","NotebookBookmark",texture_box(3,8,5))
 t.set_type_variation("NotebookPassage","Label")
 t.set_stylebox("normal","NotebookPassage",story_box(PAPER_ART,8,12,8))
 for entry in [["RecipeStepDone",8,IVORY],["RecipeStepNow",16,IVORY],["RecipeStepLater",4,MUTED],["ContactMonogram",12,IVORY]]:
  var kind: String=entry[0]
  t.set_type_variation(kind,"Label")
  t.set_stylebox("normal",kind,texture_box(int(entry[1]),6,3))
  t.set_color("font_color",kind,entry[2])
  t.set_font_size("font_size",kind,24 if kind=="ContactMonogram" else 14)
 for entry in [["CookingProgress",Color("#b55e37")],["ContactProgress",Color("#66834a")]]:
  var kind: String=entry[0]
  t.set_type_variation(kind,"ProgressBar")
  t.set_stylebox("background",kind,box(Color("#e1c9a3"),Color.TRANSPARENT,4,0))
  t.set_stylebox("fill",kind,box(entry[1],Color.TRANSPARENT,4,0))

# Separate density profile; never mutate the shared desktop Theme or shrink
# interactive targets below 44 logical pixels just to fit more chrome.
const COMPACT_WIDTH := 740.0
const COMPACT_HEIGHT := 580.0
const SHORT_LANDSCAPE_HEIGHT := 480.0
const COMPACT_HUD_CLEARANCE := 86.0
static var _compact_theme: Theme
static var _tight_theme: Theme
static func compact_for(extent: Vector2) -> bool:
 return extent.x<COMPACT_WIDTH or extent.y<COMPACT_HEIGHT
static func short_landscape_for(extent: Vector2) -> bool:
 return extent.x>extent.y and extent.y<SHORT_LANDSCAPE_HEIGHT
static func density_name(extent: Vector2) -> String:
 if short_landscape_for(extent):return "tight"
 return "compact" if compact_for(extent) else "regular"
static func for_viewport(extent: Vector2) -> Theme:
 if short_landscape_for(extent):return make_tight()
 return make_compact() if compact_for(extent) else make()
static func for_gameplay(extent: Vector2) -> Theme:
 return make_tight() if short_landscape_for(extent) else make_compact()
static func make_compact() -> Theme:
 if _compact_theme!=null:return _compact_theme
 var t := make().duplicate() as Theme
 t.default_font_size=15
 for entry in [["Heading",20],["NotebookSection",18],["ShopHeading",18],["Muted",13],["DialogueLine",16],["SpeakerTag",16],["PriceTag",14]]:
  t.set_font_size("font_size",str(entry[0]),int(entry[1]))
 for kind in ["TabBar","TabContainer","NotebookTabs","NotebookBook"]:
  t.set_font_size("font_size",kind,14)
  for state in ["tab_selected","tab_hovered","tab_unselected","tab_disabled"]:
   if not t.has_stylebox(state,kind):continue
   var tab := t.get_stylebox(state,kind).duplicate() as StyleBox
   for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:tab.set_content_margin(side,5 if side==SIDE_LEFT or side==SIDE_RIGHT else 3)
   t.set_stylebox(state,kind,tab)
 for kind in ["Sheet","PanelContainer","Card","Inset","NotebookCover","NotebookPage","PersonPage","InventoryBag","StorageTray","ItemSlot","SelectedItemSlot","ItemDetail","ShopBoard","CookingBoard","StationTray","RecipePaper","OrderSlip","NotebookBookmark","StationStatus","ArrangementDock","SectionOlive","SectionNile","SectionClay","ReceiptSheet","SupplierLedger","JourneyTicket","SleepCard","VisitorNote","SettingsPage","MenuBoard"]:
  if not t.has_stylebox("panel",kind):continue
  var frame := t.get_stylebox("panel",kind).duplicate() as StyleBox
  for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
   var cap := 9.0 if side==SIDE_LEFT or side==SIDE_RIGHT else 5.0
   frame.set_content_margin(side,minf(frame.get_margin(side),cap))
  t.set_stylebox("panel",kind,frame)
 for kind in ["VBoxContainer","HBoxContainer"]:t.set_constant("separation",kind,6)
 for kind in ["HFlowContainer","VFlowContainer"]:
  t.set_constant("h_separation",kind,6)
  t.set_constant("v_separation",kind,6)
 t.set_type_variation("CompactDialogueFrame","PanelContainer")
 t.set_stylebox("panel","CompactDialogueFrame",texture_box(0,8,5))
 t.set_type_variation("ActiveJobTray","PanelContainer")
 t.set_stylebox("panel","ActiveJobTray",box(Color.TRANSPARENT,Color.TRANSPARENT,0,0))
 var speech := t.get_stylebox("normal","DialogueLine").duplicate() as StyleBox
 # Respect the painted speech border and its bottom shadow.
 speech.set_content_margin(SIDE_LEFT,10)
 speech.set_content_margin(SIDE_RIGHT,10)
 speech.set_content_margin(SIDE_TOP,4)
 speech.set_content_margin(SIDE_BOTTOM,7)
 t.set_stylebox("normal","DialogueLine",speech)
 _apply_density_stacks(t,5,6,6)
 _fit_button_margins(t,8,4,8)
 _fit_badge_margins(t,8)
 _fit_title_margins(t,10,8,12)
 _compact_theme=t
 return _compact_theme

# Shared spacing tokens. Containers inherit density rather than enforcing
# desktop-only gaps on every window.
static func _apply_density_stacks(t: Theme, card_gap: int, scroll_gap: int, header_gap: int) -> void:
 for entry in [["ContentStack","VBoxContainer",card_gap],["ScrollStack","VBoxContainer",scroll_gap],["BannerRow","HBoxContainer",header_gap]]:
  var kind: String=entry[0]
  t.set_type_variation(kind,str(entry[1]))
  t.set_constant("separation",kind,int(entry[2]))

# Clone styles to preserve the original desktop theme and optical correction.
static func _fit_button_margins(t: Theme, horizontal: int, upper: int, lower: int) -> void:
 for kind in ["Button","OptionButton","PrimaryButton","QuietButton","DangerButton","NileButton"]:
  for state in ["normal","hover","pressed","disabled"]:
   if not t.has_stylebox(state,kind):continue
   var style := t.get_stylebox(state,kind).duplicate() as StyleBox
   style.set_content_margin(SIDE_LEFT,horizontal)
   style.set_content_margin(SIDE_RIGHT,horizontal)
   style.set_content_margin(SIDE_TOP,upper)
   style.set_content_margin(SIDE_BOTTOM,lower)
   t.set_stylebox(state,kind,style)
   t.set_stylebox(state+"_mirrored",kind,style)

# The HUD badge artwork needs vertical space for its lower shadow even
# when the font's natural line box shrinks.
static func _fit_badge_margins(t: Theme, horizontal: int) -> void:
 var badge := t.get_stylebox("panel","HudBadge").duplicate() as StyleBox
 badge.set_content_margin(SIDE_LEFT,horizontal)
 badge.set_content_margin(SIDE_RIGHT,horizontal)
 badge.set_content_margin(SIDE_TOP,3)
 badge.set_content_margin(SIDE_BOTTOM,7)
 t.set_stylebox("panel","HudBadge",badge)

# Title tray uses painted borders and lower shadow; do not squeeze them
# with the generic dense panel caps.
static func _fit_title_margins(t: Theme, horizontal: int, upper: int, lower: int) -> void:
 var tray := t.get_stylebox("panel","TitleTray").duplicate() as StyleBox
 tray.set_content_margin(SIDE_LEFT,horizontal)
 tray.set_content_margin(SIDE_RIGHT,horizontal)
 tray.set_content_margin(SIDE_TOP,upper)
 tray.set_content_margin(SIDE_BOTTOM,lower)
 t.set_stylebox("panel","TitleTray",tray)

# Short landscape: preserve actual input rectangles instead of scaling a
# Control subtree. All existing 44px action minimums remain unchanged.
static func make_tight() -> Theme:
 if _tight_theme!=null:return _tight_theme
 var t := make_compact().duplicate() as Theme
 t.default_font_size=14
 for entry in [["Heading",18],["NotebookSection",16],["ShopHeading",16],["Muted",12],["DialogueLine",15],["SpeakerTag",14],["PriceTag",13],["Button",14],["OptionButton",14]]:
  t.set_font_size("font_size",str(entry[0]),int(entry[1]))
 for kind in ["TabBar","TabContainer","NotebookTabs","NotebookBook"]:
  t.set_font_size("font_size",kind,13)
 for kind in ["VBoxContainer","HBoxContainer"]:t.set_constant("separation",kind,4)
 for kind in ["HFlowContainer","VFlowContainer","GridContainer"]:
  t.set_constant("h_separation",kind,4)
  t.set_constant("v_separation",kind,4)
 _apply_density_stacks(t,4,4,4)
 _fit_button_margins(t,6,3,7)
 _fit_badge_margins(t,6)
 _fit_title_margins(t,8,6,10)
 for kind in ["Sheet","PanelContainer","Card","Inset","NotebookCover","NotebookPage","PersonPage","InventoryBag","StorageTray","ItemSlot","SelectedItemSlot","ItemDetail","ShopBoard","CookingBoard","StationTray","RecipePaper","OrderSlip","NotebookBookmark","StationStatus","ArrangementDock","SectionOlive","SectionNile","SectionClay","ReceiptSheet","SupplierLedger","JourneyTicket","SleepCard","VisitorNote","SettingsPage","MenuBoard","CompactDialogueFrame","TabContainer","NotebookBook"]:
  if not t.has_stylebox("panel",kind):continue
  var frame := t.get_stylebox("panel",kind).duplicate() as StyleBox
  for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
   var cap := 6.0 if side==SIDE_LEFT or side==SIDE_RIGHT else 3.0
   frame.set_content_margin(side,minf(frame.get_margin(side),cap))
  t.set_stylebox("panel",kind,frame)
 # Keep real reading insets even in tight mode: the art has a shadow and
 # rounded corners, which should not overlap Arabic glyphs or descenders.
 var speech := t.get_stylebox("normal","DialogueLine").duplicate() as StyleBox
 speech.set_content_margin(SIDE_LEFT,10)
 speech.set_content_margin(SIDE_RIGHT,10)
 speech.set_content_margin(SIDE_TOP,4)
 speech.set_content_margin(SIDE_BOTTOM,7)
 t.set_stylebox("normal","DialogueLine",speech)
 var speaker := t.get_stylebox("normal","SpeakerTag").duplicate() as StyleBox
 speaker.set_content_margin(SIDE_LEFT,8)
 speaker.set_content_margin(SIDE_RIGHT,8)
 speaker.set_content_margin(SIDE_TOP,3)
 speaker.set_content_margin(SIDE_BOTTOM,6)
 t.set_stylebox("normal","SpeakerTag",speaker)
 _tight_theme=t
 return _tight_theme
