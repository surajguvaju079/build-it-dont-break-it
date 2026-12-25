class_name GameEffects
extends Node2D
## Bounded cosmetic particles. They never collide or alter structural state.
signal cue_requested(cue: StringName)
const MAX_PARTICLES: int = 120
var particles: Array[Dictionary] = []
var random := RandomNumberGenerator.new()

func _ready() -> void:
	random.randomize()
	set_process(false)

func burst(at: Vector2, color: Color, count: int = 12, upward: bool = false) -> void:
	for i: int in mini(count, MAX_PARTICLES - particles.size()):
		var angle: float = random.randf_range(-PI, 0.0) if upward else random.randf_range(0, TAU)
		var lifetime: float = random.randf_range(0.35, 0.8)
		particles.append({"position": at, "velocity": Vector2.from_angle(angle) * random.randf_range(50, 170), "life": lifetime, "total": lifetime, "color": color, "size": random.randf_range(2, 5)})
	set_process(not particles.is_empty())
	queue_redraw()

func placement(success: bool, at: Vector2) -> void:
	burst(at, Color("ffe6a0") if success else Color("ff7863"), 7)
	cue_requested.emit(&"place" if success else &"invalid")

func broken(at: Vector2, color: Color) -> void:
	burst(at, color, 16, true)
	cue_requested.emit(&"break")

func complete(at: Vector2) -> void:
	for color: Color in [Color("ffd075"), Color("61d9a2"), Color("f78a68")]:
		burst(at, color, 22, true)
	cue_requested.emit(&"success")

func restart_effect(model: BridgeModel) -> void:
	particles.clear()
	for anchor: Vector2 in model.level.anchors:
		burst(anchor, Color("fff0b7"), 6)
	cue_requested.emit(&"restart")

func _process(delta: float) -> void:
	for i: int in range(particles.size() - 1, -1, -1):
		var particle: Dictionary = particles[i]
		particle["life"] -= delta
		if particle["life"] <= 0:
			particles.remove_at(i)
			continue
		particle["velocity"].y += delta * 220
		particle["position"] += particle["velocity"] * delta
	queue_redraw()
	if particles.is_empty():
		set_process(false)

func _draw() -> void:
	for particle: Dictionary in particles:
		var color: Color = particle["color"]
		color.a = particle["life"] / particle["total"]
		draw_circle(particle["position"], particle["size"], color)
