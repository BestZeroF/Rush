class_name RollState
extends PlayerState

## Estado de voltereta (hitbox 28x28): amortigua caídas > 320 px convirtiéndolas en +20 % momentum,
## permite salto solo en el último 30 % y encadena obligatoriamente a Slide si hay techo bajo al terminar.

const ROLL_DURATION_SEC: float = 0.36

var duration: float = ROLL_DURATION_SEC


func can_exit_to(to_state: StringName) -> bool:
	if to_state == StateMachine.STATE_JUMP:
		return (elapsed_time + TIME_EPSILON >= duration * 0.70) and (not player.is_ceiling_blocked())
	if to_state == StateMachine.STATE_RUN:
		return not player.is_ceiling_blocked()
	if to_state == StateMachine.STATE_SLIDE or to_state == StateMachine.STATE_FALL:
		return true
	return false


func enter(payload: Dictionary = {}) -> void:
	super.enter(payload)
	duration = maxf(float(payload.get("duration", ROLL_DURATION_SEC)), 0.05)
	player.set_crouching_hitbox()
	player.hard_landing_stun_timer = 0.0

	var from_high_fall: bool = bool(payload.get("from_high_fall", false))
	var fall_height: float = float(payload.get("fall_height", 0.0))
	if from_high_fall or fall_height > player.params.roll_min_fall_height:
		player.add_momentum(player.params.roll_boost)
		SignalBus.camera_shake_requested.emit(2.5, 0.10)

	var pre_land_speed_x: float = absf(float(payload.get("pre_land_speed_x", player.velocity.x)))
	var roll_speed: float = maxf(
		maxf(absf(player.velocity.x), pre_land_speed_x),
		maxf(player.get_current_max_speed() * 1.02, player.params.speed_base)
	)
	player.velocity.x = float(player.facing_dir) * minf(roll_speed, player.params.speed_rush * 1.08)
	player.reset_fall_tracking()


func physics_update(delta: float) -> void:
	super.physics_update(delta)

	var pre_roll_vx: float = player.velocity.x
	player.velocity.y = minf(player.velocity.y + player.params.gravity_fall * delta, 600.0)
	player.apply_corner_correction()
	player.move_and_slide()
	if player.is_on_floor():
		player.preserve_landing_horizontal_speed(pre_roll_vx)

	if not player.is_on_floor():
		player.begin_fall_tracking()
		state_machine.transition_to(StateMachine.STATE_FALL)
		return

	if player.jump_buffer_timer > 0.0 and can_exit_to(StateMachine.STATE_JUMP):
		player.consume_jump_buffer()
		if state_machine.transition_to(StateMachine.STATE_JUMP):
			return

	if elapsed_time + TIME_EPSILON >= duration:
		if player.is_ceiling_blocked():
			state_machine.transition_to(StateMachine.STATE_SLIDE)
		else:
			state_machine.transition_to(StateMachine.STATE_RUN)
