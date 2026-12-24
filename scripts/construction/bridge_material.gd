class_name BridgeMaterial
extends Resource
## Force is expressed in gameplay kg·pixels/s², not engineering newtons.
@export var id: StringName = &"wood"
@export var display_name: String = "Wood"
@export var color: Color = Color("b87b46")
@export var cost_per_pixel: float = 0.25
@export var max_length: float = 180.0
@export var stiffness: float = 0.92
@export var tensile_strength: float = 9000.0
@export var compression_strength: float = 7500.0
@export var failure_strain: float = 0.14
@export var failure_delay: float = 0.25
@export var density: float = 0.006
@export var tension_only: bool = false
@export var driveable: bool = true

func price(length: float) -> int:
	return ceili(length * cost_per_pixel)
