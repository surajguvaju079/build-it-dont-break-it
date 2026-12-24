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
var vehicle_loads: Array[Dictionary] = []

func _ready() -> void:
	process_physics_priority = -10

func rebuild() -> void:
	for road: AnimatableBody2D in roads:
		road.collision_layer = 0
		road.queue_free()
	roads.clear()
	road_shapes.clear()
	for point: BridgePoint in model.points:
		point.mass = 1.0
	for i: int in model.beams.size():
		var beam: BridgeBeam = model.beams[i]
		model.points[beam.a].mass += beam.rest_length * beam.material.density * 0.5
		model.points[beam.b].mass += beam.rest_length * beam.material.density * 0.5
		var body := AnimatableBody2D.new()
		body.sync_to_physics = false
		body.collision_layer = 0
		body.collision_mask = 0
		body.set_meta("beam_index", i)
		var collision := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		collision.shape = shape
		body.add_child(collision)
		add_child(body)
		roads.append(body)
		road_shapes.append(shape)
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
			# Alternate direction to avoid a persistent left/right solver bias.
			for k: int in model.beams.size():
				var index: int = k if iteration % 2 == 0 else model.beams.size() - 1 - k
				_constrain(model.beams[index], step)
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
	var a: BridgePoint = model.points[beam.a]
	var b: BridgePoint = model.points[beam.b]
	var difference: Vector2 = b.position - a.position
	var length: float = difference.length()
	if length < 0.001:
		return
	var error: float = length - beam.rest_length
	if beam.material.tension_only and error <= 0.0:
		return
	var inverse_sum: float = a.inverse_mass() + b.inverse_mass()
	if inverse_sum == 0.0:
		return
	var correction: float = error * beam.material.stiffness / inverse_sum
	var force: float = absf(correction) / (step * step)
	if force > beam.peak_force:
		beam.peak_force = force
		beam.compression = error < 0.0
	beam.peak_strain = maxf(beam.peak_strain, absf(error) / beam.rest_length)
	var offset: Vector2 = difference / length * correction
	a.position += offset * a.inverse_mass()
	b.position -= offset * b.inverse_mass()

func _update_failure(delta: float) -> void:
	for i: int in model.beams.size():
		var beam: BridgeBeam = model.beams[i]
		if beam.broken:
			continue
		var strength: float = beam.material.compression_strength if beam.compression else beam.material.tensile_strength
		# Longer spans lose capacity, especially in compression (buckling proxy).
		var length_factor: float = pow(120.0 / maxf(80.0, beam.rest_length), 1.5 if beam.compression else 0.6)
		var ratio: float = beam.peak_force / maxf(1.0, strength * length_factor)
		ratio = maxf(ratio, beam.peak_strain / beam.material.failure_strain)
		beam.stress = lerpf(beam.stress, ratio, 1.0 - exp(-delta * 12.0))
		if beam.stress > 1.0:
			beam.fatigue += delta * minf(4.0, beam.stress)
		else:
			beam.fatigue = maxf(0.0, beam.fatigue - delta * 0.5)
		if beam.fatigue >= beam.material.failure_delay:
			beam.broken = true
			beam_broken.emit(i)

func _update_roads() -> void:
	for i: int in roads.size():
		var beam: BridgeBeam = model.beams[i]
		var a: Vector2 = model.points[beam.a].position
		var b: Vector2 = model.points[beam.b].position
		var rest_a: Vector2 = model.points[beam.a].rest
		var rest_b: Vector2 = model.points[beam.b].rest
		# Only members placed along the road deck become drivable surfaces.
		var deck: bool = absf(rest_a.y - model.level.road_height) < 1.0 and absf(rest_b.y - model.level.road_height) < 1.0
		roads[i].collision_layer = 1 if active and deck and beam.material.driveable and not beam.broken else 0
		roads[i].position = (a + b) * 0.5 + Vector2(0, 5)
		roads[i].rotation = (b - a).angle()
		road_shapes[i].size = Vector2(maxf(a.distance_to(b), 1.0), 10)
