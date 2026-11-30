class_name PlayerState
extends Node

## Clase base tipada para los 11 estados cerrados de la máquina de estados del corredor.

const TIME_EPSILON: float = 0.0001

var player: PlayerController = null
var state_machine: StateMachine = null
var state_name: StringName = &""
var elapsed_time: float = 0.0


func setup(p_player: PlayerController, p_state_machine: StateMachine, p_state_name: StringName) -> void:
	player = p_player
	state_machine = p_state_machine
	state_name = p_state_name


func can_enter_from(_from_state: StringName) -> bool:
	return true


func can_exit_to(_to_state: StringName) -> bool:
	return true


func enter(_payload: Dictionary = {}) -> void:
	elapsed_time = 0.0


func exit() -> void:
	pass


func physics_update(delta: float) -> void:
	elapsed_time += delta
