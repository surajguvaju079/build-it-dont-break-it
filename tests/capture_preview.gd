extends SceneTree

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	var game: BridgeGame = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(game)
	ExampleBridge.populate(game.model, game.materials[0])
	for frame: int in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var screenshot: Image = root.get_texture().get_image()
	var result: Error = screenshot.save_png("res://data/prototype-preview.png")
	print("Preview saved: ", error_string(result))
	quit()
