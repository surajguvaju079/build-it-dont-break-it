class_name BridgeGame
extends Node2D
@export var level: LevelConfig = preload("res://resources/levels/first_crossing.tres")
@export var materials: Array[BridgeMaterial] = [preload("res://resources/materials/wood.tres"), preload("res://resources/materials/steel.tres"), preload("res://resources/materials/rope.tres")]
@onready var state: GameStateManager = $GameState
@onready var model: BridgeModel = $BridgeWorkspace/BridgeModel
@onready var solver: StructuralSolver = $BridgeWorkspace/StructuralSolver
@onready var vehicle: BridgeVehicle = $Truck
@onready var construction: ConstructionInput = $BridgeWorkspace/ConstructionInput
@onready var renderer: BridgeRenderer = $BridgeWorkspace/BridgeRenderer
@onready var hud: GameHUD = $UI/HUD
@onready var valley: Valley = $Valley

func _ready() -> void:
	model.configure(level)
	valley.configure(level)
	solver.model = model
	vehicle.solver = solver
	vehicle.reset_vehicle(level)
	renderer.model = model
	construction.model = model
	construction.selected_material = materials[0]
	model.changed.connect(solver.rebuild)
	model.budget_changed.connect(hud.set_budget)
	model.rejected.connect(hud.set_hint)
	construction.hint.connect(hud.set_hint)
	hud.material_selected.connect(_select_material)
	hud.start_requested.connect(start_simulation)
	hud.restart_requested.connect(restart)
	hud.undo_requested.connect(_undo)
	hud.delete_toggled.connect(_toggle_delete)
	hud.example_requested.connect(_example)
	hud.clear_requested.connect(_clear)
	state.state_changed.connect(_state_changed)
	vehicle.crossed.connect(func() -> void: state.transition(GameStateManager.State.LEVEL_COMPLETED))
	vehicle.fell.connect(func() -> void: state.transition(GameStateManager.State.LEVEL_FAILED))
	solver.beam_broken.connect(func(_index: int) -> void: hud.set_hint("Snap! Red beams are overloaded. Watch the truck or restart to reinforce."))
	hud.configure(level, materials)
	solver.rebuild()

func start_simulation() -> void:
	if state.state != GameStateManager.State.BUILDING:
		return
	construction.cancel()
	model.restore()
	state.transition(GameStateManager.State.SIMULATING)
	hud.set_hint("Truck crossing…  Red = high stress  ·  Restart keeps your design")

func restart() -> void:
	solver.active = false
	solver.vehicle_loads.clear()
	vehicle.reset_vehicle(level)
	state.transition(GameStateManager.State.BUILDING)
	model.restore()
	construction.cancel()
	construction.delete_mode = false
	hud.set_hint("Design restored. Tap two points or drag to build. Add triangles for strength.")

func _state_changed(next: GameStateManager.State) -> void:
	construction.enabled = next == GameStateManager.State.BUILDING
	renderer.building = construction.enabled
	solver.active = next == GameStateManager.State.SIMULATING
	vehicle.running = solver.active
	if not solver.active:
		solver.vehicle_loads.clear()
	hud.set_state(next)
	construction.queue_redraw()

func _select_material(index: int) -> void:
	construction.selected_material = materials[index]
	construction.cancel()

func _toggle_delete(enabled: bool) -> void:
	construction.delete_mode = enabled
	construction.cancel()
	hud.set_hint("Erase mode: tap a beam to remove it and refund its cost." if enabled else "Tap two points or drag to build.")

func _undo() -> void:
	if state.state == GameStateManager.State.BUILDING:
		model.remove_beam(model.beams.size() - 1)
		construction.cancel()

func _example() -> void:
	if state.state == GameStateManager.State.BUILDING:
		construction.cancel()
		ExampleBridge.populate(model, materials[0])
		hud.set_hint("Example truss loaded. Test it, then try removing a diagonal to see what changes.")

func _clear() -> void:
	if state.state == GameStateManager.State.BUILDING:
		model.clear()
		construction.cancel()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			start_simulation()
		elif event.keycode == KEY_R:
			restart()
