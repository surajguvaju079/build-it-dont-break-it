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
@onready var effects: GameEffects = $GameEffects
@onready var audio_feedback: AudioFeedback = $AudioFeedback
var feedback_elapsed: float = 0.0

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
	model.changed.connect(renderer.queue_redraw)
	model.budget_changed.connect(hud.set_budget)
	model.rejected.connect(hud.set_hint)
	construction.hint.connect(hud.set_hint)
	construction.preview_changed.connect(hud.set_preview)
	construction.placement_finished.connect(effects.placement)
	effects.cue_requested.connect(audio_feedback.play)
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
	solver.beam_broken.connect(_beam_broken)
	hud.configure(level, materials)
	solver.rebuild()

func start_simulation() -> void:
	if state.state != GameStateManager.State.BUILDING:
		return
	construction.cancel()
	model.restore()
	state.transition(GameStateManager.State.SIMULATING)
	hud.set_crossing(0.0, 0.0, 0)
	effects.cue_requested.emit(&"start")
	hud.set_hint("Truck crossing…  Amber = heavy load  ·  Red / ! = overload  ·  Restart keeps your design")

func restart() -> void:
	solver.active = false
	solver.vehicle_loads.clear()
	vehicle.reset_vehicle(level)
	if state.state == GameStateManager.State.BUILDING:
		hud.set_state(GameStateManager.State.BUILDING)
	else:
		state.transition(GameStateManager.State.BUILDING)
	model.restore()
	audio_feedback.stop()
	effects.restart_effect(model)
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
	renderer.set_process(solver.active)
	renderer.queue_redraw()
	if next == GameStateManager.State.LEVEL_COMPLETED:
		hud.set_crossing(1.0, _max_stress(), _broken_count())
		effects.complete(vehicle.position)
	elif next == GameStateManager.State.LEVEL_FAILED:
		hud.result_detail.text = vehicle.failure_reason + "\nYour design is saved — restart to improve it."
		effects.burst(Vector2(vehicle.position.x, minf(vehicle.position.y, 595)), Color("b6f1eb"), 20, true)
		effects.cue_requested.emit(&"failure")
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

func _process(delta: float) -> void:
	if state.state != GameStateManager.State.SIMULATING:
		return
	feedback_elapsed += delta
	if feedback_elapsed < 0.1:
		return
	feedback_elapsed = 0.0
	var progress: float = (vehicle.position.x - level.vehicle_start.x) / (level.goal_x - level.vehicle_start.x)
	hud.set_crossing(progress, _max_stress(), _broken_count())

func _max_stress() -> float:
	var peak: float = 0.0
	for beam: BridgeBeam in model.beams:
		if not beam.broken:
			peak = maxf(peak, beam.stress)
	return peak

func _broken_count() -> int:
	var count: int = 0
	for beam: BridgeBeam in model.beams:
		if beam.broken:
			count += 1
	return count

func _beam_broken(index: int) -> void:
	var beam: BridgeBeam = model.beams[index]
	var at: Vector2 = (model.points[beam.a].position + model.points[beam.b].position) * 0.5
	effects.broken(at, beam.material.color)
	hud.set_hint("SNAP! Overloaded member broke. Reinforce this joint with a triangle or stronger material.")
