extends SceneTree
var game: BridgeGame
var failures: int = 0
var passes: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	if condition:
		passes += 1
		print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func run() -> void:
	game = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	var wood: BridgeMaterial = game.materials[0]
	var errors: Array[int] = [0]
	game.model.rejected.connect(func(_message: String) -> void: errors[0] += 1)
	var reason: String = game.model.placement_error(Vector2(400, 420), Vector2(880, 420), wood)
	check(not reason.is_empty() and errors[0] == 0 and game.model.beams.is_empty() and game.model.spent == 0, "Preview validation has no side effects or rejection signals")
	await click(Vector2(400, 420))
	check(game.construction.pending and game.construction.cursor == game.construction.start, "New gesture resets preview cursor to its starting joint")
	await motion(Vector2(520, 420), false)
	check(game.construction.preview_reason.is_empty() and game.construction.preview_cost == 30, "Live preview matches valid member cost")
	await motion(Vector2(880, 420), false)
	check(not game.construction.preview_reason.is_empty(), "Live preview identifies an overlong span")
	await click(Vector2(880, 420))
	check(game.construction.pending and game.construction.start == Vector2(400, 420) and not game.construction.pointer_down, "Rejected endpoint retains starting joint without a stuck pointer")
	await click(Vector2(520, 420))
	check(game.model.beams.size() == 1 and not game.construction.pending, "A corrected endpoint places without reselecting the starting joint")
	check(game.model.snap(Vector2(542, 420)) == Vector2(520, 420), "Existing endpoint has forgiving magnetic targeting")
	var road: AnimatableBody2D = game.solver.roads[0]
	game.model.add_beam(Vector2(520, 420), Vector2(520, 540), wood)
	check(game.solver.roads[0] == road, "Unchanged road body is reused during construction edits")
	check(game.solver.road_shapes[1] == null and game.solver.deck_indices.size() == 1, "A structural brace has no collision shape")
	check(not game.renderer.is_processing(), "Bridge renderer stays idle between construction edits")
	game.model.clear()
	await touch(Vector2(400, 420), true)
	var second := InputEventScreenTouch.new()
	second.index = 1
	second.position = Vector2(520, 420)
	second.pressed = true
	root.push_input(second, true)
	check(game.construction.start == Vector2(400, 420) and game.model.beams.is_empty(), "Secondary finger cannot hijack a primary touch gesture")
	var emulated := InputEventMouseButton.new()
	emulated.device = -1
	emulated.button_index = MOUSE_BUTTON_LEFT
	emulated.pressed = true
	emulated.position = Vector2(520, 420)
	root.push_input(emulated, true)
	check(game.model.beams.is_empty(), "Emulated mouse cannot duplicate native touch construction")
	await touch(Vector2(400, 420), false, true)
	check(not game.construction.pending and not game.construction.pointer_down, "Canceled touch releases all gesture state")
	await touch(Vector2(400, 420), true)
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = Vector2(520, 420)
	root.push_input(drag, true)
	await touch(Vector2(520, 420), false)
	check(game.model.beams.size() == 1, "Native touch dragging places a member")
	await click(Vector2(520, 420))
	await button(Vector2(520, 420), true)
	await motion(Vector2(600, 670), true)
	await button(Vector2(600, 670), false)
	check(not game.construction.pointer_down and game.model.beams.size() == 1, "Dragging over the toolbar releases capture and does not place an invalid member")
	game.construction.cancel()
	check("Tap two points" in game.hud.hint_label.text, "Cancel clears stale invalid-placement feedback")
	game._toggle_delete(true)
	game.restart()
	check(not game.hud.delete_button.button_pressed and not game.construction.delete_mode, "Restart from build mode resets erase mode consistently")
	var base := Color("b87b46")
	check(BridgeRenderer.stress_color(base, 0.0) == base and BridgeRenderer.stress_color(base, 1.1).is_equal_approx(Color("ff554d")), "Stress palette preserves low-load material color and marks overload red")
	game.effects.burst(Vector2(600, 400), Color.WHITE, 1000)
	check(game.effects.particles.size() == GameEffects.MAX_PARTICLES, "Cosmetic particle count is bounded")
	game.effects._process(1.0)
	check(game.effects.particles.is_empty() and not game.effects.is_processing(), "Expired effects release particles and stop processing")
	game.audio_feedback.play(&"missing")
	check(game.audio_feedback.voices.size() == 4, "Missing optional audio cues leave the bounded voice pool usable")
	game.start_simulation()
	game.hud.set_crossing(0.5, 1.2, 2)
	check(game.hud.crossing_bar.value == 50.0 and "120%" in game.hud.stress_label.text, "Crossing progress and stress display use simulation values")
	game.state.transition(GameStateManager.State.LEVEL_FAILED)
	check(game.hud.result_panel.visible and game.hud.result_tween.is_running(), "Failure starts an animated result transition")
	game.restart()
	check(not game.hud.result_panel.visible and not game.hud.result_shade.visible and game.construction.enabled, "Restart cancels result transition and restores input immediately")
	game.start_simulation()
	game.state.transition(GameStateManager.State.LEVEL_COMPLETED)
	check(game.hud.result_panel.visible and game.hud.crossing_bar.value == 100.0, "Success starts a result transition with completed crossing feedback")
	game.restart()
	await layout_checks()
	print("QUALITY VALIDATION COMPLETE: %d passed, %d failure(s)" % [passes, failures])
	quit(0 if failures == 0 else 1)

