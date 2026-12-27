extends SceneTree
## Desktop preparation checks. These do not establish Android/device compatibility.
var game: BridgeGame
var failures: int = 0
var passes: int = 0
var start_requests: Array[int] = [0]
var restart_requests: Array[int] = [0]
var clear_requests: Array[int] = [0]

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, description: String) -> void:
	if condition:
		passes += 1
		print("PASS: ", description)
	else:
		failures += 1
		push_error("FAIL: " + description)

func run() -> void:
	check(ProjectSettings.get_setting("display/window/handheld/orientation") == DisplayServer.SCREEN_LANDSCAPE, "Android remains locked to landscape (not sensor portrait)")
	check(ProjectSettings.get_setting("display/window/size/viewport_width") == 1280 and ProjectSettings.get_setting("display/window/size/viewport_height") == 720, "Design viewport remains 1280 by 720")
	check(ProjectSettings.get_setting("display/window/stretch/mode") == "canvas_items" and ProjectSettings.get_setting("display/window/stretch/aspect") == "keep", "Viewport scaling preserves aspect with letterboxing")
	check(ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile") == "mobile", "Android retains the Mobile renderer")
	var preset := ConfigFile.new()
	check(preset.load("res://export_presets.cfg") == OK, "Android export preset loads")
	check(preset.get_value("preset.0", "name") == "Android" and preset.get_value("preset.0", "platform") == "Android", "Command-line preset name matches Android")
	check(preset.get_value("preset.0.options", "architectures/arm64-v8a") and not preset.get_value("preset.0.options", "architectures/armeabi-v7a"), "Preset remains ARM64 only")
	check(preset.get_value("preset.0.options", "gradle_build/use_gradle_build") and preset.get_value("preset.0.options", "gradle_build/export_format") == 1, "ShipThis preset uses Gradle AAB export")
	check(preset.get_value("preset.0.options", "gradle_build/target_sdk") == "36", "Cloud Play Store preset targets API 36")
	check(preset.get_value("preset.1", "name") == "Android Debug" and not preset.get_value("preset.1.options", "gradle_build/use_gradle_build"), "Optional local APK preset retains its prebuilt-template workflow")
	check(not preset.get_value("preset.0.options", "permissions/internet"), "Preset requests no internet permission")
	check(preset.get_value("preset.0.options", "package/unique_name") == "com.builditdontbreakit.game", "Installation package ID is stable")
	check("tests/*" in preset.get_value("preset.0", "exclude_filter") and "tools/*" in preset.get_value("preset.0", "exclude_filter"), "Test and host tooling resources are excluded from APK export")
	game = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	var overlay: PlaytestOverlay = game.hud.debug_overlay
	check(PlaytestOverlay.allowed_in_build(true, false), "Debug runtime enables overlay")
	check(not PlaytestOverlay.allowed_in_build(false, false), "Release-build guard denies overlay")
	check(not PlaytestOverlay.allowed_in_build(true, true), "Editor-hint mode denies overlay")
	check(overlay.visible and overlay.metrics_label != null, "Debug scene contains the live overlay")
	check(overlay.mouse_filter == Control.MOUSE_FILTER_IGNORE and overlay.metrics_label.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Overlay and text cannot consume construction or UI input")
	overlay.set_process(false)
	overlay.sample_seconds = 0.0
	overlay.sample_frames = 0
	overlay.sample_peak_seconds = 0.0
	overlay.refresh_interval = 0.05
	overlay.record_frame(0.02)
	overlay.record_frame(0.031)
	check(overlay.last_fps == 39 and is_equal_approx(overlay.last_average_ms, 25.5) and is_equal_approx(overlay.last_peak_ms, 31.0), "Overlay measures windowed FPS, average and peak process-frame time")
	check(overlay.sample_frames == 0 and overlay.sample_seconds == 0.0, "Overlay sample window resets without retaining frame history")
	overlay.record_frame(0.0)
	overlay.record_frame(-1.0)
	check(overlay.sample_frames == 0, "Overlay ignores invalid/nonpositive samples")
	var shifted: Rect2 = SafeAreaLayout.to_design(Rect2(140, 70, 1200, 680), Rect2(100, 50, 1280, 720))
	check(shifted.is_equal_approx(Rect2(40, 20, 1200, 680)), "Safe-area mapping accounts for a nonzero window origin")
	var bands: Rect2 = SafeAreaLayout.to_design(Rect2(150, 0, 2250, 1080), Rect2(0, 0, 2400, 1080))
	check(bands.is_equal_approx(Rect2(0, 0, 1280, 720)), "A cutout entirely within letterbox bands does not double-inset content")
	var encroaching: Rect2 = SafeAreaLayout.to_design(Rect2(300, 0, 2100, 1080), Rect2(0, 0, 2400, 1080))
	check(encroaching.is_equal_approx(Rect2(40, 0, 1240, 720)), "A cutout inside the content viewport is mapped to design units")
	game.hud.set_process(false)
	for area: Rect2 in [Rect2(88, 16, 1148, 688), Rect2(40, 0, 1240, 720), Rect2(0, 24, 1280, 664)]:
		game.hud.apply_safe_area(area)
		await process_frame
		check(area.grow(1).encloses(overlay.get_global_rect()), "Debug overlay stays within fitted HUD safe area %s" % area)
	game.hud.apply_safe_area(Rect2(0, 0, 1280, 720))
	await process_frame
	game.hud.start_requested.connect(func() -> void: start_requests[0] += 1)
	game.hud.restart_requested.connect(func() -> void: restart_requests[0] += 1)
	game.hud.clear_requested.connect(func() -> void: clear_requests[0] += 1)
	game.model.add_beam(Vector2(400, 420), Vector2(520, 420), game.materials[0])
	await drag_to_ui(game.hud.start_button.get_global_rect().get_center(), false)
	check(start_requests[0] == 0 and game.state.state == GameStateManager.State.BUILDING, "Native touch drag with mouse emulation cannot accidentally start simulation")
	await drag_to_ui(game.hud.start_button.get_global_rect().get_center(), true)
	check(start_requests[0] == 0, "Reversed emulated/native release order cannot activate the start button")
	await drag_to_ui(game.hud.material_buttons[1].get_global_rect().get_center(), false)
	check(game.construction.selected_material == game.materials[0], "Releasing a construction drag over Steel does not change material")
	var clear_button: Button = find_button(game.hud, "Clear")
	await drag_to_ui(clear_button.get_global_rect().get_center(), false)
	check(clear_requests[0] == 0 and game.model.beams.size() == 1, "Releasing a construction drag over Clear does not erase the bridge")
	var restart_button: Button = find_button(game.hud, "Restart")
	await drag_to_ui(restart_button.get_global_rect().get_center(), false)
	check(restart_requests[0] == 0, "Releasing a construction drag over Restart does not reset the game")
	check(not game.construction.pointer_down, "Touch gesture ownership ends after release over UI")
	game.construction.cancel()
	await mouse(find_button(game.hud, "Undo").get_global_rect().get_center(), true)
	await mouse(find_button(game.hud, "Undo").get_global_rect().get_center(), false)
	check(game.model.beams.is_empty(), "Intentional UI clicks remain usable after captured construction gestures")
	print("ANDROID PREPARATION VALIDATION COMPLETE: %d passed, %d failure(s); desktop only" % [passes, failures])
	quit(0 if failures == 0 else 1)

func drag_to_ui(at: Vector2, emulated_release_first: bool) -> void:
	game.construction.cancel()
	await touch(Vector2(400, 420), true)
	await mouse(Vector2(400, 420), true)
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = at
	root.push_input(drag, true)
	await process_frame
	var motion := InputEventMouseMotion.new()
	motion.device = -1
	motion.position = at
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion, true)
	await process_frame
	if emulated_release_first:
		await mouse(at, false)
		await touch(at, false)
	else:
		await touch(at, false)
		await mouse(at, false)

func touch(at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.index = 0
	event.pressed = pressed
	root.push_input(event, true)
	await process_frame

func mouse(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.device = -1
	event.position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	root.push_input(event, true)
	await process_frame

func find_button(parent: Node, text: String) -> Button:
	for child: Node in parent.get_children():
		if child is Button and child.text == text:
			return child
		var result: Button = find_button(child, text)
		if result != null:
			return result
	return null
