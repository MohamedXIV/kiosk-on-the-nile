class_name JourneyPanel
extends PanelContainer

var _session: GameSession
var _text: UiText
var _label := SheetControls.label()
var _return: Button
var _heading := SheetControls.label()
var _progress := ProgressBar.new()
var _destination: TextureRect
var _header_band: PanelContainer


func configure(text: UiText, session: GameSession) -> void:
	_text = text
	_session = session
	theme = text.make_theme()
	SheetControls.dialog(self, 520, 260)
	theme_type_variation = "JourneyTicket"

	add_child(SheetControls.papyrus_ruled_lines(false))

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	add_child(box)

	# Nile-Teal Ledger Header Band
	_header_band = SheetControls.nile_ledger_band("")
	box.add_child(_header_band)
	_heading = _header_band.get_meta("title_label") as Label

	var scroll := VBoxContainer.new()
	var viewport := SheetControls.scroll(scroll)
	viewport.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(viewport)

	var card := SheetControls.card(scroll)
	card.get_parent().theme_type_variation = "OrderSlip"

	var art_frame := PanelContainer.new()
	art_frame.theme_type_variation = "DuskCard"
	art_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.add_child(art_frame)
	art_frame.add_child(SheetControls.brass_rivets())

	_destination = DestinationArt.view("", Vector2(104, 76))
	art_frame.add_child(_destination)

	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.set_meta("centered", true)
	card.add_child(_label)

	_progress.theme_type_variation = "CookingProgress"
	_progress.show_percentage = false
	_progress.custom_minimum_size.y = 14
	card.add_child(_progress)

	_return = SheetControls.key_button(text, "journey_return", func(): session.travel.begin_return())
	SheetControls.primary(_return)
	_return.custom_minimum_size = Vector2(0, SheetControls.min_touch_height())
	box.add_child(_return)
	hide()


func present() -> void:
	visible = not _session.locations.is_physical(_session.location_id)
	if not visible:
		return
	var data: Dictionary = _session.travel.journey.data
	var route := _session.travel.route()
	var phase := str(data.get("phase", ""))
	var rtl := LocaleService.current == null or LocaleService.current.rtl()
	_heading.text = OutingText.route(route, str(data.get("route_id", "")))
	var badge := _header_band.get_meta("badge_label") as Label
	if is_instance_valid(badge):
		badge.text = UiText.localized("journey.arrived", {}, "وصلت" if rtl else "Arrived") if phase == "browsing" else UiText.localized("journey.in_transit", {}, "في الطريق" if rtl else "In Transit")
		badge.theme_type_variation = "MintBadge" if phase == "browsing" else "AmberBadge"
		badge.visible = true
	_destination.texture = DestinationArt.texture(str(data.get("route_id", "")))
	_label.text = _text.text(
		"journey_browsing" if phase == "browsing" else "journey_returning" if phase == "returning" else "journey_outbound",
		{"place": OutingText.route(route, str(data.get("route_id", ""))), "minutes": ceili(maxf(0, float(data.get("due_at", 0)) - _session.clock.world_minutes))}
	)
	_progress.visible = phase in ["outbound", "returning"]
	var started := float(data.get("started_at", 0))
	var duration := float(data.get("due_at", 0)) - started
	_progress.value = clampf((_session.clock.world_minutes - started) / duration * 100.0, 0, 100) if duration > 0 else 100.0
	_return.visible = phase == "browsing"
