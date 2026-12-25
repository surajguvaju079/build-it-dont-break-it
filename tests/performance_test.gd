extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var results: Array[Dictionary] = []
	var failures: int = 0
	for count: int in [15, 60, 120, 240]:
		var model := BridgeModel.new()
		root.add_child(model)
		var level: LevelConfig = load("res://resources/levels/first_crossing.tres").duplicate()
		level.budget = 100000
		model.configure(level)
		var material: BridgeMaterial = load("res://resources/materials/wood.tres").duplicate()
		material.tensile_strength = 1.0e12
		material.compression_strength = 1.0e12
		material.failure_strain = 100.0
		for y: int in range(260, 541, 40):
			for x: int in range(400, 881, 40):
				for offset: Vector2 in [Vector2(40, 0), Vector2(0, 40), Vector2(40, 40)]:
					if model.beams.size() < count and model.in_area(Vector2(x, y) + offset):
						model.add_beam(Vector2(x, y), Vector2(x, y) + offset, material)
		var solver := StructuralSolver.new()
		root.add_child(solver)
		solver.model = model
		solver.rebuild()
		solver.set_physics_process(false)
		solver.active = true
		for i: int in 30:
			solver._physics_process(1.0 / 60.0)
		var samples: Array[int] = []
		var stable: bool = true
		var max_strain: float = 0.0
		for i: int in 180:
			var start: int = Time.get_ticks_usec()
			solver._physics_process(1.0 / 60.0)
			samples.append(Time.get_ticks_usec() - start)
			for point: BridgePoint in model.points:
				stable = stable and point.position.is_finite() and (not point.fixed or point.position == point.rest)
			for member: BridgeBeam in model.beams:
				max_strain = maxf(max_strain, absf(member.point_a.position.distance_to(member.point_b.position) - member.rest_length) / member.rest_length)
		samples.sort()
		var total: float = 0
		for sample: int in samples:
			total += sample
		if not stable or model.beams.size() != count:
			failures += 1
		var colliders: int = solver.deck_indices.size()
		results.append({"members": count, "active_road_colliders": colliders, "mean_ms": total / samples.size() / 1000.0, "p95_ms": samples[int(samples.size() * 0.95)] / 1000.0, "max_observed_strain": max_strain, "finite_and_fixed_anchors": stable})
		print("BENCH members=%d bodies=%d mean_ms=%.3f p95_ms=%.3f" % [model.beams.size(), solver.get_child_count(), total / samples.size() / 1000.0, samples[int(samples.size() * 0.95)] / 1000.0])
		solver.free()
		model.free()
	var file := FileAccess.open("res://data/performance.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"engine": Engine.get_version_info()["string"], "physics_hz": 60, "warmup_steps": 30, "measured_steps": 180, "results": results}, "  "))
	file.close()
	print("PERFORMANCE VALIDATION COMPLETE: %d failure(s). Timing is descriptive, not a hardware-independent assertion." % failures)
	quit(0 if failures == 0 else 1)
