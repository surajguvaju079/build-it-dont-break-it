class_name BridgeBeam
extends RefCounted
# Rebuilt after topology or material changes; avoids repeated graph lookups per iteration.
var point_a: BridgePoint
var point_b: BridgePoint
var inverse_a: float = 0.0
var inverse_b: float = 0.0
var inverse_sum: float = 0.0
var tension_capacity: float = 1.0
var compression_capacity: float = 1.0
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
