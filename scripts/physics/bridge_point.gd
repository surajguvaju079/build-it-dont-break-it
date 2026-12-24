class_name BridgePoint
extends RefCounted
var rest: Vector2
var position: Vector2
var previous: Vector2
var fixed: bool
var mass: float = 1.0
var load: Vector2 = Vector2.ZERO

func _init(location: Vector2, pinned: bool = false) -> void:
	rest = location
	position = location
	previous = location
	fixed = pinned

func inverse_mass() -> float:
	return 0.0 if fixed else 1.0 / mass
