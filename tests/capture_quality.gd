extends SceneTree
var game: BridgeGame
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	game = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(game)
	ExampleBridge.populate(game.model, game.materials[0])
	await frames(6)
	game.construction.start = Vector2(400, 420)
	game.construction.cursor = Vector2(880, 420)
	game.construction.pending = true
	game.construction._refresh_preview()
	await save("ux-invalid-preview")
	game.construction.cancel()
	game.hud.apply_safe_area(Rect2(88, 16, 1148, 688))
	await save("ux-safe-area")
	game.hud.refresh_safe_area()
	root.size = Vector2i(2340, 1080)
	await frames(4)
	await save("ux-ultrawide")
	root.size = Vector2i(1280, 720)
	await frames(4)
	game.start_simulation()
	while game.state.state == GameStateManager.State.SIMULATING and game.vehicle.position.x < 620:
		await physics_frame
	await save("ux-crossing")
	while game.state.state == GameStateManager.State.SIMULATING:
		await physics_frame
	await frames(35)
	await save("ux-result")
	quit()
func frames(count: int) -> void:
	for i: int in count:
		await process_frame
func save(name: String) -> void:
	await frames(3)
	await RenderingServer.frame_post_draw
	var result: Error = root.get_texture().get_image().save_png("res://data/" + name + ".png")
	print("CAPTURE ", name, ": ", error_string(result))
