class_name StateMachine
extends Node

## Máquina de estados finitos cerrada de 12 estados para el corredor 2D de Rush.
## Aplica la matriz anti-bloqueo oficial del GDD mediante ALLOWED_TRANSITIONS y guardas por estado.

signal state_changed(previous_state: StringName, new_state: StringName)

const STATE_RUN: StringName = &"Run"
const STATE_JUMP: StringName = &"Jump"
const STATE_FALL: StringName = &"Fall"
const STATE_VAULT: StringName = &"Vault"
const STATE_SLIDE: StringName = &"Slide"
const STATE_ROLL: StringName = &"Roll"
const STATE_WALL_RUN: StringName = &"WallRun"
const STATE_BAR_SWING: StringName = &"BarSwing"
const STATE_AIR_DASH: StringName = &"AirDash"
const STATE_TRICK: StringName = &"Trick"
const STATE_ZIPLINE: StringName = &"Zipline"
const STATE_LEDGE_GRAB: StringName = &"LedgeGrab"

const ALL_STATE_NAMES: Array[StringName] = [
	STATE_RUN,
	STATE_JUMP,
	STATE_FALL,
	STATE_VAULT,
	STATE_SLIDE,
	STATE_ROLL,
	STATE_WALL_RUN,
	STATE_BAR_SWING,
	STATE_AIR_DASH,
	STATE_TRICK,
	STATE_ZIPLINE,
	STATE_LEDGE_GRAB,
]

const ALLOWED_TRANSITIONS: Dictionary = {
	&"Run": [&"Jump", &"Fall", &"Vault", &"Slide", &"WallRun", &"BarSwing", &"Zipline"],
	&"Jump": [&"Fall", &"WallRun", &"BarSwing", &"Zipline", &"AirDash", &"Trick", &"Run", &"Roll", &"LedgeGrab"],
	&"Fall": [&"Run", &"Roll", &"Jump", &"Vault", &"WallRun", &"BarSwing", &"Zipline", &"AirDash", &"Trick", &"LedgeGrab"],
	&"Vault": [&"Run", &"Fall", &"AirDash"],
	&"Slide": [&"Run", &"Jump", &"Fall"],
	&"Roll": [&"Run", &"Slide", &"Jump", &"Fall"],
	&"WallRun": [&"Jump", &"Fall", &"Run", &"AirDash"],
	&"BarSwing": [&"Jump", &"Fall"],
	&"Zipline": [&"Jump", &"Fall"],
	&"AirDash": [&"Fall", &"Run", &"WallRun", &"BarSwing", &"Zipline"],
	&"Trick": [&"Fall", &"Run"],
	&"LedgeGrab": [&"Run", &"Jump", &"Fall", &"AirDash"],
}

var current_state: PlayerState = null
var current_state_name: StringName = &""
var previous_state_name: StringName = &""
var _states: Dictionary = {}
var _player: PlayerController = null


func initialize(p_player: PlayerController, initial_state: StringName = STATE_RUN) -> void:
	_player = p_player
	_states.clear()

	for child: Node in get_children():
		if child is PlayerState:
			var st: PlayerState = child as PlayerState
			var s_name: StringName = StringName(child.name)
			st.setup(_player, self, s_name)
			_states[s_name] = st

	force_transition_to(initial_state)


func get_state(state_id: StringName) -> PlayerState:
	if not _states.has(state_id):
		return null
	var value: Variant = _states[state_id]
	if value is PlayerState:
		return value as PlayerState
	return null


func get_registered_state_names() -> Array[StringName]:
	var names: Array[StringName] = []
	for key: Variant in _states.keys():
		names.append(StringName(str(key)))
	return names


func can_transition_to(target_state: StringName) -> bool:
	if not _states.has(target_state):
		return false

	var target_node: PlayerState = get_state(target_state)
	if target_node == null:
		return false

	if current_state == null:
		return target_node.can_enter_from(&"")

	if target_state == current_state_name:
		return false

	var allowed_var: Variant = ALLOWED_TRANSITIONS.get(current_state_name, [])
	if not (allowed_var is Array):
		return false
	var allowed_list: Array = allowed_var as Array
	if not allowed_list.has(target_state):
		return false

	if not current_state.can_exit_to(target_state):
		return false

	if not target_node.can_enter_from(current_state_name):
		return false

	return true


func transition_to(target_state: StringName, payload: Dictionary = {}) -> bool:
	if not can_transition_to(target_state):
		return false
	return _commit_transition(target_state, payload)


func force_transition_to(target_state: StringName, payload: Dictionary = {}) -> bool:
	if not _states.has(target_state):
		return false
	return _commit_transition(target_state, payload)


func _commit_transition(target_state: StringName, payload: Dictionary) -> bool:
	var next_state: PlayerState = get_state(target_state)
	if next_state == null:
		return false

	var prev_name: StringName = current_state_name
	if current_state != null:
		current_state.exit()

	previous_state_name = prev_name
	current_state = next_state
	current_state_name = target_state
	current_state.enter(payload)
	state_changed.emit(prev_name, target_state)
	return true


func physics_update(delta: float) -> void:
	if current_state != null:
		current_state.physics_update(delta)
