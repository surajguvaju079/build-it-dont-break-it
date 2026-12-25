class_name ConstructionInput
extends Node2D
signal hint(text: String)
signal preview_changed(cost: int, length: float, reason: String)
signal placement_finished(success: bool, location: Vector2)
var model: BridgeModel
var selected_material: BridgeMaterial
var enabled: bool = true
var delete_mode: bool = false
var selected_beam: int = -1
var pending: bool = false
var start: Vector2
var cursor: Vector2
var press_position: Vector2
var dragging: bool = false
var preview_reason: String = ""
var preview_cost: int = 0
var pointer_down: bool = false
var touch_active: bool = false

func _input(event: InputEvent) -> void:
	# Keep ownership of a gesture that began in the world, even over a GUI panel.
	if not enabled or not pointer_down:
		return
	var captured: bool = event is InputEventMouseMotion and event.device != -1
	captured = captured or (event is InputEventMouseButton and event.device != -1 and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed)
	captured = captured or (event is InputEventScreenDrag and event.index == 0)
	captured = captured or (event is InputEventScreenTouch and event.index == 0 and not event.pressed)
	if captured:
		_unhandled_input(event)
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventScreenTouch:
		if event.index != 0:
			return
		touch_active = true
		if event.canceled:
			cancel()
			return
		var pointer := InputEventMouseButton.new()
		pointer.position = event.position
		pointer.button_index = MOUSE_BUTTON_LEFT
		pointer.pressed = event.pressed
		_handle_button(pointer)
		return
	if event is InputEventScreenDrag:
		if event.index == 0:
			_handle_motion(event.position, true)
		return
	# UI receives mouse emulation; construction handles native primary touch once.
	if event is InputEventMouse and event.device == -1:
		return
	if event is InputEventMouseMotion:
		_handle_motion(event.position, (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0)
	if event is InputEventMouseButton:
		touch_active = false
		_handle_button(event)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				cancel()
			KEY_DELETE, KEY_BACKSPACE:
				model.remove_beam(selected_beam)
				cancel()
			KEY_Z:
				model.remove_beam(model.beams.size() - 1)
				cancel()

func _handle_motion(viewport_position: Vector2, pressed: bool) -> void:
	var world: Vector2 = get_canvas_transform().affine_inverse() * viewport_position
	cursor = model.snap(world)
	var scale_value: float = maxf(0.1, get_viewport().get_stretch_transform().get_scale().x)
	if pointer_down and pressed and press_position.distance_to(world) * scale_value > 10.0:
		dragging = true
	_refresh_preview()

func _handle_button(event: InputEventMouseButton) -> void:
	var location: Vector2 = get_canvas_transform().affine_inverse() * event.position
	if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		cancel()
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		press_position = location
		dragging = false
		pointer_down = true
		if delete_mode:
			model.remove_beam(model.nearest_beam(location, 24.0 if touch_active else 18.0))
			pointer_down = false
			return
		if not model.in_area(model.snap(location)):
			cancel()
			return
		if not pending:
			selected_beam = model.nearest_beam(location, 12.0)
			start = model.snap(location)
			cursor = start
			pending = true
			_refresh_preview()
			hint.emit("Choose the other endpoint. Green = valid; red = cannot place.")
		else:
			_finish(location)
	else:
		pointer_down = false
		if dragging and pending:
			_finish(location)
	queue_redraw()

func _refresh_preview() -> void:
	if pending:
		preview_reason = model.placement_error(start, cursor, selected_material)
		preview_cost = selected_material.price(start.distance_to(cursor))
		preview_changed.emit(preview_cost, start.distance_to(cursor), preview_reason)
	queue_redraw()

func _finish(location: Vector2) -> void:
	cursor = model.snap(location)
	if model.add_beam(start, cursor, selected_material):
		placement_finished.emit(true, cursor)
		cancel()
		hint.emit("Beam placed. Join endpoints and add triangles for strength.")
	else:
		# Retain the starting joint after a rejected placement; simply choose another end.
		pointer_down = false
		dragging = false
		placement_finished.emit(false, cursor)
		_refresh_preview()

func cancel() -> void:
	pending = false
	pointer_down = false
	dragging = false
	selected_beam = -1
	preview_reason = ""
	preview_cost = 0
	preview_changed.emit(0, 0.0, "")
	queue_redraw()

func _draw() -> void:
	if not enabled or model == null:
		return
	if selected_beam >= 0 and selected_beam < model.beams.size():
		var beam: BridgeBeam = model.beams[selected_beam]
		draw_line(model.points[beam.a].rest, model.points[beam.b].rest, Color(1, 0.9, 0.45, 0.65), 18, true)
	if pending:
		var valid: bool = preview_reason.is_empty()
		var color := Color("60e5ac") if valid else Color("ff705c")
		draw_line(start, cursor, Color(0.08, 0.22, 0.28, 0.7), 11, true)
		draw_dashed_line(start, cursor, color, 5, 10, true)
		draw_arc(start, 16, 0, TAU, 32, Color("ffdc83"), 3, true)
		draw_circle(cursor, 8, color)
		if not valid:
			draw_line(cursor - Vector2(4, 4), cursor + Vector2(4, 4), Color.WHITE, 2, true)
			draw_line(cursor + Vector2(-4, 4), cursor + Vector2(4, -4), Color.WHITE, 2, true)
		draw_arc(cursor, 23, 0, TAU, 40, color, 2, true)
		var bubble: Vector2 = Vector2(clampf(cursor.x - 90, 385, 700), clampf(cursor.y - 68, 195, 475))
		draw_style_box(_bubble_style(), Rect2(bubble, Vector2(180, 34)))
		var text: String = "$%d  ·  %d / %d px" % [preview_cost, roundi(start.distance_to(cursor)), roundi(selected_material.max_length)]
		draw_string(ThemeDB.fallback_font, bubble + Vector2(10, 23), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, color)

func _bubble_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("234955")
	style.set_corner_radius_all(8)
	return style
