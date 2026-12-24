class_name ExampleBridge
extends RefCounted
## A small Warren truss. These use the exact same validated placement API as input.
static func populate(model: BridgeModel, material: BridgeMaterial) -> void:
	model.clear()
	var deck: Array[Vector2] = [Vector2(400, 420), Vector2(520, 420), Vector2(640, 420), Vector2(760, 420), Vector2(880, 420)]
	var crown: Array[Vector2] = [Vector2(520, 540), Vector2(640, 540), Vector2(760, 540)]
	for i: int in 4:
		model.add_beam(deck[i], deck[i + 1], material)
	for i: int in 3:
		model.add_beam(deck[i + 1], crown[i], material)
	model.add_beam(Vector2(400, 540), crown[0], material)
	model.add_beam(crown[0], crown[1], material)
	model.add_beam(crown[1], crown[2], material)
	model.add_beam(crown[2], Vector2(880, 540), material)
	for i: int in 4:
		var bottom: Vector2 = Vector2(400 + i * 120, 540)
		model.add_beam(bottom, deck[i + 1], material)
