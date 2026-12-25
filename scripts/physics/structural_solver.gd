class_name StructuralSolver
extends Node2D
## Bounded Verlet/PBD network; road collision bodies are kinematic followers.
## Solver order: external loads -> integrate -> axial constraints -> fatigue -> road.
signal beam_broken(index: int)
@export var substeps: int = 4
@export var iterations: int = 18
@export var gravity: float = 520.0
@export var damping: float = 0.994
var model: BridgeModel
var active: bool = false
var roads: Array[AnimatableBody2D] = []
var road_shapes: Array[RectangleShape2D] = []
var deck_indices: Array[int] = []
var constraints_forward: Array[BridgeBeam] = []
var constraints_backward: Array[BridgeBeam] = []
var vehicle_loads: Array[Dictionary] = []

func _ready() -> void:
	process_physics_priority = -10

func rebuild() -> void:
	# Reuse indexed bodies on edits. Non-road members never need collision shapes.
	while roads.size() > model.beams.size():
		var removed: AnimatableBody2D = roads.pop_back()
		removed.collision_layer = 0
		removed.queue_free()
		road_shapes.pop_back()
	while roads.size() < model.beams.size():
		var body := AnimatableBody2D.new()
		body.sync_to_physics = false
		body.collision_layer = 0
		body.collision_mask = 0
		add_child(body)
		roads.append(body)
		road_shapes.append(null)
	deck_indices.clear()
	constraints_forward.clear()
	for point: BridgePoint in model.points:
		point.mass = 1.0
	for beam: BridgeBeam in model.beams:
		model.points[beam.a].mass += beam.rest_length * beam.material.density * 0.5
		model.points[beam.b].mass += beam.rest_length * beam.material.density * 0.5
	for i: int in model.beams.size():
		var beam: BridgeBeam = model.beams[i]
		beam.point_a = model.points[beam.a]
		beam.point_b = model.points[beam.b]
		beam.inverse_a = beam.point_a.inverse_mass()
		beam.inverse_b = beam.point_b.inverse_mass()
		beam.inverse_sum = beam.inverse_a + beam.inverse_b
		beam.tension_capacity = beam.material.tensile_strength * pow(120.0 / maxf(80.0, beam.rest_length), 0.6)
		beam.compression_capacity = beam.material.compression_strength * pow(120.0 / maxf(80.0, beam.rest_length), 1.5)
		if beam.inverse_sum > 0.0 and not beam.broken:
			constraints_forward.append(beam)
		roads[i].collision_layer = 0
		roads[i].set_meta("beam_index", i)
		var deck: bool = absf(beam.point_a.rest.y - model.level.road_height) < 1.0 and absf(beam.point_b.rest.y - model.level.road_height) < 1.0
		if not deck or not beam.material.driveable:
			continue
		deck_indices.append(i)
		if road_shapes[i] == null:
			var collision := CollisionShape2D.new()
			var shape := RectangleShape2D.new()
			collision.shape = shape
			roads[i].add_child(collision)
			road_shapes[i] = shape
	constraints_backward.assign(constraints_forward)
	constraints_backward.reverse()
	_update_roads()

func _physics_process(delta: float) -> void:
	if not active:
		return
	var step: float = delta / float(substeps)
	for beam: BridgeBeam in model.beams:
		beam.peak_force = 0.0
		beam.peak_strain = 0.0
	for point: BridgePoint in model.points:
		point.load = Vector2.ZERO
	for contact: Dictionary in vehicle_loads:
		var index: int = contact["beam"]
		if index < 0 or index >= model.beams.size():
			continue
		var beam: BridgeBeam = model.beams[index]
		if beam.broken:
			continue
		var t: float = contact["fraction"]
		var force: float = contact["force"]
		model.points[beam.a].load.y += force * (1.0 - t)
		model.points[beam.b].load.y += force * t
	for substep: int in substeps:
		_integrate(step)
		for iteration: int in iterations:
			# Preserve the original alternating constraint order.
			var members: Array[BridgeBeam] = constraints_forward if iteration % 2 == 0 else constraints_backward
			for member: BridgeBeam in members:
				_constrain(member, step)
	_update_failure(delta)
	_update_roads()

func _integrate(step: float) -> void:
	for point: BridgePoint in model.points:
		if point.fixed:
			continue
		var velocity: Vector2 = (point.position - point.previous) * damping
		# Bounds protect against extreme impulses after large topology changes.
		velocity = velocity.limit_length(850.0 * step)
		point.previous = point.position
		point.position += velocity + (Vector2(0, gravity) + point.load / point.mass) * step * step

func _constrain(beam: BridgeBeam, step: float) -> void:
	if beam.broken:
		return
	var a: BridgePoint = beam.point_a
	var b: BridgePoint = beam.point_b
	var difference: Vector2 = b.position - a.position
	var length: float = difference.length()
	if length < 0.001:
		return
	var error: float = length - beam.rest_length
	if beam.material.tension_only and error <= 0.0:
		return
	var inverse_sum: float = beam.inverse_sum
	if inverse_sum == 0.0:
		return
	var correction: float = error * beam.material.stiffness / inverse_sum
	var force: float = absf(correction) / (step * step)
	if force > beam.peak_force:
		beam.peak_force = force
		beam.compression = error < 0.0
	beam.peak_strain = maxf(beam.peak_strain, absf(error) / beam.rest_length)
	var offset: Vector2 = difference / length * correction
	a.position += offset * beam.inverse_a
	b.position -= offset * beam.inverse_b

func _update_failure(delta: float) -> void:
	var fractured: bool = false
	for i: int in model.beams.size():
		var beam: BridgeBeam = model.beams[i]
		if beam.broken:
			continue
		var capacity: float = beam.compression_capacity if beam.compression else beam.tension_capacity
		var ratio: float = beam.peak_force / maxf(1.0, capacity)
		ratio = maxf(ratio, beam.peak_strain / beam.material.failure_strain)
		beam.stress = lerpf(beam.stress, ratio, 1.0 - exp(-delta * 12.0))
		if beam.stress > 1.0:
			beam.fatigue += delta * minf(4.0, beam.stress)
		else:
			beam.fatigue = maxf(0.0, beam.fatigue - delta * 0.5)
		if beam.fatigue >= beam.material.failure_delay:
			beam.broken = true
			fractured = true
			beam_broken.emit(i)
	if fractured:
		constraints_forward = constraints_forward.filter(func(beam: BridgeBeam) -> bool: return not beam.broken)
		constraints_backward.assign(constraints_forward)
		constraints_backward.reverse()

func _update_roads() -> void:
	for i: int in deck_indices:
		var beam: BridgeBeam = model.beams[i]
		var a: Vector2 = model.points[beam.a].position
		var b: Vector2 = model.points[beam.b].position
		roads[i].collision_layer = 1 if active and not beam.broken else 0
		roads[i].position = (a + b) * 0.5 + Vector2(0, 5)
		roads[i].rotation = (b - a).angle()
		road_shapes[i].size = Vector2(maxf(a.distance_to(b), 1.0), 10)
