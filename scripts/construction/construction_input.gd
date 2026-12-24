class_name ConstructionInput
extends Node2D
signal hint(text: String)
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

func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	# Handle primary touch directly; GUI buttons still receive Godot's mouse emulation.
	# Ignore emulated mouse events here so one touch never places two members.
	if event is InputEventScreenTouch:
		if event.index != 0:
			return
		if event.canceled:
			cancel()
			return
		var pointer := InputEventMouseButton.new()
		pointer.position = event.position
		pointer.button_index = MOUSE_BUTTON_LEFT
		pointer.pressed = event.pressed
		_unhandled_input(pointer)
		return
	if event is InputEventScreenDrag:
		if event.index != 0:
			return
		var motion := InputEventMouseMotion.new()
		motion.position = event.position
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		_unhandled_input(motion)
		return
	if event is InputEventMouse and event.device == -1:
		return
	if event is InputEventMouseMotion:
		var world_position: Vector2 = get_canvas_transform().affine_inverse() * event.position
		cursor = model.snap(world_position)
		if (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0 and press_position.distance_to(world_position) > 18:
			dragging = true
		queue_redraw()
	if event is InputEventMouseButton:
		var location: Vector2 = get_canvas_transform().affine_inverse() * event.position
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			cancel()
			return
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		if event.pressed:
			press_position = location
			dragging = false
			if delete_mode:
				model.remove_beam(model.nearest_beam(location))
				return
			if not model.in_area(model.snap(location)):
				cancel()
				return
			if not pending:
				selected_beam = model.nearest_beam(location, 12.0)
				start = model.snap(location)
				pending = true
			else:
				_finish(location)
		elif dragging and pending:
			_finish(location)
		queue_redraw()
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

func _finish(location: Vector2) -> void:
	if model.add_beam(start, location, selected_material):
		hint.emit("Beam placed. Triangles make stronger bridges!")
	cancel()

func cancel() -> void:
	pending = false
	selected_beam = -1
	queue_redraw()

func _draw() -> void:
	if not enabled or model == null:
		return
	if selected_beam >= 0 and selected_beam < model.beams.size():
		var beam: BridgeBeam = model.beams[selected_beam]
		draw_line(model.points[beam.a].rest, model.points[beam.b].rest, Color(1, 0.9, 0.45, 0.65), 18, true)
	if pending:
		draw_line(start, cursor, Color(1, 1, 1, 0.8), 6, true)
		draw_arc(start, 13, 0, TAU, 32, Color.WHITE, 2, true)
		draw_circle(cursor, 7, selected_material.color)
