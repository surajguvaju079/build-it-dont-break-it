class_name BridgeRenderer
extends Node2D
var model: BridgeModel
var building: bool = true:
	set(value):
		building = value
		set_process(not value)
		queue_redraw()
var area_style: StyleBoxFlat
var anchor_style: StyleBoxFlat

func _ready() -> void:
	area_style = _area_style()
	anchor_style = _anchor_style()
	set_process(false)

static func stress_color(base: Color, stress: float) -> Color:
	if stress < 0.45:
		return base
	if stress < 0.85:
		return base.lerp(Color("ffc34d"), (stress - 0.45) / 0.4)
	return Color("ffc34d").lerp(Color("ff554d"), clampf((stress - 0.85) / 0.25, 0.0, 1.0))

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if model == null:
		return
	if building:
		var area: Rect2 = model.level.build_area
		draw_style_box(area_style, area.grow(16))
		for x: int in range(int(area.position.x), int(area.end.x) + 1, int(model.level.grid_size)):
			for y: int in range(int(area.position.y), int(area.end.y) + 1, int(model.level.grid_size)):
				draw_circle(Vector2(x, y), 2, Color(0.13, 0.38, 0.43, 0.25))
		draw_dashed_line(Vector2(area.position.x, model.level.road_height), Vector2(area.end.x, model.level.road_height), Color(1, 1, 1, 0.8), 2, 8, true)
	for beam: BridgeBeam in model.beams:
		var a: Vector2 = model.points[beam.a].position
		var b: Vector2 = model.points[beam.b].position
		var color: Color = beam.material.color
		if not building:
			color = stress_color(color, beam.stress)
		if beam.broken:
			var mid: Vector2 = (a + b) * 0.5
			draw_line(a, a.lerp(mid, 0.7) + Vector2(0, 9), color.darkened(0.25), 7, true)
			draw_line(b, b.lerp(mid, 0.7) + Vector2(0, 9), color.darkened(0.25), 7, true)
			continue
		if not building and beam.stress >= 0.85:
			var center: Vector2 = (a + b) * 0.5
			draw_circle(center, 11, Color("234955"))
			draw_string(ThemeDB.fallback_font, center + Vector2(-3, 6), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("fff1a3"))
		if beam.material.tension_only:
			var slack: float = maxf(0.0, beam.rest_length - a.distance_to(b))
			var middle: Vector2 = (a + b) * 0.5 + Vector2(0, 5 + slack * 0.5)
			draw_polyline(PackedVector2Array([a, a.lerp(middle, 0.5), middle, b.lerp(middle, 0.5), b]), color.darkened(0.35), 5, true)
			draw_polyline(PackedVector2Array([a, a.lerp(middle, 0.5), middle, b.lerp(middle, 0.5), b]), color, 3, true)
		else:
			draw_line(a + Vector2(0, 3), b + Vector2(0, 3), Color(0.1, 0.22, 0.22, 0.25), 13, true)
			draw_line(a, b, color.darkened(0.35), 12, true)
			draw_line(a, b, color, 8, true)
			draw_line(a + Vector2(0, -2), b + Vector2(0, -2), color.lightened(0.2), 2, true)
	for point: BridgePoint in model.points:
		if point.fixed:
			draw_circle(point.position, 22, Color(1, 0.91, 0.57, 0.25))
			draw_style_box(anchor_style, Rect2(point.position - Vector2(13, 13), Vector2(26, 26)))
			draw_circle(point.position, 9, Color("ffdd85"))
			draw_circle(point.position, 3, Color("785d3d"))
			for offset: float in [-8.0, 0.0, 8.0]:
				draw_line(point.position + Vector2(offset, 15), point.position + Vector2(offset - 5, 21), Color("244a54"), 2, true)
		else:
			draw_circle(point.position, 6, Color("244a54"))
			draw_circle(point.position, 3, Color("fff1c7"))

func _area_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0.08)
	style.border_color = Color(1, 1, 1, 0.35)
	style.set_border_width_all(1)
	style.set_corner_radius_all(14)
	return style

func _anchor_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("244a54")
	style.set_corner_radius_all(4)
	return style
