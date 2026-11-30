class_name TrickState
extends PlayerState

## Estado de truco aéreo (bloqueo estricto de 0.35 s, prohibido cancelar con AirDash).
## Al completar 0.35 s otorga +20 % momentum, registra combo y recarga air_dash_charges = 1.
## Si aterriza antes de 0.35 s aplica tropiezo (velocidad x0.50 y penalización de momentum).

var trick_name: String = "front_flip"
var _completed: bool = false


func can_exit_to(to_state: StringName) -> bool:
	if to_state == StateMachine.STATE_FALL:
		return elapsed_time + TIME_EPSILON >= player.params.trick_lock_duration
	if to_state == StateMachine.STATE_RUN:
		return true
	return false


func enter(payload: Dictionary = {}) -> void:
	super.enter(payload)
	_completed = false
	player.set_standing_hitbox()

	var requested: String = str(payload.get("trick_name", ""))
	if requested.is_empty():
		trick_name = "back_flip" if player.last_trick_name == "front_flip" else "front_flip"
	else:
		trick_name = requested


func physics_update(delta: float) -> void:
	super.physics_update(delta)

	var gravity_val: float = player.params.gravity_rise if player.velocity.y < 0.0 else player.params.gravity_fall
	player.velocity += player.wind_force * delta
	player.velocity.y = minf(player.velocity.y + gravity_val * delta, 1350.0)
	player.move_and_slide()

	var lock_finished: bool = elapsed_time + TIME_EPSILON >= player.params.trick_lock_duration

	if player.is_on_floor() and not lock_finished:
		player.velocity.x *= player.params.trick_stumble_speed_mult
		player.add_momentum(-25.0)
		player.combo_multiplier = 1
		player.trigger_stumble_feedback()
		SignalBus.camera_shake_requested.emit(3.0, 0.10)
		state_machine.transition_to(StateMachine.STATE_RUN)
		return

	if lock_finished and not _completed:
		_completed = true
		player.air_dash_charges = 1
		player.register_trick(trick_name, player.params.trick_boost)
		player.trigger_visual_flash(UIKit.COLOR_AMBER)
		if player.is_on_floor():
			state_machine.transition_to(StateMachine.STATE_RUN)
		else:
			player.begin_fall_tracking()
			state_machine.transition_to(StateMachine.STATE_FALL)
