class_name BridgeBeam
extends RefCounted
var a: int
var b: int
var material: BridgeMaterial
var rest_length: float
var cost: int
var broken: bool = false
var stress: float = 0.0
var fatigue: float = 0.0
var peak_force: float = 0.0
var peak_strain: float = 0.0
var compression: bool = false

func _init(start: int, end: int, spec: BridgeMaterial, length: float) -> void:
	a = start
	b = end
	material = spec
	rest_length = length
	cost = spec.price(length)
