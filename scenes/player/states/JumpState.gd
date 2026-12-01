class_name JumpState
extends PlayerState

## Estado de salto ascendente: desactiva floor_snap_length durante exactamente 1 tick físico,
## soporta altura variable, slide-jump, wall-jump, bar_spin y corrección de esquinas (5 px).

const BASE_JUMP_VELOCITY: float = -745.0
const AIR_ACCEL_RATE: float = 2100.0


func enter(payload: Dictionary = {}) -> void:
	super.enter(payload)
	player.restore_pre_impact_speed_if_in_grace()
	player.set_standing_hitbox()
	player.disable_floor_snap_for_one_tick()
	player.coyote_timer = 0.0

	var is_slide_jump: bool = bool(payload.get("slide_jump", false))
	var is_wall_jump: bool = bool(payload.get("wall_jump", false))
	var is_bar_spin: bool = bool(payload.get("bar_spin", false))

	if payload.has("custom_velocity") and payload["custom_velocity"] is Vector2:
		player.velocity = payload["custom_velocity"] as Vector2
	elif is_wall_jump:
		var wall_normal_x: float = float(payload.get("wall_normal_x", -float(player.facing_dir)))
		player.facing_dir = 1 if wall_normal_x >= 0.0 else -1
		var entry_speed: float = float(payload.get("wall_entry_speed", 0.0))
		var launch_speed: float = maxf(
			maxf(player.get_current_max_speed(), entry_speed),
			player.params.speed_base * 1.08
		)
		player.velocity.x = wall_normal_x * minf(launch_speed, player.params.speed_rush)
		player.velocity.y = BASE_JUMP_VELOCITY * 0.98
	elif is_bar_spin:
		var spin_speed: float = maxf(absf(player.velocity.x), player.get_current_max_speed() * 1.08)
		player.velocity.x = float(player.facing_dir) * spin_speed
		player.velocity.y = BASE_JUMP_VELOCITY * 1.16
	elif is_slide_jump:
		var slide_boost_speed: float = maxf(absf(player.velocity.x) * 1.08, player.get_current_max_speed() * 1.12)
		slide_boost_speed = minf(slide_boost_speed, player.params.speed_rush * 1.12)
		player.velocity.x = float(player.facing_dir) * slide_boost_speed
		player.velocity.y = BASE_JUMP_VELOCITY * 0.96
	else:
		player.velocity.y = BASE_JUMP_VELOCITY

	if player.active_wind_zone_dir != 0 and player.active_wind_zone_dir == player.facing_dir:
		player.velocity.y *= 1.04


func physics_update(delta: float) -> void:
	super.physics_update(delta)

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

	if player.is_action_just_released_safe(&"jump") and player.velocity.y < -180.0:
		player.velocity.y *= 0.50

	if player.active_wind_zone_dir == 0:
		player.velocity += player.wind_force * delta
	var gravity_scale: float = 0.90 if (player.active_wind_zone_dir != 0 and player.active_wind_zone_dir == player.facing_dir) else 1.0
	if player.updraft_active_timer > 0.0:
		gravity_scale = 0.0
	player.velocity.y += player.params.gravity_rise * gravity_scale * delta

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

	if player.velocity.y >= 0.0:
		var ledge_info: Dictionary = player.detect_grabbable_ledge()
		if bool(ledge_info.get("valid", false)):
			if state_machine.transition_to(StateMachine.STATE_LEDGE_GRAB, ledge_info):
				return

	if elapsed_time >= 0.06 and player.can_start_wall_run():
		if state_machine.transition_to(StateMachine.STATE_WALL_RUN, player.build_wall_run_payload()):
			return

	var pre_land_speed_x: float = player.velocity.x
	player.apply_corner_correction()
	player.move_and_slide()

	if player.is_on_floor() and player.velocity.y >= 0.0:
		player.preserve_landing_horizontal_speed(pre_land_speed_x)
		player.air_dash_charges = 1
		if player.roll_buffer_timer > 0.0:
			player.consume_roll_buffer()
			state_machine.transition_to(
				StateMachine.STATE_ROLL,
				{"from_high_fall": false, "fall_height": 0.0, "pre_land_speed_x": pre_land_speed_x}
			)
		else:
			state_machine.transition_to(StateMachine.STATE_RUN, {"landing_speed_x": pre_land_speed_x})
		return

	if player.velocity.y >= 0.0:
		player.begin_fall_tracking()
		state_machine.transition_to(StateMachine.STATE_FALL)
