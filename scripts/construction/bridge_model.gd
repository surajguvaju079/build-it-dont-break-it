class_name BridgeModel
extends Node
signal changed
signal budget_changed(remaining: int)
signal rejected(reason: String)
var points: Array[BridgePoint] = []
var beams: Array[BridgeBeam] = []
var level: LevelConfig
var spent: int = 0

func configure(config: LevelConfig) -> void:
	level = config
	clear()

func clear() -> void:
	points.clear()
	beams.clear()
	spent = 0
	for anchor: Vector2 in level.anchors:
		points.append(BridgePoint.new(anchor, true))
	changed.emit()
	budget_changed.emit(level.budget)

func snap(point: Vector2) -> Vector2:
	# Fixed anchors win ties. Existing joints remain easy to reacquire with a finger.
	var closest: Vector2 = (point - level.anchors[0]).snapped(Vector2.ONE * level.grid_size) + level.anchors[0]
	var radius: float = minf(24.0, level.grid_size * 0.6)
	for joint: BridgePoint in points:
		var distance: float = point.distance_to(joint.rest)
		if distance < radius:
			closest = joint.rest
			radius = distance
	return closest

func point_at(point: Vector2) -> int:
	for i: int in points.size():
		if points[i].rest.distance_to(point) < 1.0:
			return i
	return -1

func placement_error(start: Vector2, end: Vector2, material: BridgeMaterial) -> String:
	start = snap(start)
	end = snap(end)
	var distance: float = start.distance_to(end)
	if not in_area(start) or not in_area(end):
		return ("Keep both ends inside the dotted construction area.")
	if distance < level.grid_size * 0.8:
		return ("Choose a different grid point for the other end.")
	if distance > material.max_length + 0.1:
		return ("Too long! %s spans up to %d px." % [material.display_name, material.max_length])
	var a: int = point_at(start)
	var b: int = point_at(end)
	for beam: BridgeBeam in beams:
		if (beam.a == a and beam.b == b) or (beam.a == b and beam.b == a):
			return ("There is already a beam here.")
	var cost: int = material.price(distance)
	if spent + cost > level.budget:
		return ("Budget exceeded. Undo a beam or use a cheaper material.")
	# A point on an existing member must be an actual endpoint, never a ghost joint.
	for p: Vector2 in [start, end]:
		for beam: BridgeBeam in beams:
			var ba: Vector2 = points[beam.a].rest
			var bb: Vector2 = points[beam.b].rest
			if p.distance_to(ba) > 1.0 and p.distance_to(bb) > 1.0 and Geometry2D.get_closest_point_to_segment(p, ba, bb).distance_to(p) < 2.0:
				return ("Connect at beam ends. Undo and split that beam to add a joint.")
	return ""

func add_beam(start: Vector2, end: Vector2, material: BridgeMaterial) -> bool:
	var reason: String = placement_error(start, end, material)
	if not reason.is_empty():
		return _reject(reason)
	start = snap(start)
	end = snap(end)
	var distance: float = start.distance_to(end)
	var a: int = point_at(start)
	var b: int = point_at(end)
	var cost: int = material.price(distance)
	if a < 0:
		a = points.size()
		points.append(BridgePoint.new(start))
	if b < 0:
		b = points.size()
		points.append(BridgePoint.new(end))
	beams.append(BridgeBeam.new(a, b, material, distance))
	spent += cost
	changed.emit()
	budget_changed.emit(level.budget - spent)
	return true

func in_area(point: Vector2) -> bool:
	return level.build_area.grow(1.0).has_point(point)

func remove_beam(index: int) -> void:
	if index < 0 or index >= beams.size():
		return
	spent -= beams[index].cost
	beams.remove_at(index)
	_prune_points()
	changed.emit()
	budget_changed.emit(level.budget - spent)

func _prune_points() -> void:
	for i: int in range(points.size() - 1, -1, -1):
		if points[i].fixed:
			continue
		var used: bool = false
		for beam: BridgeBeam in beams:
			if beam.a == i or beam.b == i:
				used = true
		if used:
			continue
		points.remove_at(i)
		for beam: BridgeBeam in beams:
			if beam.a > i:
				beam.a -= 1
			if beam.b > i:
				beam.b -= 1

func nearest_beam(point: Vector2, radius: float = 18.0) -> int:
	var result: int = -1
	for i: int in beams.size():
		var beam: BridgeBeam = beams[i]
		var distance: float = point.distance_to(Geometry2D.get_closest_point_to_segment(point, points[beam.a].position, points[beam.b].position))
		if distance < radius:
			radius = distance
			result = i
	return result

func restore() -> void:
	for point: BridgePoint in points:
		point.position = point.rest
		point.previous = point.rest
		point.load = Vector2.ZERO
	for beam: BridgeBeam in beams:
		beam.broken = false
		beam.stress = 0.0
		beam.fatigue = 0.0
	changed.emit()

func _reject(reason: String) -> bool:
	rejected.emit(reason)
	return false
