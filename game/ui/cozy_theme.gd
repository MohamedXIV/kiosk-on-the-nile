class_name CozyTheme
extends RefCounted
## Stitch Tactile Game UI presentation tokens shared by every native game surface.
## Zero-shader StyleBoxFlat cut-paper system (2px Espresso Ink border, 4px->2px pressable lip).

# Core Espresso Ink & legacy aliases (preserved for backward compatibility)
const ESPRESSO_INK := Color("#201B0C")
const INK := Color("#201B0C")
const IVORY := Color("#FFF9EF") # 16.39:1 AAA contrast vs INK
const MUTED := Color("#3F484A") # 8.96:1 AAA contrast vs IVORY
const SAGE := Color("#5BB381")
const LINE := Color("#6F797A")

# Deep Corniche Dusk ramp (live HUD, app headers, trays, cooking, dialogue)
const DUSK_SURFACE := Color("#16262E")
const DUSK_LOW := Color("#1D303A")
const DUSK_CONTAINER := Color("#243A45")
const DUSK_HIGH := Color("#2E4754")
const DUSK_TEXT := Color("#FDF4DC")
const DUSK_MUTED := Color("#BEC8CA")

# Warm Papyrus ramp (paper sheets, Kashkool, receipts, tickets, inspectors)
const PAPYRUS := Color("#FFF9EF")
const PAPYRUS_LOW := Color("#FDF3DA")
const PAPYRUS_CONTAINER := Color("#F7EDD4")
const PAPYRUS_HIGH := Color("#F1E8CF")

# Semantic Accents (WCAG 2.1 AA/AAA verified)
const AMBER := Color("#F2A93B")
const AMBER_HOVER := Color("#F7BC5E")
const AMBER_PRESSED := Color("#DF9527")
const AMBER_CONTAINER := Color("#3F2E00")
const ON_AMBER_CONTAINER := Color("#FFDF9A")
const MINT := Color("#5BB381")
const ON_MINT := Color("#0E2417")
const NILE := Color("#1F6E78")
const NILE_HOVER := Color("#27828E")
const NILE_PRESSED := Color("#17565E")
const NILE_DARK := Color("#00555E")
const NILE_LIGHT := Color("#8BD2DD")
const TERRACOTTA := Color("#A7391D") # #FFFFFF text = 6.47:1 AA
const TERRACOTTA_HOVER := Color("#BC4526")
const TERRACOTTA_PRESSED := Color("#8D2E16")
const ON_TERRACOTTA := Color("#FFFFFF")
const DISABLED_TEXT := Color("#87928A")

# Radii tokens
const RADIUS_SM := 8
const RADIUS_DEFAULT := 12
const RADIUS_MD := 14
const RADIUS_LG := 20
const RADIUS_PILL := 9999

# Cairo's default vertical metrics reserve almost twice the nominal font size.
const FONT_TOP_TRIM := -4
const FONT_BOTTOM_TRIM := -3

static var _theme: Theme
static var _compact_theme: Theme
static var _tight_theme: Theme
static var _font_family: String = "readex"
static var _display_variation: FontVariation
static var _body_variation: FontVariation
static var _mono_variation: FontVariation
static var _cached_readex: Font
static var _cached_cairo: Font
static var _cached_noto_ar: Font
static var _cached_noto_en: Font
static var _cached_space_mono_bold: Font
static var _cached_space_mono_reg: Font

static func font_family() -> String:
	return _font_family

static func _load_font_cached(path: String) -> Font:
	if ResourceLoader.exists(path):
		return load(path) as Font
	return null

static func _ensure_fonts() -> void:
	if _cached_readex == null:
		_cached_readex = _load_font_cached("res://assets/fonts/ReadexPro-Variable.ttf")
	if _cached_noto_ar == null:
		_cached_noto_ar = _load_font_cached("res://assets/fonts/NotoSansArabic.ttf")
	if _cached_noto_en == null:
		_cached_noto_en = _load_font_cached("res://assets/fonts/NotoSans.ttf")
	if _cached_cairo == null:
		_cached_cairo = _load_font_cached("res://assets/fonts/Cairo.ttf")
	if _cached_space_mono_bold == null:
		_cached_space_mono_bold = _load_font_cached("res://assets/fonts/SpaceMono-Bold.ttf")
	if _cached_space_mono_reg == null:
		_cached_space_mono_reg = _load_font_cached("res://assets/fonts/SpaceMono-Regular.ttf")

static func _ensure_variations() -> void:
	_ensure_fonts()
	var needs_apply := false
	if _display_variation == null:
		_display_variation = FontVariation.new()
		needs_apply = true
	if _body_variation == null:
		_body_variation = FontVariation.new()
		needs_apply = true
	if _mono_variation == null:
		_mono_variation = FontVariation.new()
		var mono_base: Font = _cached_space_mono_bold if _cached_space_mono_bold != null else _cached_space_mono_reg
		if mono_base != null:
			_mono_variation.base_font = mono_base
			var mono_fbs: Array[Font] = []
			if _cached_space_mono_reg != null and _cached_space_mono_reg != mono_base:
				mono_fbs.append(_cached_space_mono_reg)
			if _cached_noto_ar != null:
				mono_fbs.append(_cached_noto_ar)
			if _cached_noto_en != null:
				mono_fbs.append(_cached_noto_en)
			_mono_variation.fallbacks = mono_fbs
			_mono_variation.spacing_top = -1
			_mono_variation.spacing_bottom = -1
		elif _cached_noto_ar != null:
			_mono_variation.base_font = _cached_noto_ar
			_mono_variation.fallbacks = [_cached_noto_en] if _cached_noto_en != null else []
		elif _cached_cairo != null:
			_mono_variation.base_font = _cached_cairo
	if needs_apply:
		_apply_font_to_variations(_font_family)

