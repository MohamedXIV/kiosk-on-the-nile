class_name Notebook
extends PanelContainer
signal closed

## Illustrated tactile tea-glass / lantern warmth pips (zero external texture deps).
class WarmthPips extends Control:
	var active_pips: int = 1
	var max_pips: int = 5
	var active_color: Color = CozyTheme.AMBER

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(96, 18)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func configure(pips: int, tint: Color) -> void:
		active_pips = clampi(pips, 0, max_pips)
		active_color = tint
		queue_redraw()

	func _draw() -> void:
		var step := 18.0
		var total_w := float(max_pips - 1) * step + 12.0
		var start_x := (size.x - total_w) if is_layout_rtl() else 0.0
		var cy := size.y * 0.5
		for i in range(max_pips):
			var idx := (max_pips - 1 - i) if is_layout_rtl() else i
			var lit := idx < active_pips
			var cx := start_x + float(i) * step + 6.0
			# Small tea-glass / lantern cup silhouette
			var pts := PackedVector2Array([
				Vector2(cx - 5.0, cy - 6.0),
				Vector2(cx + 5.0, cy - 6.0),
				Vector2(cx + 3.8, cy + 5.5),
				Vector2(cx - 3.8, cy + 5.5),
			])
			var fill := active_color if lit else CozyTheme.PAPYRUS_HIGH
			draw_colored_polygon(pts, fill)
			if lit:
				draw_line(Vector2(cx - 3.2, cy - 2.5), Vector2(cx + 3.2, cy - 2.5), Color(1.0, 0.98, 0.90, 0.55), 1.5)
			var outline := PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]])
			draw_polyline(outline, CozyTheme.ESPRESSO_INK, 1.6, true)

var _session: GameSession
var _text: UiText
var _header_bar: PanelContainer
var _tabs := TabContainer.new()
var _notes := VBoxContainer.new()
var _people := VBoxContainer.new()
var _history := NotebookHistory.new()
var _accounts := NotebookAccounts.new()
var _subtitle := Label.new()
var _journal_revision: int = -1
var _notes_key: String = ""
var _people_key: String = ""
var _previous_tab: int = 0

const TAB_KEYS := ["notebook_notes", "notebook_people", "journal_title", "accounts_title"]

func configure(text: UiText) -> void:
	_text = text
	SheetControls.shell(self, 1120)
	theme = text.make_theme()
	theme_type_variation = "NotebookCover"

	var dots := SheetControls.dusk_dot_grid()
	dots.name = "DuskDotGrid"
	add_child(dots)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	resized.connect(func():
		var compact := CozyTheme.compact_for(get_viewport_rect().size)
		box.add_theme_constant_override("separation", 5 if compact else 10)
	)

	_header_bar = SheetControls.app_header(
		"ui.notebook",
		"",
		func():
			hide()
			closed.emit(),
		true
	)
	var hdr_title := _header_bar.get_meta("title_label") as Label
	if is_instance_valid(hdr_title):
		hdr_title.autowrap_mode = TextServer.AUTOWRAP_OFF
		hdr_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		hdr_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(_header_bar)
	_subtitle = _header_bar.get_meta("subtitle_label") as Label
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_OFF
	_subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_subtitle.visible = true

	_tabs.theme_type_variation = "NotebookBook"
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.get_tab_bar().theme_type_variation = "NotebookTabs"
	_tabs.get_tab_bar().scrolling_enabled = true
	_tabs.get_tab_bar().clip_tabs = true
	box.add_child(_tabs)

	_tabs.add_child(_ruled_scroll(_notes))
	_tabs.add_child(_ruled_scroll(_people))
	var page_size: int = int(text.data.get("notebook_layout", {}).get("history_page_size", 40))
	_history.configure(page_size)
	_tabs.add_child(_history)
	_accounts.configure(page_size)
	_tabs.add_child(_accounts)

	_tabs.tab_changed.connect(_on_tab_changed)
	LocaleService.current.changed.connect(_refresh_language)
	_refresh_language()
	hide()

func _ruled_scroll(box: VBoxContainer) -> PanelContainer:
	var page_wrap := PanelContainer.new()
	page_wrap.add_theme_stylebox_override("panel", CozyTheme.flat_box(Color.TRANSPARENT, 0, 0, 0, 0, Color.TRANSPARENT, 0))
	page_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_wrap.add_child(SheetControls.papyrus_ruled_lines(true))

	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 12)
	scroll.add_child(box)
	page_wrap.add_child(scroll)
	return page_wrap

