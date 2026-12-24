class_name GameStateManager
extends Node
signal state_changed(state: State)
enum State { BUILDING, SIMULATING, LEVEL_COMPLETED, LEVEL_FAILED }
var state: State = State.BUILDING

func transition(next: State) -> void:
	if next == state:
		return
	var allowed: bool = next == State.BUILDING
	allowed = allowed or (state == State.BUILDING and next == State.SIMULATING)
	allowed = allowed or (state == State.SIMULATING and next in [State.LEVEL_COMPLETED, State.LEVEL_FAILED])
	if not allowed:
		return
	state = next
	state_changed.emit(state)