static func _apply_font_to_variations(family: String) -> void:
	_ensure_fonts()
	if _display_variation == null or _body_variation == null:
		return
	var noto_fbs: Array[Font] = []
	if _cached_noto_en != null:
		noto_fbs.append(_cached_noto_en)

	if family == "cairo" and _cached_cairo != null:
		_display_variation.base_font = _cached_cairo
		_display_variation.fallbacks = []
		_display_variation.variation_opentype = {}
		_display_variation.spacing_top = FONT_TOP_TRIM
		_display_variation.spacing_bottom = FONT_BOTTOM_TRIM
		_body_variation.base_font = _cached_cairo
		_body_variation.fallbacks = []
		_body_variation.variation_opentype = {}
		_body_variation.spacing_top = FONT_TOP_TRIM
		_body_variation.spacing_bottom = FONT_BOTTOM_TRIM
		return

	if family == "noto" and _cached_noto_ar != null:
		_display_variation.base_font = _cached_noto_ar
		_display_variation.fallbacks = noto_fbs
		_display_variation.variation_opentype = {}
		_display_variation.spacing_top = -1
		_display_variation.spacing_bottom = -1
		_body_variation.base_font = _cached_noto_ar
		_body_variation.fallbacks = noto_fbs
		_body_variation.variation_opentype = {}
		_body_variation.spacing_top = -1
		_body_variation.spacing_bottom = -1
		return

	# Default: "readex" -> Readex Pro Bold (display/labels) + Noto Sans Arabic (body/dialogue)
	if _cached_readex != null:
		_display_variation.base_font = _cached_readex
		var disp_fbs: Array[Font] = []
		if _cached_noto_ar != null:
			disp_fbs.append(_cached_noto_ar)
		if _cached_noto_en != null:
			disp_fbs.append(_cached_noto_en)
		_display_variation.fallbacks = disp_fbs
		var ts := TextServerManager.get_primary_interface()
		if ts != null:
			_display_variation.variation_opentype = {ts.name_to_tag("wght"): 700}
		else:
			_display_variation.variation_opentype = {}
		_display_variation.spacing_top = -1
		_display_variation.spacing_bottom = -1
	elif _cached_cairo != null:
		_display_variation.base_font = _cached_cairo
		_display_variation.fallbacks = []
		_display_variation.variation_opentype = {}
		_display_variation.spacing_top = FONT_TOP_TRIM
		_display_variation.spacing_bottom = FONT_BOTTOM_TRIM

	if _cached_noto_ar != null:
		_body_variation.base_font = _cached_noto_ar
		var body_fbs: Array[Font] = []
		if _cached_noto_en != null:
			body_fbs.append(_cached_noto_en)
		if _cached_readex != null:
			body_fbs.append(_cached_readex)
		_body_variation.fallbacks = body_fbs
		_body_variation.variation_opentype = {}
		_body_variation.spacing_top = -1
		_body_variation.spacing_bottom = -1
	elif _cached_readex != null:
		_body_variation.base_font = _cached_readex
		_body_variation.fallbacks = []
		_body_variation.variation_opentype = {}
		_body_variation.spacing_top = -1
		_body_variation.spacing_bottom = -1
	elif _cached_cairo != null:
		_body_variation.base_font = _cached_cairo
		_body_variation.fallbacks = []
		_body_variation.variation_opentype = {}
		_body_variation.spacing_top = FONT_TOP_TRIM
		_body_variation.spacing_bottom = FONT_BOTTOM_TRIM

static func display_font() -> Font:
	_ensure_variations()
	return _display_variation

static func body_font() -> Font:
	_ensure_variations()
	return _body_variation

static func mono_font() -> Font:
	_ensure_variations()
	return _mono_variation

static func set_font_family(family: String) -> void:
	var normalized := family if family in ["readex", "cairo", "noto"] else "readex"
	_font_family = normalized
	_ensure_variations()
	_apply_font_to_variations(normalized)
	for cached in [_theme, _compact_theme, _tight_theme]:
		if cached != null:
			cached.emit_changed()

# ---------------------------------------------------------------------------
# Zero-Shader Stitch Tactile StyleBoxFlat Primitives
# ---------------------------------------------------------------------------
static func flat_box(fill: Color, border_bottom: int = 4, radius: int = RADIUS_DEFAULT, pad_x: int = 12, pad_y: int = 8, border_color: Color = ESPRESSO_INK, border_width: int = 2) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border_color
	if border_color.a > 0.0 and border_width > 0:
		style.border_width_left = border_width
		style.border_width_right = border_width
		style.border_width_top = border_width
		style.border_width_bottom = maxi(border_width, border_bottom)
	else:
		style.set_border_width_all(0)
	style.set_corner_radius_all(radius)
	style.anti_aliasing = true
	style.anti_aliasing_size = 1.0
	style.content_margin_left = pad_x
	style.content_margin_right = pad_x
	style.content_margin_top = pad_y
	style.content_margin_bottom = pad_y
	return style

static func pressed_flat_box(fill: Color, radius: int = RADIUS_DEFAULT, pad_x: int = 12, pad_y: int = 8, border_color: Color = ESPRESSO_INK, border_width: int = 2) -> StyleBoxFlat:
	var style := flat_box(fill, border_width, radius, pad_x, pad_y, border_color, border_width)
	# Collapsing bottom lip 4px -> 2px shifts content down 2px cleanly without resizing layout
	style.content_margin_top = pad_y + 2
	style.content_margin_bottom = maxf(2.0, pad_y - 2)
	return style

static func box(fill: Color, border: Color, radius: int, padding: int, elevated: bool = false) -> StyleBoxFlat:
	var bw := 2 if border.a > 0.0 else 0
	var bb := 4 if (elevated and bw > 0) else bw
	var style := flat_box(fill, bb, radius, padding, int(round(padding * 0.65)), border, bw)
	if elevated:
		style.shadow_color = Color(0.125, 0.106, 0.047, 0.20)
		style.shadow_size = 8
		style.shadow_offset = Vector2(0, 4)
	return style