func _on_tab_changed(index: int) -> void:
	var direction := 1 if index >= _previous_tab else -1
	_previous_tab = index
	Soundscape.play_ui(&"page_turn")
	refresh()
	var current_ctrl := _tabs.get_current_tab_control()
	if current_ctrl != null and visible:
		UiJuice.animate_tab_content(current_ctrl, direction)

func bind_session(session: GameSession) -> void:
	_session = session
	_accounts.bind_session(session)

func open() -> void:
	refresh()
	show()

func refresh() -> void:
	if _session == null:
		return
	_update_header_meta()
	if _journal_revision != _session.journal.revision:
		_history.set_entries(_session.journal.entries())
		_journal_revision = _session.journal.revision
	if _tabs.current_tab == 0:
		_render_notes()
	elif _tabs.current_tab == 1:
		_render_people()
	elif _tabs.current_tab == 3:
		_accounts.refresh()

func _update_header_meta() -> void:
	if not is_instance_valid(_header_bar) or _session == null:
		return
	var date_pill := _header_bar.get_meta("date_pill") as Label
	if is_instance_valid(date_pill) and _session.clock != null:
		var en := LocaleService.current != null and not LocaleService.current.rtl()
		date_pill.text = ("Day %d" % _session.clock.day) if en else ("يوم %d" % _session.clock.day)
		date_pill.visible = true
	var wallet_lbl := _header_bar.get_meta("wallet_label") as Label
	if is_instance_valid(wallet_lbl) and _session.wallet != null:
		var currency := UiText.localized("supply.currency", {}, "EGP" if (LocaleService.current != null and not LocaleService.current.rtl()) else "ج.م")
		wallet_lbl.text = "%s %s" % [NotebookView.money(_session.wallet.balance), currency]

func _refresh_language() -> void:
	if is_instance_valid(_subtitle):
		_subtitle.text = NotebookView.t("subtitle")
	if is_instance_valid(_header_bar):
		var back_btn := _header_bar.get_meta("back_button") as Button
		if is_instance_valid(back_btn):
			var back_label := UiText.localized("ui.back", {}, "رجوع")
			back_btn.text = back_label if SheetControls.is_touch_compact(get_viewport_rect().size) else ("[Esc] " + back_label)
	for i in range(TAB_KEYS.size()):
		_tabs.set_tab_title(i, _text.text(TAB_KEYS[i]))
	_history.refresh_language()
	_accounts.refresh_language()
	_notes_key = ""
	_people_key = ""
	if visible:
		refresh()

func _clear(box: VBoxContainer) -> void:
	for child in box.get_children():
		child.free()

func _label(value: String) -> Label:
	var label := UiText.label(value)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label

func _page(parent: Container, kind: String = "NotebookPage") -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = kind
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	panel.add_child(page)
	return page

