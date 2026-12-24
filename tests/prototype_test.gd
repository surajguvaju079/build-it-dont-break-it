extends SceneTree
## End-to-end fixed-step tests against the actual scene, solver and Godot collision world.
var game: BridgeGame
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: ", description)
	else:
		push_error("FAIL: " + description)
		failures += 1

func _run() -> void:
	game = load("res://scenes/main/main.tscn").instantiate() as BridgeGame
	root.add_child(game)
	await physics_frame
	await process_frame
	# Drive actual viewport events through the same path as mouse / emulated touch.
	await _click(Vector2(400, 420))
	await _click(Vector2(520, 420))
	check(game.model.beams.size() == 1, "Mouse two-tap input builds a beam")
	game._undo()
	await _drag(Vector2(400, 420), Vector2(520, 420))
	check(game.model.beams.size() == 1, "Mouse drag input builds a beam")
	game._toggle_delete(true)
	await _click(Vector2(460, 420))
	check(game.model.beams.is_empty(), "Erase mode removes the tapped beam")
	game._toggle_delete(false)
	game.model.clear()
	await _touch(Vector2(400, 420))
	await _touch(Vector2(520, 420))
	check(game.model.beams.size() == 1, "Primary touch events build through the construction input path")
	game.model.clear()
	var wood: BridgeMaterial = game.materials[0]
	check(game.state.state == GameStateManager.State.BUILDING, "Starts in building state")
	check(game.model.add_beam(Vector2(400, 420), Vector2(520, 420), wood), "Accepts a snapped wooden deck beam")
	var spent: int = game.model.spent
	check(not game.model.add_beam(Vector2(520, 420), Vector2(400, 420), wood), "Rejects reversed duplicate")
	check(not game.model.add_beam(Vector2(520, 420), Vector2(880, 420), wood), "Rejects overlong span")
	check(not game.model.add_beam(Vector2(440, 420), Vector2(440, 500), wood), "Rejects unconnected endpoint inside existing beam")
	check(game.model.spent == spent, "Rejected placements preserve budget")
	var original_budget: int = game.level.budget
	game.level.budget = spent
	check(not game.model.add_beam(Vector2(520, 420), Vector2(640, 420), wood), "Rejects a valid span that exceeds the budget")
	game.level.budget = original_budget
	game.model.remove_beam(0)
	check(game.model.spent == 0 and game.model.points.size() == 4, "Delete refunds cost and prunes orphan points")
	game.model.clear()
	await _simulate("empty gap", 1.0)
	check(game.state.state == GameStateManager.State.LEVEL_FAILED, "Empty gap fails crossing")
	game.restart()
	check(game.state.state == GameStateManager.State.BUILDING and not game.solver.active, "Restart returns to build mode")
	for i: int in 4:
		game.model.add_beam(Vector2(400 + i * 120, 420), Vector2(520 + i * 120, 420), wood)
	await _simulate("unsupported deck", 1.0)
	check(game.state.state == GameStateManager.State.LEVEL_FAILED, "Unbraced wooden deck fails")
	check(_broken_count() > 0, "Overstressed members actually break")
	game.restart()
	ExampleBridge.populate(game.model, wood)
	check(game.model.beams.size() == 15 and game.model.spent <= game.level.budget, "Example truss is fully placed within budget")
	await _simulate("triangulated bridge", 1.0)
	check(game.state.state == GameStateManager.State.LEVEL_COMPLETED, "Triangulated wooden bridge completes crossing")
	check(_broken_count() == 0, "Example bridge survives normal vehicle weight")
	game.restart()
	check(_broken_count() == 0 and game.vehicle.position == game.level.vehicle_start, "Restart restores bridge and vehicle")
	await _simulate("heavy vehicle", 12.0)
	check(game.state.state == GameStateManager.State.LEVEL_FAILED and _broken_count() > 0, "Increased vehicle mass overloads the same bridge")
	game.restart()
	game.model.clear()
	game.model.add_beam(Vector2(400, 420), Vector2(520, 420), game.materials[2])
	check(game.solver.roads[0].collision_layer == 0, "Rope never creates a road surface")
	var rope: BridgeBeam = game.model.beams[0]
	game.model.points[rope.b].position.x -= 20
	var before: Vector2 = game.model.points[rope.b].position
	game.solver._constrain(rope, 1.0 / 240.0)
	check(game.model.points[rope.b].position == before, "Rope does not resist compression")
	game.model.clear()
	game.hud.example_requested.emit()
	check(game.model.beams.size() == 15, "HUD example signal populates a complete design")
	game.hud.start_requested.emit()
	check(not game.construction.enabled and game.hud.start_button.disabled, "Simulation disables construction and duplicate start")
	var saved_count: int = game.model.beams.size()
	await _click(Vector2(400, 420))
	await _click(Vector2(440, 380))
	check(game.model.beams.size() == saved_count, "Input cannot edit a running bridge")
	game.hud.restart_requested.emit()
	check(game.model.beams.size() == saved_count and game.construction.enabled, "HUD restart preserves the editable design")
	await process_frame
	check(game.hud.start_button.get_global_rect().end.x <= 1280 and game.hud.start_button.size.y >= 48, "HUD test button fits design viewport with a touch-sized target")
	var manager := GameStateManager.new()
	manager.transition(GameStateManager.State.LEVEL_COMPLETED)
	check(manager.state == GameStateManager.State.BUILDING, "State manager rejects completion before simulation")
	manager.free()
	print("VALIDATION COMPLETE: ", failures, " failure(s)")
	quit(0 if failures == 0 else 1)

func _simulate(label: String, weight: float) -> void:
	game.vehicle.weight_scale = weight
	game.start_simulation()
	var run_peak: float = 0.0
	var max_contacts: int = 0
	for frame: int in 1500:
		await physics_frame
		max_contacts = maxi(max_contacts, game.solver.vehicle_loads.size())
		for member: BridgeBeam in game.model.beams:
			run_peak = maxf(run_peak, member.stress)
		if game.state.state != GameStateManager.State.SIMULATING:
			break
	var peak_stress: float = 0.0
	for beam: BridgeBeam in game.model.beams:
		peak_stress = maxf(peak_stress, beam.stress)
	print("SCENARIO ", label, ": state=", game.state.state, " position=", game.vehicle.position, " broken=", _broken_count(), " final stress=", peak_stress, " peak=", run_peak, " contacts=", max_contacts)
	for point: BridgePoint in game.model.points:
		check(point.position.is_finite(), label + " point remains finite")
		if point.fixed:
			check(point.position == point.rest, label + " anchor remains fixed")

func _broken_count() -> int:
	var count: int = 0
	for beam: BridgeBeam in game.model.beams:
		if beam.broken:
			count += 1
	return count

func _click(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.global_position = at
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame

func _drag(start: Vector2, end: Vector2) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = start
	root.push_input(down, true)
	await process_frame
	var motion := InputEventMouseMotion.new()
	motion.position = end
	motion.relative = end - start
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion, true)
	await process_frame
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = end
	up.pressed = false
	root.push_input(up, true)
	await process_frame

func _touch(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = at
		event.index = 0
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame
