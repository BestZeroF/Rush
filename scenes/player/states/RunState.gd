class_name RunState
extends PlayerState

## Estado de carrera sobre suelo: aceleración rápida (0.40 s), derrape corto al invertir sentido,
## tope de momentum de carrera sola en 65.0 % y detección de salto, deslizamiento, bóveda y salida a caída.

const SKID_DECEL_RATE: float = 3400.0
const STOP_DECEL_RATE: float = 2200.0
const RUN_MOMENTUM_GAIN_PER_SEC: float = 38.0
const DOWNHILL_MOMENTUM_GAIN_PER_SEC: float = 18.0
const DOWNHILL_MOMENTUM_CAP: float = 92.0
const DOWNHILL_ACCEL_BONUS: float = 420.0
const FRONTAL_IMPACT_THRESHOLD: float = 220.0

var _had_frontal_impact: bool = false
var _landing_seam_grace_timer: float = 0.0


func enter(payload: Dictionary = {}) -> void:
	super.enter(payload)
	_had_frontal_impact = false
	_landing_seam_grace_timer = 0.0
	player.set_standing_hitbox()
	if player.floor_snap_disabled_ticks == 0:
		player.floor_snap_length = PlayerController.GROUND_FLOOR_SNAP_LENGTH
	player.air_dash_charges = 1
	player.reset_fall_tracking()
	if player.hard_landing_stun_timer <= 0.0 and payload.has("landing_speed_x"):
		var land_vx: float = float(payload.get("landing_speed_x", 0.0))
		player.preserve_landing_horizontal_speed(land_vx)
		_landing_seam_grace_timer = 0.08


