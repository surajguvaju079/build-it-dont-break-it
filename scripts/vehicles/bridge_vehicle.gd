class_name BridgeVehicle
extends CharacterBody2D
signal crossed
signal fell
var level: LevelConfig
var solver: StructuralSolver
var running: bool = false
var elapsed: float = 0.0
var failure_reason: String = ""
var wheel_angle: float = 0.0
var drawing_styles: Dictionary[Color, StyleBoxFlat] = {}
@export var weight_scale: float = 1.0

func reset_vehicle(config: LevelConfig) -> void:
	level = config
	position = config.vehicle_start
	velocity = Vector2.ZERO
	rotation = 0.0
	elapsed = 0.0
	failure_reason = ""
	wheel_angle = 0.0
	running = false
	queue_redraw()

func _physics_process(delta: float) -> void:
	if not running:
		return
	elapsed += delta
	velocity.x = level.vehicle_speed
	velocity.y += 520.0 * delta
	move_and_slide()
	wheel_angle += velocity.x * delta / 13.0
	_transfer_load()
	queue_redraw()
	if position.y > level.fail_y or elapsed > level.time_limit:
		running = false
		failure_reason = "The truck fell. Add triangles or reinforce red beams." if position.y > level.fail_y else "The truck got stuck. Check the road for gaps and steep bends."
		fell.emit()
	elif position.x >= level.goal_x and is_on_floor():
		running = false
		crossed.emit()

func _transfer_load() -> void:
	solver.vehicle_loads.clear()
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	for wheel_x: float in [-23.0, 23.0]:
		var origin: Vector2 = global_position + Vector2(wheel_x, 12)
		var query := PhysicsRayQueryParameters2D.create(origin, origin + Vector2(0, 32), 1, [get_rid()])
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			continue
		var collider: Object = hit["collider"]
		if not collider.has_meta("beam_index"):
			continue
		var index: int = collider.get_meta("beam_index")
		var beam: BridgeBeam = solver.model.beams[index]
		var a: Vector2 = solver.model.points[beam.a].position
		var b: Vector2 = solver.model.points[beam.b].position
		var fraction: float = clampf((hit["position"] - a).dot(b - a) / maxf(1.0, a.distance_squared_to(b)), 0.0, 1.0)
		solver.vehicle_loads.append({"beam": index, "fraction": fraction, "force": level.vehicle_mass * weight_scale * 520.0 * 0.5})

func _draw() -> void:
	# Original vector artwork, resolution independent.
	draw_style_box(_box(Color("1a4054"), 9), Rect2(-42, -23, 84, 45))
	draw_style_box(_box(Color("ffb94f"), 7), Rect2(-39, -26, 45, 41))
	draw_style_box(_box(Color("f07b4a"), 6), Rect2(3, -17, 35, 32))
	draw_style_box(_box(Color("fff1cb"), 4), Rect2(-29, -21, 27, 19))
	draw_rect(Rect2(-25, -17, 19, 11), Color("71c9db"))
	draw_line(Vector2(-9, -17), Vector2(-17, -6), Color("c1f0ec"), 3, true)
	draw_rect(Rect2(8, -12, 24, 4), Color("ffd775"))
	draw_rect(Rect2(33, 1, 6, 7), Color("fff1b1"))
	for x: float in [-23.0, 23.0]:
		draw_circle(Vector2(x, 16), 14, Color("183647"))
		draw_circle(Vector2(x, 16), 8, Color("d6e5df"))
		draw_circle(Vector2(x, 16), 3, Color("557e86"))
		var spoke: Vector2 = Vector2.from_angle(wheel_angle) * 6
		draw_line(Vector2(x, 16) - spoke, Vector2(x, 16) + spoke, Color("557e86"), 2, true)

func _box(color: Color, radius: int) -> StyleBoxFlat:
	if drawing_styles.has(color):
		return drawing_styles[color]
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	drawing_styles[color] = box
	return box
