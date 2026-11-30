class_name RunState
extends PlayerState

## Estado de carrera sobre suelo: aceleración rápida (0.40 s), derrape corto al invertir sentido,
## tope de momentum de carrera sola en 65.0 % y detección de salto, deslizamiento, bóveda y salida a caída.

const SKID_DECEL_RATE: float = 3400.0
const STOP_DECEL_RATE: float = 2200.0
const RUN_MOMENTUM_GAIN_PER_SEC: float = 38.0
const FRONTAL_IMPACT_THRESHOLD: float = 220.0

var _had_frontal_impact: bool = false


func enter(_payload: Dictionary = {}) -> void:
	super.enter(_payload)
	_had_frontal_impact = false
	player.set_standing_hitbox()
	player.air_dash_charges = 1
	player.reset_fall_tracking()


func physics_update(delta: float) -> void:
	super.physics_update(delta)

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
	var prev_vx: float = player.velocity.x

	if absf(input_dir) > 0.01:
		var desired_dir: int = 1 if input_dir > 0.0 else -1
		var is_skidding: bool = (signf(input_dir) != signf(player.velocity.x)) and absf(player.velocity.x) > 120.0
		if is_skidding:
			player.velocity.x = move_toward(player.velocity.x, input_dir * target_speed, SKID_DECEL_RATE * delta)
			player.add_momentum(-16.0 * delta)
		else:
			var accel_rate: float = maxf(target_speed, player.params.speed_base) / maxf(player.params.run_accel_time, 0.01)
			player.velocity.x = move_toward(player.velocity.x, input_dir * target_speed, accel_rate * delta)
			if player.momentum < player.params.run_momentum_cap:
				var next_momentum: float = minf(player.momentum + RUN_MOMENTUM_GAIN_PER_SEC * delta, player.params.run_momentum_cap)
				player.set_momentum(next_momentum)
			else:
				player.apply_passive_momentum_decay(delta, false)
		player.facing_dir = desired_dir
	else:
		player.velocity.x = move_toward(player.velocity.x, 0.0, STOP_DECEL_RATE * delta)
		player.apply_passive_momentum_decay(delta, true)

	player.velocity.x += player.wind_force.x * delta
	player.velocity.y = minf(player.velocity.y + player.params.gravity_fall * delta, 600.0)

	if player.can_trigger_vault():
		var vault_payload: Dictionary = player.build_vault_payload()
		if state_machine.transition_to(StateMachine.STATE_VAULT, vault_payload):
			return

	if player.is_action_just_pressed_safe(&"slide_roll"):
		if state_machine.transition_to(StateMachine.STATE_SLIDE):
			return

	if player.jump_buffer_timer > 0.0:
		player.consume_jump_buffer()
		if state_machine.transition_to(StateMachine.STATE_JUMP):
			return

	player.move_and_slide()

	if player.is_on_wall() and absf(prev_vx) >= FRONTAL_IMPACT_THRESHOLD and absf(player.velocity.x) < 40.0:
		if not _had_frontal_impact:
			_had_frontal_impact = true
			player.add_momentum(-25.0)
	else:
		_had_frontal_impact = false

	if not player.is_on_floor():
		player.coyote_timer = player.params.coyote_time
		player.begin_fall_tracking()
		state_machine.transition_to(StateMachine.STATE_FALL)