func physics_update(delta: float) -> void:
	super.physics_update(delta)
	_landing_seam_grace_timer = maxf(_landing_seam_grace_timer - delta, 0.0)

	if player.floor_snap_disabled_ticks == 0:
		player.floor_snap_length = PlayerController.GROUND_FLOOR_SNAP_LENGTH

	if player.hard_landing_stun_timer > 0.0:
		player.velocity.x = move_toward(player.velocity.x, 0.0, STOP_DECEL_RATE * delta)
		player.velocity.y = minf(player.velocity.y + player.params.gravity_fall * delta, 600.0)
		player.move_and_slide()
		if not player.is_on_floor():
			player.coyote_timer = player.params.coyote_time
			player.begin_fall_tracking()
			state_machine.transition_to(StateMachine.STATE_FALL)
		return

	var input_dir: float = player.get_move_input_axis()
	var target_speed: float = player.get_current_max_speed()
	var in_wall_grace: bool = player.wall_impact_grace_timer > 0.0
	var on_downhill: bool = player.is_on_downhill_slope()
	var prev_downhill: bool = player.was_on_downhill_slope

	if absf(input_dir) > 0.01:
		var desired_dir: int = 1 if input_dir > 0.0 else -1
		var is_skidding: bool = (signf(input_dir) != signf(player.velocity.x)) and absf(player.velocity.x) > 120.0
		if is_skidding:
			player.velocity.x = move_toward(player.velocity.x, input_dir * target_speed, SKID_DECEL_RATE * delta)
			player.add_momentum(-16.0 * delta)
		elif on_downhill:
			# En bajada: jamás recortar velocidad por debajo de la previa y ganar momentum continuo hasta 92 %
			var preserved_speed: float = maxf(absf(player.velocity.x), target_speed)
			var next_downhill_speed: float = minf(preserved_speed + DOWNHILL_ACCEL_BONUS * delta, player.params.speed_rush)
			player.velocity.x = float(desired_dir) * next_downhill_speed
			player.register_slope_exit_boost(next_downhill_speed, 0.45)
			if not in_wall_grace and not _had_frontal_impact:
				if player.momentum < DOWNHILL_MOMENTUM_CAP:
					var next_down_mom: float = minf(player.momentum + DOWNHILL_MOMENTUM_GAIN_PER_SEC * delta, DOWNHILL_MOMENTUM_CAP)
					player.set_momentum(next_down_mom)
		else:
			var effective_target: float = target_speed
			if player.slope_exit_boost_timer > 0.0:
				effective_target = maxf(effective_target, player.get_slope_exit_saved_speed() * 0.98)
			var accel_rate: float = maxf(effective_target, player.params.speed_base) / maxf(player.params.run_accel_time, 0.01)
			if absf(player.velocity.x) > effective_target and player.slope_exit_boost_timer > 0.0:
				player.velocity.x = float(desired_dir) * maxf(absf(player.velocity.x), effective_target)
			else:
				player.velocity.x = move_toward(player.velocity.x, input_dir * effective_target, accel_rate * delta)
			if not in_wall_grace and not _had_frontal_impact:
				if player.momentum < player.params.run_momentum_cap:
					var next_momentum: float = minf(player.momentum + RUN_MOMENTUM_GAIN_PER_SEC * delta, player.params.run_momentum_cap)
					player.set_momentum(next_momentum)
				elif player.slope_exit_boost_timer <= 0.0 and not prev_downhill:
					player.apply_passive_momentum_decay(delta, false)
		player.facing_dir = desired_dir
	else:
		player.velocity.x = move_toward(player.velocity.x, 0.0, STOP_DECEL_RATE * delta)
		if not in_wall_grace and not on_downhill:
			player.apply_passive_momentum_decay(delta, true)

	if player.active_wind_zone_dir == 0:
		player.velocity.x += player.wind_force.x * delta
	player.velocity.y = minf(player.velocity.y + player.params.gravity_fall * delta, 600.0)

	if player.can_trigger_vault():
		player.restore_pre_impact_speed_if_in_grace()
		var vault_payload: Dictionary = player.build_vault_payload()
		if state_machine.transition_to(StateMachine.STATE_VAULT, vault_payload):
			return

	if player.is_action_just_pressed_safe(&"slide_roll"):
		player.restore_pre_impact_speed_if_in_grace()
		if state_machine.transition_to(StateMachine.STATE_SLIDE):
			return

	if player.jump_buffer_timer > 0.0:
		player.consume_jump_buffer()
		player.restore_pre_impact_speed_if_in_grace()
		if state_machine.transition_to(StateMachine.STATE_JUMP):
			return

	player.pre_move_speed_x = player.velocity.x
	player.apply_corner_correction()
	player.move_and_slide()

	var now_downhill: bool = player.is_on_downhill_slope()
	var crossed_slope_vertex: bool = (prev_downhill or on_downhill) and player.is_on_floor() and not now_downhill
	if crossed_slope_vertex and absf(player.pre_move_speed_x) > 40.0:
		var restored_vx: float = minf(
			maxf(absf(player.velocity.x), absf(player.pre_move_speed_x)),
			player.params.speed_rush
		)
		player.velocity.x = float(player.facing_dir) * restored_vx
		player.register_slope_exit_boost(restored_vx, 0.45)

	player.was_on_downhill_slope = now_downhill

	var blocked_on_wall: bool = (
		player.is_on_wall()
		and absf(player.velocity.x) < 40.0
		and not on_downhill
		and not prev_downhill
		and not crossed_slope_vertex
		and _landing_seam_grace_timer <= 0.0
	)
	if blocked_on_wall:
		if not _had_frontal_impact:
			if player.wall_impact_grace_timer <= 0.0:
				if absf(player.pre_move_speed_x) >= FRONTAL_IMPACT_THRESHOLD:
					player.begin_wall_impact_grace(player.pre_move_speed_x, player.momentum)
					player.wall_impact_grace_timer = delta
			else:
				player.wall_impact_grace_timer += delta
				if player.wall_impact_grace_timer >= PlayerController.WALL_IMPACT_GRACE_SEC:
					_had_frontal_impact = true
					player.add_momentum(-25.0)
					player.clear_wall_impact_grace()
	else:
		if player.wall_impact_grace_timer > 0.0 and player.wall_impact_grace_timer < PlayerController.WALL_IMPACT_GRACE_SEC:
			if absf(input_dir) > 0.01 and signf(input_dir) == signf(player._saved_wall_grace_speed_x):
				player.restore_pre_impact_speed_if_in_grace()
			else:
				player.clear_wall_impact_grace()
		else:
			player.clear_wall_impact_grace()
		_had_frontal_impact = false

	if not player.is_on_floor():
		player.coyote_timer = player.params.coyote_time
		player.begin_fall_tracking()
		state_machine.transition_to(StateMachine.STATE_FALL)
