class_name Valley
extends Node2D
var level: LevelConfig
var water: WaterSurface

func configure(config: LevelConfig) -> void:
	level = config
	for side: int in 2:
		var ground := StaticBody2D.new()
		var collision := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		var width: float = config.gap_left if side == 0 else 1280.0 - config.gap_right
		shape.size = Vector2(width + 100, 400)
		ground.position = Vector2(width * 0.5 - 50 if side == 0 else config.gap_right + width * 0.5 + 50, config.road_height + 200)
		collision.shape = shape
		ground.add_child(collision)
		add_child(ground)
	water = WaterSurface.new()
	water.left = config.gap_left
	water.right = config.gap_right
	add_child(water)
	queue_redraw()

func _draw() -> void:
	if level == null:
		return
	draw_rect(Rect2(0, 0, 1280, 720), Color("b5e4ed"))
	draw_circle(Vector2(1050, 180), 55, Color("ffe8a5"))
	_cloud(Vector2(145, 195), 1.0)
	_cloud(Vector2(555, 170), 0.65)
	_cloud(Vector2(1140, 280), 0.75)
	draw_colored_polygon(PackedVector2Array([Vector2(0, 450), Vector2(230, 230), Vector2(440, 450), Vector2(690, 245), Vector2(1000, 470), Vector2(1200, 275), Vector2(1280, 340), Vector2(1280, 720), Vector2(0, 720)]), Color("8dc7c5"))
	draw_colored_polygon(PackedVector2Array([Vector2(0, 520), Vector2(160, 390), Vector2(410, 535), Vector2(720, 390), Vector2(1050, 540), Vector2(1280, 395), Vector2(1280, 720), Vector2(0, 720)]), Color("73b6ab"))
	draw_rect(Rect2(0, 594, 1280, 126), Color("48afc2"))

	_cliff(0, level.gap_left, false)
	_cliff(level.gap_right, 1280, true)
	_tree(Vector2(70, level.road_height), 1.1)
	_tree(Vector2(1210, level.road_height), 0.85)
	# Finish marker and starting sign.
	draw_line(Vector2(level.goal_x, 420), Vector2(level.goal_x, 326), Color("244a54"), 5, true)
	for x: int in 4:
		for y: int in 3:
			draw_rect(Rect2(level.goal_x + x * 12, 326 + y * 12, 12, 12), Color("fff5d9") if (x + y) % 2 == 0 else Color("244a54"))
	draw_line(Vector2(288, 420), Vector2(288, 367), Color("86613e"), 6, true)
	draw_style_box(_sign_style(), Rect2(248, 351, 80, 30))
	draw_string(ThemeDB.fallback_font, Vector2(260, 373), "START", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("fff5d9"))

func _cloud(center: Vector2, scale_value: float) -> void:
	for offset: Vector2 in [Vector2(-35, 0), Vector2(0, -10), Vector2(35, 3)]:
		draw_circle(center + offset * scale_value, 31 * scale_value, Color(1, 1, 0.97, 0.7))

func _cliff(left: float, right: float, mirrored: bool) -> void:
	var top: float = level.road_height
	var inner: float = left if mirrored else right
	draw_rect(Rect2(left, top, right - left, 320), Color("b77f55"))
	for i: int in 5:
		var y: float = top + 36 + i * 49
		draw_line(Vector2(left, y), Vector2(right, y + 13), Color("a66c4b"), 4, true)
	draw_colored_polygon(PackedVector2Array([Vector2(inner, top + 13), Vector2(inner + (24 if mirrored else -24), top + 38), Vector2(inner + (43 if mirrored else -43), 720), Vector2(inner, 720)]), Color("8e684f"))
	draw_rect(Rect2(left, top - 9, right - left, 15), Color("51995c"))
	draw_rect(Rect2(left, top - 10, right - left, 5), Color("a2ce69"))
	for i: int in 7:
		var x: float = left + 26 + i * 52
		draw_line(Vector2(x, top - 10), Vector2(x - 5, top - 19), Color("51995c"), 3, true)

func _tree(base: Vector2, size_value: float) -> void:
	draw_line(base, base - Vector2(0, 90) * size_value, Color("8a694b"), 12 * size_value, true)
	draw_circle(base - Vector2(0, 95) * size_value, 41 * size_value, Color("478e73"))
	draw_circle(base - Vector2(18, 111) * size_value, 29 * size_value, Color("68ad7a"))

func _sign_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("244a54")
	style.set_corner_radius_all(5)
	return style

class WaterSurface extends Node2D:
	var left: float = 400.0
	var right: float = 880.0
	var time: float = 0.0
	var redraw_elapsed: float = 0.0

	func _process(delta: float) -> void:
		time += delta
		redraw_elapsed += delta
		if redraw_elapsed >= 1.0 / 30.0:
			redraw_elapsed = 0.0
			queue_redraw()

	func _draw() -> void:
		for i: int in 18:
			var x: float = fmod(i * 89.0 + time * 15.0, 1330.0) - 30
			var y: float = 608 + (i % 4) * 21
			var start_x: float = maxf(left, x)
			var end_x: float = minf(right, x + 35)
			if start_x < end_x:
				draw_line(Vector2(start_x, y), Vector2(end_x, y), Color(0.72, 0.94, 0.92, 0.45), 3, true)