func _render_notes() -> void:
	var notes := NotebookView.notes(_session)
	var reputation := NotebookView.reputation(_session)
	var summary := NotebookView.side_summary(_session)
	var key := str(LocaleService.current.revision) + JSON.stringify(notes) + reputation + JSON.stringify(summary)
	if key == _notes_key:
		return
	_notes_key = key
	_clear(_notes)

	var en := LocaleService.current != null and not LocaleService.current.rtl()
	var compact := CozyTheme.compact_for(get_viewport_rect().size)
	var spread := SheetControls.columns(_notes, 760)
	spread.add_theme_constant_override("separation", 8 if compact else 14)

	# Start Column: Nile-Teal Reputation Header + Bordered Note Cards
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 2.0
	left_col.add_theme_constant_override("separation", 8 if compact else 12)
	spread.add_child(left_col)

	var count_badge := ("%d notes" % notes.size()) if en else ("%d ملاحظات" % notes.size())
	left_col.add_child(SheetControls.nile_ledger_band(reputation, count_badge))

	if notes.is_empty():
		var empty_card := _page(left_col, "PapyrusCard")
		var empty_lbl := _label(NotebookView.t("notes_empty"))
		SheetControls.muted(empty_lbl)
		empty_card.add_child(empty_lbl)
	else:
		for note in notes:
			var card_box := _page(left_col, "PapyrusCard")
			var passage := _label(str(note.text))
			passage.theme_type_variation = "NotebookPassage"
			passage.add_theme_font_size_override("font_size", 15 if compact else 16)
			passage.add_theme_constant_override("line_spacing", 2)
			card_box.add_child(passage)

			var chapter := str(note.chapter)
			if chapter != "" and _history.has_chapter(chapter):
				var btn_row := HBoxContainer.new()
				card_box.add_child(btn_row)
				var button := UiText.button(NotebookView.t("source"), func():
					_history.show_chapter(chapter)
					_tabs.current_tab = 2
				)
				button.focus_mode = Control.FOCUS_ALL
				button.theme_type_variation = "QuietButton"
				button.custom_minimum_size = Vector2(132, 48 if compact else 44)
				button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				btn_row.add_child(button)

	# End Column: Dusk Side Bookmark ("ملخص اليوم" — rent & supplier balance)
	var bookmark := PanelContainer.new()
	bookmark.theme_type_variation = "NotebookBookmark"
	bookmark.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bookmark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	bookmark.size_flags_stretch_ratio = 1.0
	bookmark.add_child(SheetControls.dusk_dot_grid())
	spread.add_child(bookmark)

	var bm_col := VBoxContainer.new()
	bm_col.add_theme_constant_override("separation", 8)
	bookmark.add_child(bm_col)

	var bm_head := HBoxContainer.new()
	bm_head.add_theme_constant_override("separation", 6)
	bm_col.add_child(bm_head)
	var bm_title := _label(UiText.localized("notebook.today_summary", {}, "Today's Ledger" if en else "ملخص اليوم"))
	bm_title.theme_type_variation = "DuskHeading"
	bm_title.add_theme_font_size_override("font_size", 15)
	bm_head.add_child(bm_title)

	var status_pill := UiText.label(
		UiText.localized("notebook.status_open", {}, "Open" if en else "الكشك شغال")
		if bool(summary.business_allowed)
		else UiText.localized("notebook.status_suspended", {}, "Suspended" if en else "متوقف مؤقتًا")
	)
	status_pill.theme_type_variation = "MintBadge" if bool(summary.business_allowed) else "TerracottaBadge"
	status_pill.autowrap_mode = TextServer.AUTOWRAP_OFF
	bm_head.add_child(status_pill)

	var currency := UiText.localized("supply.currency", {}, "EGP" if en else "ج.م")
	var rent_text := UiText.localized("notebook.summary_rent_due", {}, "Rent / obligations" if en else "الإيجار والالتزامات")
	var rent_val := NotebookView.money(int(summary.rent_due_minor)) + " " + currency
	if not str(summary.rent_next_date).is_empty():
		rent_val += " · " + str(summary.rent_next_date)
	_bookmark_row(bm_col, rent_text, rent_val)

	var sup_label := UiText.localized("notebook.summary_supplier", {}, "Supplier balance" if en else "رصيد المورد")
	var sup_val := "%s %s" % [NotebookView.money(int(summary.supplier_prepaid_minor)), currency]
	if int(summary.supplier_owed_minor) > 0:
		sup_val += " / -" + NotebookView.money(int(summary.supplier_owed_minor))
	_bookmark_row(bm_col, sup_label, sup_val)

	var jump_accounts := UiText.button(
		UiText.localized("notebook.open_accounts", {}, "View Accounts" if en else "فتح الحسابات"),
		func(): _tabs.current_tab = 3
	)
	SheetControls.primary(jump_accounts)
	jump_accounts.custom_minimum_size = Vector2(0, 48 if compact else 44)
	jump_accounts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bm_col.add_child(jump_accounts)

func _bookmark_row(parent: VBoxContainer, caption: String, value: String) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	parent.add_child(row)
	var cap := _label(caption)
	cap.theme_type_variation = "DuskMuted"
	row.add_child(cap)
	var val := _label(value)
	val.theme_type_variation = "DuskMonoLabel"
	val.add_theme_font_size_override("font_size", 14)
	row.add_child(val)

