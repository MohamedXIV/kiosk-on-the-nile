class_name SpatialCaptions
extends Control
## World-space Warm Papyrus speech slips with #201B0C ink outline and 150ms pop-in,
## plus floating OrderBadge slips with collision avoidance.

var _labels: Dictionary = {}
var _orders: Dictionary = {}
var top_inset: float = 12.0


func _make_caption_slip() -> PanelContainer:
	var slip := PanelContainer.new()
	slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slip.add_theme_stylebox_override("panel", CozyTheme.flat_box(CozyTheme.PAPYRUS, 3, CozyTheme.RADIUS_DEFAULT, 12, 7, CozyTheme.ESPRESSO_INK, 2))
	var label := UiText.label()
	label.name = "CaptionLabel"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_meta("centered", true)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 220
	label.add_theme_font_override("font", CozyTheme.body_font())
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", CozyTheme.ESPRESSO_INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slip.add_child(label)
	return slip


func _pop_in(node: Control) -> void:
	if UiJuice.is_reduced_motion() or not is_inside_tree():
		node.modulate.a = 1.0
		node.scale = Vector2.ONE
		return
	var sz := node.get_combined_minimum_size()
	node.pivot_offset = sz * 0.5
	node.scale = Vector2(0.90, 0.90)
	node.modulate.a = 0.0
	var tw := node.create_tween()
	tw.set_parallel(true)
	tw.tween_property(node, "modulate:a", 1.0, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func present(session: GameSession, room: LocationView, camera: Camera2D, projector: Callable = Callable()) -> void:
	_present_orders(session, room, camera, projector)
	var active: Dictionary = {}
	var caption_boxes: Array[Rect2] = []
	var focused := session.narrative.focused_session()
	if session.location_id == &"kiosk":
		for conversation: ConversationSession in session.narrative.sessions.values():
			if conversation == focused and not session.narrative.choices(conversation).is_empty():
				continue
			if conversation.finished or conversation.elapsed >= conversation.current.duration or conversation.current.text.is_empty():
				continue
			for visit_id in conversation.participants:
				var visit: VisitState = session.visitors.visits.get(visit_id)
				if visit == null or visit.character_id != conversation.current.speaker_id:
					continue
				if visit.pose.ground.distance_to(session.player_ground) > float(session.config.section("social").hearing_radius):
					continue
				var id := str(conversation.id)
				active[id] = true
				var created := false
				if not _labels.has(id):
					var slip := _make_caption_slip()
					add_child(slip)
					_labels[id] = slip
					created = true
				var slip: PanelContainer = _labels[id]
				var label := slip.get_node("CaptionLabel") as Label
				var next_text := LocalizedNarrative.line(conversation.current)
				if label.text != next_text:
					label.text = next_text
					slip.reset_size()
				slip.size.x = clampf(slip.get_combined_minimum_size().x, 140.0, 290.0)
				if created:
					_pop_in(slip)
				var screen: Vector2
				if projector.is_valid():
					screen = projector.call(session.visitors.caption_ground(visit), 2.05)
				else:
					var canvas := room.global_position + room.mapping.to_canvas(session.visitors.caption_ground(visit)) - Vector2(0, 113)
					screen = camera.get_canvas_transform() * canvas
				var ceiling := screen.y
				for key in _orders:
					if str(key).begins_with(str(visit_id) + ":"):
						ceiling = minf(ceiling, _orders[key].position.y - 8.0)
				var vp_size := get_viewport_rect().size
				slip.position = Vector2(
					clampf(screen.x - slip.size.x * 0.5, 8.0, maxf(8.0, vp_size.x - slip.size.x - 8.0)),
					clampf(ceiling - slip.size.y, top_inset, maxf(top_inset, vp_size.y - 180.0))
				)
				var obstacles := caption_boxes.duplicate()
				for badge in _orders.values():
					obstacles.append(Rect2(badge.position, badge.size))
				for attempt in range(8):
					var moved := false
					for box in obstacles:
						if Rect2(slip.position, slip.size).grow(3).intersects(box):
							var next_y := maxf(top_inset, box.position.y - slip.size.y - 8.0)
							if next_y == slip.position.y:
								slip.position.x = clampf(box.end.x + 8.0, 8.0, maxf(8.0, vp_size.x - slip.size.x - 8.0))
							else:
								slip.position.y = next_y
							moved = true
							break
					if not moved:
						break
				caption_boxes.append(Rect2(slip.position, slip.size))
	for id in _labels.keys():
		if not active.has(id):
			_labels[id].queue_free()
			_labels.erase(id)


func _present_orders(session: GameSession, room: LocationView, camera: Camera2D, projector: Callable = Callable()) -> void:
	var active: Dictionary = {}
	var occupied: Array[Rect2] = []
	if session.location_id == &"kiosk":
		for visit: VisitState in session.visitors.visits.values():
			var order := session.service.pending_for(visit.id)
			if order == null or not session.visitors.is_available(visit.id) or visit.pose.ground.distance_to(session.player_ground) > float(session.config.section("social").hearing_radius):
				continue
			var key := str(visit.id) + ":" + str(order.id)
			active[key] = true
			if not _orders.has(key):
				var badge := OrderBadge.new()
				badge.configure(UiText.new(session.config.section("ui")), session.foods.definition(order.food_id))
				add_child(badge)
				_orders[key] = badge
			var badge: OrderBadge = _orders[key]
			badge.present(session, order.food_id)
			badge.reset_size()
			var screen: Vector2
			if projector.is_valid():
				screen = projector.call(session.visitors.caption_ground(visit), 1.65)
			else:
				var canvas := room.global_position + room.mapping.to_canvas(session.visitors.caption_ground(visit)) - Vector2(0, 57)
				screen = camera.get_canvas_transform() * canvas
			var vp_size := get_viewport_rect().size
			badge.position = Vector2(
				clampf(screen.x - badge.size.x * 0.5, 8.0, maxf(8.0, vp_size.x - badge.size.x - 8.0)),
				clampf(screen.y - badge.size.y, top_inset, maxf(top_inset, vp_size.y - badge.size.y - 145.0))
			)
			for attempt in range(8):
				var overlap := false
				for box in occupied:
					if Rect2(badge.position, badge.size).grow(3).intersects(box):
						badge.position.y = maxf(top_inset, box.position.y - badge.size.y - 7.0)
						overlap = true
						break
				if not overlap:
					break
			occupied.append(Rect2(badge.position, badge.size))
	for key in _orders.keys():
		if not active.has(key):
			_orders[key].queue_free()
			_orders.erase(key)