static func focus_box(radius: int = RADIUS_DEFAULT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color.TRANSPARENT
	style.border_color = NILE_LIGHT
	style.set_border_width_all(3)
	style.set_corner_radius_all(radius)
	style.anti_aliasing = true
	style.expand_margin_left = 2
	style.expand_margin_right = 2
	style.expand_margin_top = 2
	style.expand_margin_bottom = 2
	return style

## Legacy compatibility helper (e.g. hud.gd _thought) mapped cleanly to Stitch StyleBoxFlat.
static func texture_box(index: int, padding: int = 10, vertical_padding: int = 6, _corner_margin: int = 9) -> StyleBoxFlat:
	match index:
		0: return flat_box(PAPYRUS, 4, RADIUS_MD, padding, vertical_padding)
		1: return flat_box(PAPYRUS_LOW, 4, RADIUS_DEFAULT, padding, vertical_padding)
		2: return flat_box(DUSK_CONTAINER, 4, RADIUS_DEFAULT, padding, vertical_padding)
		3: return flat_box(DUSK_SURFACE, 4, RADIUS_DEFAULT, padding, vertical_padding)
		8, 9, 10, 11: return flat_box(AMBER, 4, RADIUS_DEFAULT, padding, vertical_padding)
		12, 13, 14, 15: return flat_box(NILE, 4, RADIUS_DEFAULT, padding, vertical_padding)
		16, 17, 18, 19: return flat_box(TERRACOTTA, 4, RADIUS_DEFAULT, padding, vertical_padding)
		23: return flat_box(PAPYRUS, 4, RADIUS_SM, padding, vertical_padding)
		24: return flat_box(DUSK_SURFACE, 4, RADIUS_PILL, padding, vertical_padding)
		25: return flat_box(AMBER, 4, RADIUS_PILL, padding, vertical_padding)
		_: return flat_box(PAPYRUS_CONTAINER, 4, RADIUS_DEFAULT, padding, vertical_padding)

static func _bind_button_states(t: Theme, kind: String, normal_bg: Color, hover_bg: Color, pressed_bg: Color, disabled_bg: Color, text_color: Color, disabled_text: Color, radius: int = RADIUS_DEFAULT, pad_x: int = 12, pad_y: int = 8, border_color: Color = ESPRESSO_INK) -> void:
	var s_normal := flat_box(normal_bg, 4, radius, pad_x, pad_y, border_color, 2)
	var s_hover := flat_box(hover_bg, 4, radius, pad_x, pad_y, border_color, 2)
	var s_pressed := pressed_flat_box(pressed_bg, radius, pad_x, pad_y, border_color, 2)
	var s_disabled := flat_box(disabled_bg, 2, radius, pad_x, pad_y, LINE, 2)
	var s_focus := focus_box(radius)
	var states := {
		"normal": s_normal,
		"hover": s_hover,
		"hover_pressed": s_hover,
		"pressed": s_pressed,
		"disabled": s_disabled,
		"focus": s_focus,
	}
	for state in states:
		var sb: StyleBox = states[state]
		t.set_stylebox(state, kind, sb)
		t.set_stylebox(state + "_mirrored", kind, sb)
	for prop in ["font_color", "font_hover_color", "font_hover_pressed_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(prop, kind, text_color)
	t.set_color("font_disabled_color", kind, disabled_text)
	t.set_font("font", kind, display_font())
	t.set_constant("h_separation", kind, 8)

static func _bind_badge_variation(t: Theme, kind: String, base_type: String, fill: Color, text_color: Color, radius: int = RADIUS_PILL, lip: int = 3, pad_x: int = 10, pad_y: int = 4, font_override: Font = null, font_size: int = 13) -> void:
	t.set_type_variation(kind, base_type)
	var sb := flat_box(fill, lip, radius, pad_x, pad_y, ESPRESSO_INK, 2)
	t.set_stylebox("panel", kind, sb)
	t.set_stylebox("normal", kind, sb)
	t.set_color("font_color", kind, text_color)
	t.set_font("font", kind, font_override if font_override != null else display_font())
	t.set_font_size("font_size", kind, font_size)

# ---------------------------------------------------------------------------
# Unified Nile SVG Icon Atlas
# ---------------------------------------------------------------------------
const NILE_ICON_ATLAS = preload("res://assets/ui/nile/icons.svg")
const NILE_ICON_EXTRA_ATLAS = preload("res://assets/ui/nile/ui_icons_extra.svg")
const ICON_ATLAS = NILE_ICON_ATLAS
const NILE_ICON_CELL := 48
const ICON_CELL := NILE_ICON_CELL
const NILE_EXTRA_COLUMNS := 8
const NILE_ICON_INDEX := {
	"bag": 0, "notebook": 1, "outings": 2, "settings": 3, "actions": 4,
	"money": 5, "hunger": 6, "rest": 7, "mood": 8
}
const ICON_INDEX := NILE_ICON_INDEX
const EXTRA_ICON_INDEX := {
	"pause": 0, "play": 1, "save": 2, "close": 3, "check": 4, "mute": 5, "sound": 6, "dawn": 7,
	"morning": 8, "noon": 9, "evening": 10, "night": 11, "flame_off": 12, "flame_low": 13, "flame_med": 14, "flame_high": 15,
	"cut": 16, "stir": 17, "pour": 18, "sparkle": 19, "warn": 20, "info": 21, "walls": 22, "floor": 23,
	"decor": 24, "camera": 25, "cat_all": 26, "cat_ingredient": 27, "cat_prepared": 28, "cat_equipment": 29, "arrow_swap": 30
}
static var _icon_cache: Dictionary = {}

static func icon_texture(key: String) -> Texture2D:
	var resolved := key if (NILE_ICON_INDEX.has(key) or EXTRA_ICON_INDEX.has(key)) else "info"
	if _icon_cache.has(resolved):
		return _icon_cache[resolved]
	var result := AtlasTexture.new()
	if NILE_ICON_INDEX.has(resolved):
		var nidx := int(NILE_ICON_INDEX[resolved])
		result.atlas = NILE_ICON_ATLAS
		result.region = Rect2(nidx * NILE_ICON_CELL, 0, NILE_ICON_CELL, NILE_ICON_CELL)
	else:
		var idx := int(EXTRA_ICON_INDEX[resolved])
		result.atlas = NILE_ICON_EXTRA_ATLAS
		result.region = Rect2((idx % NILE_EXTRA_COLUMNS) * NILE_ICON_CELL, floori(float(idx) / NILE_EXTRA_COLUMNS) * NILE_ICON_CELL, NILE_ICON_CELL, NILE_ICON_CELL)
	result.filter_clip = true
	_icon_cache[resolved] = result
	return result

static func pixel_icon(key: String, extent: float = 22.0) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = icon_texture(key)
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2.ONE * extent
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect

# ---------------------------------------------------------------------------
# Desktop / Regular Theme Construction
# ---------------------------------------------------------------------------
static func make() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = body_font()
	t.default_font_size = 14
	t.set_constant("line_spacing", "Label", 2)
	t.set_constant("line_separation", "RichTextLabel", 2)

	for kind in ["Label", "RichTextLabel", "Button", "OptionButton", "CheckBox", "CheckButton", "LineEdit", "TextEdit", "SpinBox", "TabBar", "PopupMenu"]:
		t.set_color("font_color", kind, INK)
		t.set_color("font_hover_color", kind, INK)
		t.set_color("font_pressed_color", kind, INK)
		t.set_color("font_hover_pressed_color", kind, INK)
		t.set_color("font_focus_color", kind, INK)
		t.set_color("font_disabled_color", kind, DISABLED_TEXT)
		t.set_color("font_outline_color", kind, Color.TRANSPARENT)
	t.set_color("default_color", "RichTextLabel", INK)

	# Base Containers (Warm Papyrus default -> 16.39:1 AAA with INK labels)
	t.set_stylebox("panel", "PanelContainer", flat_box(PAPYRUS, 4, RADIUS_MD, 14, 10))
	t.set_type_variation("Sheet", "PanelContainer")
	t.set_stylebox("panel", "Sheet", flat_box(PAPYRUS, 4, RADIUS_LG, 16, 12))
	t.set_type_variation("Card", "PanelContainer")
	t.set_stylebox("panel", "Card", flat_box(PAPYRUS_LOW, 4, RADIUS_DEFAULT, 12, 10))
	t.set_type_variation("Inset", "PanelContainer")
	t.set_stylebox("panel", "Inset", flat_box(PAPYRUS_CONTAINER, 2, RADIUS_SM, 10, 8, LINE, 2))
	t.set_stylebox("panel", "PopupPanel", flat_box(PAPYRUS, 4, RADIUS_MD, 14, 10))
	t.set_stylebox("panel", "PopupMenu", flat_box(PAPYRUS, 4, RADIUS_DEFAULT, 10, 8))
	t.set_stylebox("hover", "PopupMenu", flat_box(PAPYRUS_HIGH, 2, RADIUS_SM, 8, 6, ESPRESSO_INK, 2))
	t.set_color("font_hover_color", "PopupMenu", INK)
	t.set_constant("v_separation", "PopupMenu", 8)

	# Core Label variations
	t.set_type_variation("Heading", "Label")
	t.set_font("font", "Heading", display_font())
	t.set_font_size("font_size", "Heading", 18)
	t.set_color("font_color", "Heading", INK)
	t.set_type_variation("Muted", "Label")
	t.set_color("font_color", "Muted", MUTED)
	t.set_font_size("font_size", "Muted", 12)

	# Buttons (Stitch 2px ink border + 4px->2px physical press depression)
	for kind in ["Button", "OptionButton"]:
		_bind_button_states(t, kind, PAPYRUS_LOW, PAPYRUS, PAPYRUS_HIGH, PAPYRUS_CONTAINER, INK, DISABLED_TEXT, RADIUS_DEFAULT, 12, 8)
	t.set_type_variation("PrimaryButton", "Button")
	_bind_button_states(t, "PrimaryButton", AMBER, AMBER_HOVER, AMBER_PRESSED, PAPYRUS_HIGH, ESPRESSO_INK, MUTED, RADIUS_DEFAULT, 14, 8)
	t.set_type_variation("NileButton", "Button")
	_bind_button_states(t, "NileButton", NILE, NILE_HOVER, NILE_PRESSED, DUSK_HIGH, Color.WHITE, DUSK_MUTED, RADIUS_DEFAULT, 14, 8)
	t.set_type_variation("DangerButton", "Button")
	_bind_button_states(t, "DangerButton", TERRACOTTA, TERRACOTTA_HOVER, TERRACOTTA_PRESSED, PAPYRUS_HIGH, ON_TERRACOTTA, MUTED, RADIUS_DEFAULT, 14, 8)
	t.set_type_variation("QuietButton", "Button")
	_bind_button_states(t, "QuietButton", DUSK_CONTAINER, DUSK_HIGH, DUSK_LOW, DUSK_SURFACE, DUSK_TEXT, DUSK_MUTED, RADIUS_DEFAULT, 12, 8)

	# CheckButton & CheckBox (explicit states so hover/pressed never fall back poorly)
	for check_kind in ["CheckButton", "CheckBox"]:
		_bind_button_states(t, check_kind, PAPYRUS_LOW, PAPYRUS, PAPYRUS_HIGH, PAPYRUS_CONTAINER, INK, DISABLED_TEXT, RADIUS_SM, 10, 6)
	t.set_icon("checked", "CheckBox", load("res://assets/ui/cozy/check.svg"))
	t.set_icon("unchecked", "CheckBox", load("res://assets/ui/cozy/unchecked.svg"))
	t.set_icon("checked_disabled", "CheckBox", load("res://assets/ui/cozy/check.svg"))
	t.set_icon("unchecked_disabled", "CheckBox", load("res://assets/ui/cozy/unchecked.svg"))
	t.set_icon("arrow", "OptionButton", load("res://assets/ui/cozy/down.svg"))
	t.set_constant("arrow_margin", "OptionButton", 12)

	# Text inputs
	for kind in ["LineEdit", "TextEdit"]:
		t.set_stylebox("normal", kind, flat_box(PAPYRUS, 2, RADIUS_SM, 10, 8))
		t.set_stylebox("read_only", kind, flat_box(PAPYRUS_CONTAINER, 2, RADIUS_SM, 10, 8, LINE, 2))
		t.set_stylebox("focus", kind, focus_box(RADIUS_SM))
		t.set_color("caret_color", kind, NILE)
		t.set_color("selection_color", kind, Color(AMBER.r, AMBER.g, AMBER.b, 0.35))
		t.set_color("font_placeholder_color", kind, MUTED)

	# Progress Bars (pill tracks)
	t.set_stylebox("background", "ProgressBar", flat_box(DUSK_SURFACE, 2, RADIUS_PILL, 0, 0, ESPRESSO_INK, 2))
	t.set_stylebox("fill", "ProgressBar", flat_box(MINT, 0, RADIUS_PILL, 0, 0, Color.TRANSPARENT, 0))

	# Tabs
	t.set_stylebox("panel", "TabContainer", flat_box(Color.TRANSPARENT, 0, 0, 0, 8, Color.TRANSPARENT, 0))
	var tab_sel := flat_box(AMBER, 4, RADIUS_SM, 14, 7)
	var tab_hov := flat_box(DUSK_HIGH, 3, RADIUS_SM, 14, 7)
	var tab_unsel := flat_box(DUSK_CONTAINER, 3, RADIUS_SM, 14, 7)
	var tab_dis := flat_box(DUSK_SURFACE, 2, RADIUS_SM, 14, 7, LINE, 2)
	for kind in ["TabBar", "TabContainer"]:
		t.set_stylebox("tab_selected", kind, tab_sel)
		t.set_stylebox("tab_hovered", kind, tab_hov)
		t.set_stylebox("tab_unselected", kind, tab_unsel)
		t.set_stylebox("tab_disabled", kind, tab_dis)
		t.set_color("font_selected_color", kind, ESPRESSO_INK)
		t.set_color("font_unselected_color", kind, DUSK_TEXT)
		t.set_color("font_hovered_color", kind, DUSK_TEXT)
		t.set_font("font", kind, display_font())
		t.set_font_size("font_size", kind, 14)

	# Layout containers & Scrollbars
	t.set_constant("separation", "VBoxContainer", 10)
	t.set_constant("separation", "HBoxContainer", 10)
	for kind in ["HFlowContainer", "VFlowContainer"]:
		t.set_constant("h_separation", kind, 10)
		t.set_constant("v_separation", kind, 10)
	for kind in ["HScrollBar", "VScrollBar"]:
		t.set_stylebox("scroll", kind, flat_box(PAPYRUS_HIGH, 0, RADIUS_PILL, 3, 3, Color.TRANSPARENT, 0))
		t.set_stylebox("grabber", kind, flat_box(LINE, 0, RADIUS_PILL, 4, 4, Color.TRANSPARENT, 0))
		t.set_stylebox("grabber_highlight", kind, flat_box(NILE, 0, RADIUS_PILL, 4, 4, Color.TRANSPARENT, 0))
		t.set_stylebox("grabber_pressed", kind, flat_box(AMBER, 0, RADIUS_PILL, 4, 4, Color.TRANSPARENT, 0))

	_apply_hud_and_pills(t)
	_apply_story_surfaces(t)
	_apply_work_surfaces(t)
	_apply_daily_surfaces(t)
	_apply_review_surfaces(t)
	_apply_reading_workbench(t)
	_apply_stitch_helpers(t)
	_apply_density_stacks(t, 8, 12, 10)
	_theme = t
	return _theme

static func _apply_hud_and_pills(t: Theme) -> void:
	t.set_type_variation("HudBadge", "PanelContainer")
	t.set_stylebox("panel", "HudBadge", flat_box(Color(DUSK_SURFACE.r, DUSK_SURFACE.g, DUSK_SURFACE.b, 0.95), 4, RADIUS_DEFAULT, 10, 5))
	t.set_type_variation("CompactDialog", "PanelContainer")
	t.set_stylebox("panel", "CompactDialog", flat_box(PAPYRUS, 4, RADIUS_LG, 16, 14))
	t.set_type_variation("InteractionPill", "PanelContainer")
	t.set_stylebox("panel", "InteractionPill", flat_box(AMBER, 4, RADIUS_PILL, 14, 6))
	t.set_type_variation("ToastPill", "PanelContainer")
	t.set_stylebox("panel", "ToastPill", flat_box(Color(DUSK_SURFACE.r, DUSK_SURFACE.g, DUSK_SURFACE.b, 0.96), 4, RADIUS_PILL, 14, 7))
	t.set_type_variation("MiniStatusChip", "PanelContainer")
	t.set_stylebox("panel", "MiniStatusChip", flat_box(DUSK_CONTAINER, 3, RADIUS_SM, 9, 4))
	t.set_type_variation("OrderTicket", "PanelContainer")
	t.set_stylebox("panel", "OrderTicket", flat_box(PAPYRUS, 4, RADIUS_SM, 10, 8))
	t.set_type_variation("DropTargetSlot", "PanelContainer")
	t.set_stylebox("panel", "DropTargetSlot", flat_box(DUSK_CONTAINER, 3, RADIUS_SM, 5, 5, MINT, 2))
	t.set_type_variation("MasteryBadge", "PanelContainer")
	t.set_stylebox("panel", "MasteryBadge", flat_box(AMBER, 3, RADIUS_PILL, 8, 3))

	t.set_type_variation("StationTabActive", "Button")
	_bind_button_states(t, "StationTabActive", AMBER, AMBER_HOVER, AMBER_PRESSED, PAPYRUS_HIGH, ESPRESSO_INK, MUTED, RADIUS_SM, 12, 6)
	t.set_type_variation("StationTabIdle", "Button")
	_bind_button_states(t, "StationTabIdle", DUSK_CONTAINER, DUSK_HIGH, DUSK_LOW, DUSK_SURFACE, DUSK_TEXT, DUSK_MUTED, RADIUS_SM, 12, 6)

static func _apply_story_surfaces(t: Theme) -> void:
	for kind in ["NotebookCover", "NotebookPage", "TitleTray", "DialogueFrame", "CompactDialogueFrame", "PersonPage", "ActiveJobTray"]:
		t.set_type_variation(kind, "PanelContainer")
	t.set_stylebox("panel", "NotebookCover", flat_box(DUSK_LOW, 4, RADIUS_LG, 16, 12))
	t.set_stylebox("panel", "NotebookPage", flat_box(PAPYRUS, 4, RADIUS_DEFAULT, 14, 12))
	t.set_stylebox("panel", "PersonPage", flat_box(PAPYRUS_LOW, 4, RADIUS_DEFAULT, 14, 12))
	t.set_stylebox("panel", "TitleTray", flat_box(Color(DUSK_SURFACE.r, DUSK_SURFACE.g, DUSK_SURFACE.b, 0.95), 4, RADIUS_LG, 18, 14))
	t.set_stylebox("panel", "DialogueFrame", flat_box(Color.TRANSPARENT, 0, 0, 0, 0, Color.TRANSPARENT, 0))
	t.set_stylebox("panel", "CompactDialogueFrame", flat_box(Color(DUSK_CONTAINER.r, DUSK_CONTAINER.g, DUSK_CONTAINER.b, 0.96), 4, RADIUS_LG, 12, 8))
	t.set_stylebox("panel", "ActiveJobTray", flat_box(Color.TRANSPARENT, 0, 0, 0, 0, Color.TRANSPARENT, 0))

	_bind_badge_variation(t, "SpeakerTag", "Label", NILE, Color.WHITE, RADIUS_SM, 3, 12, 5, display_font(), 15)
	t.set_type_variation("DialogueLine", "Label")
	t.set_stylebox("normal", "DialogueLine", flat_box(DUSK_LOW, 3, RADIUS_DEFAULT, 14, 10))
	t.set_color("font_color", "DialogueLine", DUSK_TEXT)
	t.set_font("font", "DialogueLine", body_font())
	t.set_font_size("font_size", "DialogueLine", 15)

	t.set_type_variation("NotebookTabs", "TabBar")
	t.set_stylebox("tab_selected", "NotebookTabs", flat_box(AMBER, 4, RADIUS_SM, 14, 7))
	t.set_stylebox("tab_hovered", "NotebookTabs", flat_box(DUSK_HIGH, 3, RADIUS_SM, 14, 7))
	t.set_stylebox("tab_unselected", "NotebookTabs", flat_box(DUSK_CONTAINER, 3, RADIUS_SM, 14, 7))
	t.set_color("font_selected_color", "NotebookTabs", ESPRESSO_INK)
	t.set_color("font_unselected_color", "NotebookTabs", DUSK_TEXT)
	t.set_color("font_hovered_color", "NotebookTabs", DUSK_TEXT)
	t.set_font("font", "NotebookTabs", display_font())

	t.set_type_variation("NotebookSection", "Label")
	t.set_font("font", "NotebookSection", display_font())
	t.set_color("font_color", "NotebookSection", NILE_DARK)
	t.set_font_size("font_size", "NotebookSection", 16)

static func _apply_work_surfaces(t: Theme) -> void:
	for kind in ["InventoryBag", "ShopBoard", "CookingBoard", "StorageTray", "ItemSlot", "SelectedItemSlot", "ItemDetail", "StationTray", "RecipePaper", "OrderSlip"]:
		t.set_type_variation(kind, "PanelContainer")
	t.set_stylebox("panel", "InventoryBag", flat_box(DUSK_LOW, 4, RADIUS_LG, 14, 10))
	t.set_stylebox("panel", "ShopBoard", flat_box(DUSK_LOW, 4, RADIUS_LG, 14, 10))
	t.set_stylebox("panel", "CookingBoard", flat_box(DUSK_LOW, 4, RADIUS_LG, 12, 10))
	t.set_stylebox("panel", "StorageTray", flat_box(DUSK_CONTAINER, 4, RADIUS_DEFAULT, 10, 8))
	t.set_stylebox("panel", "ItemSlot", flat_box(DUSK_SURFACE, 3, RADIUS_SM, 5, 5))
	t.set_stylebox("panel", "SelectedItemSlot", flat_box(DUSK_HIGH, 4, RADIUS_SM, 5, 5, AMBER, 2))
	t.set_stylebox("panel", "ItemDetail", flat_box(PAPYRUS, 4, RADIUS_MD, 12, 10))
	t.set_stylebox("panel", "RecipePaper", flat_box(PAPYRUS, 4, RADIUS_DEFAULT, 12, 10))
	t.set_stylebox("panel", "StationTray", flat_box(DUSK_CONTAINER, 4, RADIUS_DEFAULT, 10, 8))
	t.set_stylebox("panel", "OrderSlip", flat_box(PAPYRUS, 4, RADIUS_SM, 10, 8))

	t.set_type_variation("ShopHeading", "Label")
	t.set_font("font", "ShopHeading", display_font())
	t.set_font_size("font_size", "ShopHeading", 16)
	t.set_color("font_color", "ShopHeading", NILE_DARK)
	t.set_type_variation("PriceTag", "Label")
	t.set_font("font", "PriceTag", mono_font())
	t.set_font_size("font_size", "PriceTag", 13)
	t.set_color("font_color", "PriceTag", Color("#624900"))

static func _apply_daily_surfaces(t: Theme) -> void:
	for kind in ["JourneyTicket", "ArrangementDock", "ReceiptSheet", "SupplierLedger", "MenuBoard", "SleepCard", "VisitorNote", "SettingsPage"]:
		t.set_type_variation(kind, "PanelContainer")
	t.set_stylebox("panel", "JourneyTicket", flat_box(PAPYRUS, 4, RADIUS_MD, 16, 12))
	t.set_stylebox("panel", "ArrangementDock", flat_box(DUSK_LOW, 4, RADIUS_MD, 12, 8))
	t.set_stylebox("panel", "ReceiptSheet", flat_box(PAPYRUS, 4, RADIUS_MD, 16, 14))
	t.set_stylebox("panel", "SupplierLedger", flat_box(PAPYRUS, 4, RADIUS_LG, 16, 12))
	t.set_stylebox("panel", "MenuBoard", flat_box(DUSK_LOW, 4, RADIUS_LG, 16, 12))
	t.set_stylebox("panel", "SleepCard", flat_box(DUSK_LOW, 4, RADIUS_LG, 14, 12))
	t.set_stylebox("panel", "VisitorNote", flat_box(PAPYRUS, 4, RADIUS_MD, 14, 12))
	t.set_stylebox("panel", "SettingsPage", flat_box(PAPYRUS, 4, RADIUS_MD, 14, 12))

	_bind_badge_variation(t, "Notice", "Label", DUSK_SURFACE, DUSK_TEXT, RADIUS_DEFAULT, 4, 12, 7, body_font(), 14)

static func _apply_review_surfaces(t: Theme) -> void:
	for entry in [["SectionOlive", DUSK_LOW], ["SectionNile", NILE], ["SectionClay", TERRACOTTA]]:
		var kind: String = entry[0]
		t.set_type_variation(kind, "PanelContainer")
		t.set_stylebox("panel", kind, flat_box(entry[1], 4, RADIUS_DEFAULT, 12, 8))
	t.set_type_variation("NotebookBook", "TabContainer")
	t.set_stylebox("panel", "NotebookBook", flat_box(PAPYRUS, 4, RADIUS_MD, 14, 12))
	t.set_stylebox("tab_selected", "NotebookBook", flat_box(AMBER, 4, RADIUS_SM, 14, 7))
	t.set_stylebox("tab_hovered", "NotebookBook", flat_box(DUSK_HIGH, 3, RADIUS_SM, 14, 7))
	t.set_stylebox("tab_unselected", "NotebookBook", flat_box(DUSK_CONTAINER, 3, RADIUS_SM, 14, 7))
	t.set_color("font_selected_color", "NotebookBook", ESPRESSO_INK)
	t.set_color("font_unselected_color", "NotebookBook", DUSK_TEXT)
	t.set_color("font_hovered_color", "NotebookBook", DUSK_TEXT)
	t.set_font("font", "NotebookBook", display_font())

static func _apply_reading_workbench(t: Theme) -> void:
	t.set_type_variation("StationStatus", "PanelContainer")
	t.set_stylebox("panel", "StationStatus", flat_box(DUSK_CONTAINER, 3, RADIUS_SM, 10, 6))
	t.set_type_variation("NotebookBookmark", "PanelContainer")
	t.set_stylebox("panel", "NotebookBookmark", flat_box(DUSK_CONTAINER, 4, RADIUS_DEFAULT, 10, 8))
	t.set_type_variation("NotebookPassage", "Label")
	t.set_stylebox("normal", "NotebookPassage", flat_box(PAPYRUS_LOW, 2, RADIUS_SM, 12, 8))
	t.set_color("font_color", "NotebookPassage", INK)

	_bind_badge_variation(t, "RecipeStepDone", "Label", MINT, ON_MINT, RADIUS_SM, 3, 8, 4, display_font(), 13)
	_bind_badge_variation(t, "RecipeStepNow", "Label", AMBER, ESPRESSO_INK, RADIUS_SM, 3, 8, 4, display_font(), 13)
	_bind_badge_variation(t, "RecipeStepLater", "Label", PAPYRUS_HIGH, MUTED, RADIUS_SM, 2, 8, 4, display_font(), 13)
	_bind_badge_variation(t, "ContactMonogram", "Label", NILE, Color.WHITE, RADIUS_DEFAULT, 4, 10, 6, display_font(), 20)

	t.set_type_variation("CookingProgress", "ProgressBar")
	t.set_stylebox("background", "CookingProgress", flat_box(DUSK_SURFACE, 2, RADIUS_PILL, 0, 0, ESPRESSO_INK, 2))
	t.set_stylebox("fill", "CookingProgress", flat_box(AMBER, 0, RADIUS_PILL, 0, 0, Color.TRANSPARENT, 0))
	t.set_type_variation("ContactProgress", "ProgressBar")
	t.set_stylebox("background", "ContactProgress", flat_box(PAPYRUS_HIGH, 2, RADIUS_PILL, 0, 0, ESPRESSO_INK, 2))
	t.set_stylebox("fill", "ContactProgress", flat_box(MINT, 0, RADIUS_PILL, 0, 0, Color.TRANSPARENT, 0))

static func _apply_stitch_helpers(t: Theme) -> void:
	# New Stitch semantic badges & headers for Wave 2 screens
	_bind_badge_variation(t, "AmberBadge", "Label", AMBER, ESPRESSO_INK, RADIUS_PILL, 3, 10, 4, display_font(), 13)
	_bind_badge_variation(t, "MintBadge", "Label", MINT, ON_MINT, RADIUS_PILL, 3, 10, 4, display_font(), 13)
	_bind_badge_variation(t, "TerracottaBadge", "Label", TERRACOTTA, ON_TERRACOTTA, RADIUS_PILL, 3, 10, 4, display_font(), 13)
	_bind_badge_variation(t, "SkewedTag", "PanelContainer", AMBER, ESPRESSO_INK, RADIUS_SM, 3, 10, 4, display_font(), 13)
	_bind_badge_variation(t, "NameplateRibbon", "PanelContainer", PAPYRUS, ESPRESSO_INK, RADIUS_SM, 4, 12, 5, display_font(), 14)
	_bind_badge_variation(t, "WalletPill", "PanelContainer", DUSK_SURFACE, DUSK_TEXT, RADIUS_PILL, 4, 12, 5, mono_font(), 14)

	t.set_type_variation("NileHeaderBand", "PanelContainer")
	var band := flat_box(NILE, 2, 0, 12, 7, ESPRESSO_INK, 2)
	band.corner_radius_top_left = RADIUS_SM
	band.corner_radius_top_right = RADIUS_SM
	band.border_width_left = 0
	band.border_width_right = 0
	band.border_width_top = 0
	band.border_width_bottom = 2
	t.set_stylebox("panel", "NileHeaderBand", band)
	t.set_stylebox("normal", "NileHeaderBand", band)
	t.set_color("font_color", "NileHeaderBand", Color.WHITE)
	t.set_font("font", "NileHeaderBand", display_font())

	# Reusable Dusk & Papyrus container/text helpers for Wave 2
	for pair in [
		["DuskPanel", DUSK_SURFACE, RADIUS_LG, 14, 10],
		["DuskBar", DUSK_LOW, RADIUS_MD, 12, 8],
		["DuskCard", DUSK_CONTAINER, RADIUS_DEFAULT, 12, 10],
		["DuskInset", DUSK_HIGH, RADIUS_SM, 10, 8],
		["PapyrusSheet", PAPYRUS, RADIUS_LG, 14, 12],
		["PapyrusCard", PAPYRUS_LOW, RADIUS_DEFAULT, 12, 10],
		["PapyrusInset", PAPYRUS_CONTAINER, RADIUS_SM, 10, 8],
	]:
		var kind: String = pair[0]
		t.set_type_variation(kind, "PanelContainer")
		t.set_stylebox("panel", kind, flat_box(pair[1], 4, int(pair[2]), int(pair[3]), int(pair[4])))

	for lbl in [
		["DuskHeading", display_font(), DUSK_TEXT, 18],
		["DuskLabel", body_font(), DUSK_TEXT, 14],
		["DuskMuted", body_font(), DUSK_MUTED, 12],
		["MonoLabel", mono_font(), INK, 14],
		["DuskMonoLabel", mono_font(), DUSK_TEXT, 14],
	]:
		var kind: String = lbl[0]
		t.set_type_variation(kind, "Label")
		t.set_font("font", kind, lbl[1])
		t.set_color("font_color", kind, lbl[2])
		t.set_font_size("font_size", kind, int(lbl[3]))

# ---------------------------------------------------------------------------
# Responsive Density Profiles (regular / compact / tight)
# ---------------------------------------------------------------------------
const COMPACT_WIDTH := 740.0
const COMPACT_HEIGHT := 580.0
const SHORT_LANDSCAPE_HEIGHT := 480.0
const COMPACT_HUD_CLEARANCE := 86.0

static func compact_for(extent: Vector2) -> bool:
	return extent.x < COMPACT_WIDTH or extent.y < COMPACT_HEIGHT

static func short_landscape_for(extent: Vector2) -> bool:
	return extent.x > extent.y and extent.y < SHORT_LANDSCAPE_HEIGHT

static func density_name(extent: Vector2) -> String:
	if short_landscape_for(extent):
		return "tight"
	return "compact" if compact_for(extent) else "regular"

static func for_viewport(extent: Vector2) -> Theme:
	if short_landscape_for(extent):
		return make_tight()
	return make_compact() if compact_for(extent) else make()

static func for_gameplay(extent: Vector2) -> Theme:
	return make_tight() if short_landscape_for(extent) else make_compact()

static func make_compact() -> Theme:
	if _compact_theme != null:
		return _compact_theme
	var t := make().duplicate() as Theme
	t.default_font_size = 13
	for entry in [["Heading", 16], ["DuskHeading", 16], ["NotebookSection", 15], ["ShopHeading", 15], ["Muted", 12], ["DuskMuted", 12], ["DialogueLine", 14], ["SpeakerTag", 14], ["PriceTag", 12]]:
		t.set_font_size("font_size", str(entry[0]), int(entry[1]))
	for kind in ["TabBar", "TabContainer", "NotebookTabs", "NotebookBook"]:
		t.set_font_size("font_size", kind, 13)
		for state in ["tab_selected", "tab_hovered", "tab_unselected", "tab_disabled"]:
			if not t.has_stylebox(state, kind):
				continue
			var tab := t.get_stylebox(state, kind).duplicate() as StyleBox
			for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
				tab.set_content_margin(side, 8 if side == SIDE_LEFT or side == SIDE_RIGHT else 4)
			t.set_stylebox(state, kind, tab)
	for kind in ["Sheet", "PanelContainer", "Card", "Inset", "NotebookCover", "NotebookPage", "PersonPage", "InventoryBag", "StorageTray", "ItemSlot", "SelectedItemSlot", "ItemDetail", "ShopBoard", "CookingBoard", "StationTray", "RecipePaper", "OrderSlip", "NotebookBookmark", "StationStatus", "ArrangementDock", "SectionOlive", "SectionNile", "SectionClay", "ReceiptSheet", "SupplierLedger", "JourneyTicket", "SleepCard", "VisitorNote", "SettingsPage", "MenuBoard", "DuskPanel", "DuskBar", "DuskCard", "PapyrusSheet", "PapyrusCard"]:
		if not t.has_stylebox("panel", kind):
			continue
		var frame := t.get_stylebox("panel", kind).duplicate() as StyleBox
		for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
			var cap := 10.0 if side == SIDE_LEFT or side == SIDE_RIGHT else 6.0
			frame.set_content_margin(side, minf(frame.get_margin(side), cap))
		t.set_stylebox("panel", kind, frame)
	for kind in ["VBoxContainer", "HBoxContainer"]:
		t.set_constant("separation", kind, 6)
	for kind in ["HFlowContainer", "VFlowContainer"]:
		t.set_constant("h_separation", kind, 6)
		t.set_constant("v_separation", kind, 6)
	t.set_stylebox("panel", "CompactDialogueFrame", flat_box(Color(DUSK_CONTAINER.r, DUSK_CONTAINER.g, DUSK_CONTAINER.b, 0.96), 4, RADIUS_MD, 8, 5))
	var speech := t.get_stylebox("normal", "DialogueLine").duplicate() as StyleBox
	speech.set_content_margin(SIDE_LEFT, 10)
	speech.set_content_margin(SIDE_RIGHT, 10)
	speech.set_content_margin(SIDE_TOP, 5)
	speech.set_content_margin(SIDE_BOTTOM, 6)
	t.set_stylebox("normal", "DialogueLine", speech)
	_apply_density_stacks(t, 5, 6, 6)
	_fit_button_margins(t, 10, 5, 6)
	_fit_badge_margins(t, 8)
	_fit_title_margins(t, 12, 8, 10)
	_compact_theme = t
	return _compact_theme

static func _apply_density_stacks(t: Theme, card_gap: int, scroll_gap: int, header_gap: int) -> void:
	for entry in [["ContentStack", "VBoxContainer", card_gap], ["ScrollStack", "VBoxContainer", scroll_gap], ["BannerRow", "HBoxContainer", header_gap]]:
		var kind: String = entry[0]
		t.set_type_variation(kind, str(entry[1]))
		t.set_constant("separation", kind, int(entry[2]))

static func _fit_button_margins(t: Theme, horizontal: int, upper: int, lower: int) -> void:
	for kind in ["Button", "OptionButton", "PrimaryButton", "QuietButton", "DangerButton", "NileButton", "StationTabActive", "StationTabIdle"]:
		for state in ["normal", "hover", "hover_pressed", "pressed", "disabled"]:
			if not t.has_stylebox(state, kind):
				continue
			var style := t.get_stylebox(state, kind).duplicate() as StyleBox
			style.set_content_margin(SIDE_LEFT, horizontal)
			style.set_content_margin(SIDE_RIGHT, horizontal)
			if state == "pressed":
				style.set_content_margin(SIDE_TOP, upper + 2)
				style.set_content_margin(SIDE_BOTTOM, maxi(2, lower - 2))
			else:
				style.set_content_margin(SIDE_TOP, upper)
				style.set_content_margin(SIDE_BOTTOM, lower)
			t.set_stylebox(state, kind, style)
			t.set_stylebox(state + "_mirrored", kind, style)

static func _fit_badge_margins(t: Theme, horizontal: int) -> void:
	var badge := t.get_stylebox("panel", "HudBadge").duplicate() as StyleBox
	badge.set_content_margin(SIDE_LEFT, horizontal)
	badge.set_content_margin(SIDE_RIGHT, horizontal)
	badge.set_content_margin(SIDE_TOP, 4)
	badge.set_content_margin(SIDE_BOTTOM, 5)
	t.set_stylebox("panel", "HudBadge", badge)

static func _fit_title_margins(t: Theme, horizontal: int, upper: int, lower: int) -> void:
	var tray := t.get_stylebox("panel", "TitleTray").duplicate() as StyleBox
	tray.set_content_margin(SIDE_LEFT, horizontal)
	tray.set_content_margin(SIDE_RIGHT, horizontal)
	tray.set_content_margin(SIDE_TOP, upper)
	tray.set_content_margin(SIDE_BOTTOM, lower)
	t.set_stylebox("panel", "TitleTray", tray)

static func make_tight() -> Theme:
	if _tight_theme != null:
		return _tight_theme
	var t := make_compact().duplicate() as Theme
	t.default_font_size = 13
	for entry in [["Heading", 15], ["DuskHeading", 15], ["NotebookSection", 14], ["ShopHeading", 14], ["Muted", 12], ["DuskMuted", 12], ["DialogueLine", 13], ["SpeakerTag", 13], ["PriceTag", 12], ["Button", 13], ["OptionButton", 13]]:
		t.set_font_size("font_size", str(entry[0]), int(entry[1]))
	for kind in ["TabBar", "TabContainer", "NotebookTabs", "NotebookBook"]:
		t.set_font_size("font_size", kind, 12)
	for kind in ["VBoxContainer", "HBoxContainer"]:
		t.set_constant("separation", kind, 4)
	for kind in ["HFlowContainer", "VFlowContainer", "GridContainer"]:
		t.set_constant("h_separation", kind, 4)
		t.set_constant("v_separation", kind, 4)
	_apply_density_stacks(t, 4, 4, 4)
	_fit_button_margins(t, 8, 4, 5)
	_fit_badge_margins(t, 7)
	_fit_title_margins(t, 10, 6, 8)
	for kind in ["Sheet", "PanelContainer", "Card", "Inset", "NotebookCover", "NotebookPage", "PersonPage", "InventoryBag", "StorageTray", "ItemSlot", "SelectedItemSlot", "ItemDetail", "ShopBoard", "CookingBoard", "StationTray", "RecipePaper", "OrderSlip", "NotebookBookmark", "StationStatus", "ArrangementDock", "SectionOlive", "SectionNile", "SectionClay", "ReceiptSheet", "SupplierLedger", "JourneyTicket", "SleepCard", "VisitorNote", "SettingsPage", "MenuBoard", "CompactDialogueFrame", "TabContainer", "NotebookBook", "DuskPanel", "DuskBar", "DuskCard", "PapyrusSheet", "PapyrusCard"]:
		if not t.has_stylebox("panel", kind):
			continue
		var frame := t.get_stylebox("panel", kind).duplicate() as StyleBox
		for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
			var cap := 7.0 if side == SIDE_LEFT or side == SIDE_RIGHT else 4.0
			frame.set_content_margin(side, minf(frame.get_margin(side), cap))
		t.set_stylebox("panel", kind, frame)
	var speech := t.get_stylebox("normal", "DialogueLine").duplicate() as StyleBox
	speech.set_content_margin(SIDE_LEFT, 10)
	speech.set_content_margin(SIDE_RIGHT, 10)
	speech.set_content_margin(SIDE_TOP, 4)
	speech.set_content_margin(SIDE_BOTTOM, 6)
	t.set_stylebox("normal", "DialogueLine", speech)
	var speaker := t.get_stylebox("normal", "SpeakerTag").duplicate() as StyleBox
	speaker.set_content_margin(SIDE_LEFT, 8)
	speaker.set_content_margin(SIDE_RIGHT, 8)
	speaker.set_content_margin(SIDE_TOP, 3)
	speaker.set_content_margin(SIDE_BOTTOM, 5)
	t.set_stylebox("normal", "SpeakerTag", speaker)
	_tight_theme = t
	return _tight_theme