func _render_people() -> void:
	var people := NotebookView.people(_session)
	var key := str(LocaleService.current.revision) + JSON.stringify(people)
	if key == _people_key:
		return
	_people_key = key
	_clear(_people)

	var en := LocaleService.current != null and not LocaleService.current.rtl()
	var count_badge := ("%d people" % people.size()) if en else ("%d أشخاص" % people.size())
	_people.add_child(SheetControls.nile_ledger_band(NotebookView.t("people_hint"), count_badge))

	if people.is_empty():
		var empty_card := _page(_people, "PapyrusCard")
		var empty_lbl := _label(NotebookView.t("people_empty"))
		SheetControls.muted(empty_lbl)
		empty_card.add_child(empty_lbl)
		return

	var grid := GridContainer.new()
	grid.columns = 2 if size.x >= 780 else 1
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	_people.add_child(grid)
	grid.resized.connect(func(): grid.columns = 2 if _people.size.x >= 740 else 1)

	for person in people:
		var box := _page(grid, "PersonPage")
		var actor_id := str(person.get("actor_id", ""))
		var accent := NotebookView.actor_accent(actor_id)
		var score := float(person.get("score", 0.0))
		var warmth := NotebookView.warmth_tier(score)

		var contact_row := HBoxContainer.new()
		contact_row.add_theme_constant_override("separation", 10)
		box.add_child(contact_row)

		# Portrait-ready medallion (pixel-art PNG -> color-coded ContactMonogram fallback)
		var portrait_tex := NotebookView.portrait_texture(actor_id)
		if portrait_tex != null:
			var frame := PanelContainer.new()
			frame.custom_minimum_size = Vector2(52, 52)
			frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			frame.add_theme_stylebox_override("panel", CozyTheme.flat_box(accent, 3, CozyTheme.RADIUS_DEFAULT, 2, 2))
			var tex_rect := TextureRect.new()
			tex_rect.texture = portrait_tex
			tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tex_rect.custom_minimum_size = Vector2(46, 46)
			tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			frame.add_child(tex_rect)
			contact_row.add_child(frame)
		else:
			var monogram := UiText.label(str(person.name).substr(0, 1))
			monogram.theme_type_variation = "ContactMonogram"
			monogram.add_theme_stylebox_override("normal", CozyTheme.flat_box(accent, 4, CozyTheme.RADIUS_DEFAULT, 10, 6))
			monogram.add_theme_color_override("font_color", CozyTheme.ESPRESSO_INK if accent == CozyTheme.AMBER else Color.WHITE)
			monogram.custom_minimum_size = Vector2(50, 50)
			monogram.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			monogram.set_meta("centered", true)
			contact_row.add_child(monogram)

		var identity := VBoxContainer.new()
		identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		identity.add_theme_constant_override("separation", 3)
		contact_row.add_child(identity)

		var name_row := HBoxContainer.new()
		name_row.add_theme_constant_override("separation", 6)
		identity.add_child(name_row)

		var name_label := _label(str(person.name))
		name_label.theme_type_variation = "NotebookSection"
		name_row.add_child(name_label)

		var warmth_badge := UiText.label(str(warmth.label))
		warmth_badge.theme_type_variation = "AmberBadge" if int(warmth.pips) >= 5 else ("MintBadge" if int(warmth.pips) >= 3 else "SpeakerTag")
		warmth_badge.autowrap_mode = TextServer.AUTOWRAP_OFF
		warmth_badge.add_theme_font_size_override("font_size", 11)
		warmth_badge.size_flags_horizontal = Control.SIZE_SHRINK_END
		warmth_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		name_row.add_child(warmth_badge)

		var stage_lbl := _label(str(person.stage))
		SheetControls.muted(stage_lbl)
		identity.add_child(stage_lbl)

		# Warm Tactile Relationship Meter: Tea-glass/lantern pips + smooth progress bar
		var meter_row := HBoxContainer.new()
		meter_row.add_theme_constant_override("separation", 8)
		box.add_child(meter_row)

		var pips := WarmthPips.new()
		pips.configure(int(warmth.pips), warmth.color as Color)
		meter_row.add_child(pips)

		var bar := ProgressBar.new()
		bar.theme_type_variation = "ContactProgress"
		bar.max_value = 100.0
		bar.value = clampf(score, 0.0, 100.0)
		bar.show_percentage = false
		bar.custom_minimum_size.y = 10
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		meter_row.add_child(bar)

		if bool(person.get("show_romance", false)):
			var romance_label := _label(str(person.get("romance_stage", "")))
			romance_label.set_meta("romance_stage_label", true)
			SheetControls.muted(romance_label)
			box.add_child(romance_label)
			var romance_bar := ProgressBar.new()
			romance_bar.theme_type_variation = "ContactProgress"
			romance_bar.add_theme_stylebox_override("fill", CozyTheme.flat_box(Color("#B65F68"), 0, CozyTheme.RADIUS_PILL, 0, 0, Color.TRANSPARENT, 0))
			romance_bar.max_value = 100.0
			romance_bar.value = clampf(float(person.get("affection", 0.0)), 0.0, 100.0)
			romance_bar.show_percentage = false
			romance_bar.custom_minimum_size.y = 7
			romance_bar.set_meta("romance_progress_bar", true)
			box.add_child(romance_bar)

		if str(person.connection) != "":
			var conn_wrap := PanelContainer.new()
			conn_wrap.theme_type_variation = "PapyrusInset"
			box.add_child(conn_wrap)
			var connection := _label(str(person.connection))
			SheetControls.muted(connection)
			conn_wrap.add_child(connection)
