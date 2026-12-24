class_name LevelConfig
extends Resource
@export var title: String = "01 · A little help across"
@export var budget: int = 1150
@export var grid_size: float = 40.0
@export var build_area: Rect2 = Rect2(400, 260, 480, 280)
@export var anchors: PackedVector2Array = PackedVector2Array([Vector2(400, 420), Vector2(880, 420), Vector2(400, 540), Vector2(880, 540)])
@export var road_height: float = 420.0
@export var gap_left: float = 400.0
@export var gap_right: float = 880.0
@export var vehicle_start: Vector2 = Vector2(170, 393)
@export var vehicle_mass: float = 14.0
@export var vehicle_speed: float = 92.0
@export var goal_x: float = 1090.0
@export var fail_y: float = 650.0
@export var time_limit: float = 22.0
