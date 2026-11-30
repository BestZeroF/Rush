class_name JumpState
extends PlayerState

## Estado de salto ascendente: desactiva floor_snap_length durante exactamente 1 tick físico,
## soporta altura variable, slide-jump, wall-jump, bar_spin y corrección de esquinas (5 px).

const BASE_JUMP_VELOCITY: float = -745.0
const AIR_ACCEL_RATE: float = 2100.0


func enter(payload: Dictionary = {}) -> void:
	super.enter(payload)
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
		var launch_speed: float = maxf(player.get_current_max_speed(), player.params.speed_base * 1.08)
		player.velocity.x = wall_normal_x * launch_speed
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


func physics_update(delta: float) -> void:
	super.physics_update(delta)

	var input_dir: float = player.get_move_input_axis()
	var target_speed: float = player.get_current_max_speed()
	if absf(input_dir) > 0.01:
		player.facing_dir = 1 if input_dir > 0.0 else -1
		player.velocity.x = move_toward(player.velocity.x, input_dir * target_speed, AIR_ACCEL_RATE * delta)

	if player.is_action_just_released_safe(&"jump") and player.velocity.y < -180.0:
		player.velocity.y *= 0.50

	player.velocity += player.wind_force * delta
	player.velocity.y += player.params.gravity_rise * delta

	if player.is_action_just_pressed_safe(&"air_dash") and player.air_dash_charges > 0:
		if state_machine.transition_to(StateMachine.STATE_AIR_DASH):
			return

	if player.is_action_just_pressed_safe(&"trick"):
		if state_machine.transition_to(StateMachine.STATE_TRICK):
			return

	if elapsed_time >= 0.06 and player.can_start_wall_run():
		if state_machine.transition_to(StateMachine.STATE_WALL_RUN, player.build_wall_run_payload()):
			return

	player.apply_corner_correction()
	player.move_and_slide()

	if player.is_on_floor() and player.velocity.y >= 0.0:
		player.air_dash_charges = 1
		if player.roll_buffer_timer > 0.0:
			player.consume_roll_buffer()
			state_machine.transition_to(StateMachine.STATE_ROLL, {"from_high_fall": false, "fall_height": 0.0})
		else:
			state_machine.transition_to(StateMachine.STATE_RUN)
		return

	if player.velocity.y >= 0.0:
		player.begin_fall_tracking()
		state_machine.transition_to(StateMachine.STATE_FALL)
