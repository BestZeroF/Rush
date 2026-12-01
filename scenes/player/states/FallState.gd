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
	player.was_on_downhill_slope = false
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

	if player.is_action_just_pressed_safe(&"jump") and player.can_trigger_contextual_air_trick():
		player.consume_jump_buffer()
		player.consume_vault_buffer()
		if state_machine.transition_to(StateMachine.STATE_TRICK, {"from_contextual_jump": true}):
			return

	if player.can_trigger_vault():
		if state_machine.transition_to(StateMachine.STATE_VAULT, player.build_vault_payload()):
			return

	var ledge_info: Dictionary = player.detect_grabbable_ledge()
	if bool(ledge_info.get("valid", false)):
		if state_machine.transition_to(StateMachine.STATE_LEDGE_GRAB, ledge_info):
			return

	if player.can_start_wall_run():
		if state_machine.transition_to(StateMachine.STATE_WALL_RUN, player.build_wall_run_payload()):
			return

	var input_dir: float = player.get_move_input_axis()
	if absf(input_dir) > 0.01:
		player.facing_dir = 1 if input_dir > 0.0 else -1
	var air_mult: float = player.get_air_speed_multiplier()
	var target_speed: float = player.get_current_max_speed() * air_mult
	if absf(input_dir) > 0.01:
		player.velocity.x = move_toward(player.velocity.x, input_dir * target_speed, AIR_ACCEL_RATE * delta)
	elif player.active_wind_zone_dir != 0:
		player.velocity.x = clampf(
			player.velocity.x + player.wind_force.x * delta,
			-player.params.speed_rush * 1.28,
			player.params.speed_rush * 1.28
		)

	if player.active_wind_zone_dir == 0:
		player.velocity += player.wind_force * delta
	var gravity_scale: float = 0.90 if (player.active_wind_zone_dir != 0 and player.active_wind_zone_dir == player.facing_dir) else 1.0
	if player.updraft_active_timer > 0.0:
		gravity_scale = 0.0
	player.velocity.y = minf(player.velocity.y + player.params.gravity_fall * gravity_scale * delta, MAX_FALL_SPEED)

	var pre_land_speed_x: float = player.velocity.x
	player.apply_corner_correction()
	player.move_and_slide()

	if player.is_on_floor():
		player.preserve_landing_horizontal_speed(pre_land_speed_x)
		var fall_height: float = maxf(0.0, player.global_position.y - player.fall_start_y)
		player.air_dash_charges = 1
		if fall_height > player.params.roll_min_fall_height:
			if player.is_roll_input_active():
				player.consume_roll_buffer()
				state_machine.transition_to(
					StateMachine.STATE_ROLL,
					{"from_high_fall": true, "fall_height": fall_height, "pre_land_speed_x": pre_land_speed_x}
				)
				return
			player.hard_landing_stun_timer = player.params.hard_landing_stun
			player.velocity.x *= 0.25
			player.add_momentum(-35.0)
			player.notify_hard_landing(fall_height)
			SignalBus.camera_shake_requested.emit(3.5, 0.10)
			state_machine.transition_to(StateMachine.STATE_RUN)
			return

		if player.roll_buffer_timer > 0.0:
			player.consume_roll_buffer()
			state_machine.transition_to(
				StateMachine.STATE_ROLL,
				{"from_high_fall": false, "fall_height": fall_height, "pre_land_speed_x": pre_land_speed_x}
			)
			return

		state_machine.transition_to(StateMachine.STATE_RUN, {"landing_speed_x": pre_land_speed_x})
		if player.jump_buffer_timer > 0.0:
			player.consume_jump_buffer()
			state_machine.transition_to(StateMachine.STATE_JUMP)