func layout_checks() -> void:
	game.hud.set_process(false)
	for pixels: Vector2 in [Vector2(1280, 720), Vector2(1920, 1080), Vector2(2340, 1080), Vector2(1024, 768), Vector2(720, 1280), Vector2(640, 360)]:
		var window := Rect2(Vector2.ZERO, pixels)
		var safe: Rect2 = SafeAreaLayout.to_design(window, window)
		check(safe.is_equal_approx(Rect2(0, 0, 1280, 720)), "Letterbox mapping preserves design at %s" % pixels)
		var cutout := Rect2(Vector2(88, 16), pixels - Vector2(132, 32))
		safe = SafeAreaLayout.to_design(cutout, window)
		game.hud.apply_safe_area(safe)
		await process_frame
		var button_rect: Rect2 = game.hud.start_button.get_global_rect()
		check(safe.grow(1).encloses(button_rect), "Test button stays within synthetic cutout safe area at %s" % pixels)
		check(safe.grow(1).encloses(game.hud.material_buttons[0].get_global_rect()), "Material button stays within safe area at %s" % pixels)
	check(SafeAreaLayout.touch_target_height(320, 1.0) == 96.0 and is_equal_approx(SafeAreaLayout.touch_target_height(420, 1.5), 84.0), "Mobile target sizing accounts for screen density and viewport scaling")
	check(SafeAreaLayout.touch_target_height(960, 0.5) == 96.0, "Extreme density uses a bounded toolbar target size")
	check(SafeAreaLayout.to_design(Rect2(), Rect2()).size == Vector2(1280, 720), "Invalid platform safe-area data has a usable fallback")
	game.hud.apply_safe_area(Rect2(0, 0, 1280, 720))
	await process_frame
	var adequate: bool = true
	for control: Control in game.hud.edit_controls:
		adequate = adequate and control.custom_minimum_size.y >= 64.0
	check(adequate and game.hud.start_button.size.y >= 64, "All build controls use at least 64-design-pixel touch targets")
	game.hud.set_process(true)

func button(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	root.push_input(event, true)
	await process_frame

func click(at: Vector2) -> void:
	await button(at, true)
	await button(at, false)

func motion(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	root.push_input(event, true)
	await process_frame

func touch(at: Vector2, pressed: bool, canceled: bool = false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.position = at
	event.pressed = pressed
	event.canceled = canceled
	root.push_input(event, true)
	await process_frame
