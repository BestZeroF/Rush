class_name FallState
extends PlayerState

## Estado de caída con gravedad reforzada (2432 px/s²), salto coyote estricto (coyote_timer > 0),
## amortiguación mediante Roll (> 320 px) o penalización de aterrizaje duro (0.50 s).

const AIR_ACCEL_RATE: float = 1900.0
const MAX_FALL_SPEED: float = 1350.0


func can_exit_to(to_state: StringName) -> bool:
	if to_state == StateMachine.STATE_JUMP:
		return player.coyote_timer > 0.0
	return true


func enter(_payload: Dictionary = {}) -> void:
	super.enter(_payload)
	player.set_standing_hitbox()
	if not player.is_tracking_fall:
		player.begin_fall_tracking()


func physics_update(delta: float) -> void:
	super.physics_update(delta)
	player.fall_start_y = minf(player.fall_start_y, player.global_position.y)

	if player.jump_buffer_timer > 0.0 and player.coyote_timer > 0.0:
		player.consume_jump_buffer()
		if state_machine.transition_to(StateMachine.STATE_JUMP):
			return

	if player.is_action_just_pressed_safe(&"air_dash") and player.air_dash_charges > 0:
		if state_machine.transition_to(StateMachine.STATE_AIR_DASH):
			return

	if player.is_action_just_pressed_safe(&"trick"):
		if state_machine.transition_to(StateMachine.STATE_TRICK):
			return

	if player.can_trigger_vault():
		if state_machine.transition_to(StateMachine.STATE_VAULT, player.build_vault_payload()):
			return

	if player.can_start_wall_run():
		if state_machine.transition_to(StateMachine.STATE_WALL_RUN, player.build_wall_run_payload()):
			return

	var input_dir: float = player.get_move_input_axis()
	var target_speed: float = player.get_current_max_speed()
	if absf(input_dir) > 0.01:
		player.facing_dir = 1 if input_dir > 0.0 else -1
		player.velocity.x = move_toward(player.velocity.x, input_dir * target_speed, AIR_ACCEL_RATE * delta)

	player.velocity += player.wind_force * delta
	player.velocity.y = minf(player.velocity.y + player.params.gravity_fall * delta, MAX_FALL_SPEED)

	player.apply_corner_correction()
	player.move_and_slide()

	if player.is_on_floor():
		var fall_height: float = maxf(0.0, player.global_position.y - player.fall_start_y)
		player.air_dash_charges = 1
		if fall_height > player.params.roll_min_fall_height:
			if player.roll_buffer_timer > 0.0:
				player.consume_roll_buffer()
				state_machine.transition_to(
					StateMachine.STATE_ROLL,
					{"from_high_fall": true, "fall_height": fall_height}
				)
				return
			player.hard_landing_stun_timer = player.params.hard_landing_stun
			player.velocity.x *= 0.25
			player.add_momentum(-35.0)
			SignalBus.camera_shake_requested.emit(3.5, 0.10)
			state_machine.transition_to(StateMachine.STATE_RUN)
			return

		if player.roll_buffer_timer > 0.0:
			player.consume_roll_buffer()
			state_machine.transition_to(
				StateMachine.STATE_ROLL,
				{"from_high_fall": false, "fall_height": fall_height}
			)
			return

		state_machine.transition_to(StateMachine.STATE_RUN)
		if player.jump_buffer_timer > 0.0:
			player.consume_jump_buffer()
			state_machine.transition_to(StateMachine.STATE_JUMP)
