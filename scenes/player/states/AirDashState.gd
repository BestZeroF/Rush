class_name AirDashState
extends PlayerState

## Estado de impulso aéreo: consume 1 carga de air_dash_charges, dura exactamente 0.18 s sin gravedad
## a velocidad Rush (864 px/s). Prohibido cancelar a Trick.


func can_enter_from(_from_state: StringName) -> bool:
	return player.air_dash_charges > 0


func enter(_payload: Dictionary = {}) -> void:
	super.enter(_payload)
	player.set_standing_hitbox()
	player.air_dash_charges = maxi(player.air_dash_charges - 1, 0)

	var input_dir: float = player.get_move_input_axis()
	if absf(input_dir) > 0.01:
		player.facing_dir = 1 if input_dir > 0.0 else -1

	player.velocity = Vector2(float(player.facing_dir) * player.params.speed_rush, 0.0)
	player.reset_fall_tracking()
	SignalBus.camera_shake_requested.emit(2.5, 0.10)


func physics_update(delta: float) -> void:
	super.physics_update(delta)

	player.velocity = Vector2(float(player.facing_dir) * player.params.speed_rush, 0.0)
	player.move_and_slide()

	if player.can_start_wall_run():
		if state_machine.transition_to(StateMachine.STATE_WALL_RUN, player.build_wall_run_payload()):
			return

	if elapsed_time + TIME_EPSILON >= player.params.air_dash_duration:
		if player.is_on_floor():
			state_machine.transition_to(StateMachine.STATE_RUN)
		else:
			player.begin_fall_tracking()
			state_machine.transition_to(StateMachine.STATE_FALL)
