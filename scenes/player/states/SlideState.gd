class_name SlideState
extends PlayerState

## Estado de deslizamiento bajo (hitbox 28x28): acelera y otorga +10 % en pendientes descendentes.
## Regla anti-bloqueo: prohíbe salir a Run o Jump mientras CeilingCheck detecte techo bajo.

const MIN_SLIDE_DURATION: float = 0.22
const MAX_FLAT_SLIDE_DURATION: float = 0.75
const FLAT_FRICTION: float = 520.0
const VENT_MIN_SPEED: float = 280.0
const SLOPE_ACCEL: float = 460.0

var _slope_boost_awarded: bool = false


func can_exit_to(to_state: StringName) -> bool:
	if to_state == StateMachine.STATE_RUN or to_state == StateMachine.STATE_JUMP:
		return not player.is_ceiling_blocked()
	if to_state == StateMachine.STATE_FALL:
		return true
	return false


func enter(_payload: Dictionary = {}) -> void:
	super.enter(_payload)
	_slope_boost_awarded = false
	player.set_crouching_hitbox()
	var start_speed: float = maxf(absf(player.velocity.x), player.get_current_max_speed() * 1.04)
	player.velocity.x = float(player.facing_dir) * start_speed


func physics_update(delta: float) -> void:
	super.physics_update(delta)

	var floor_normal: Vector2 = player.get_floor_normal()
	var on_down_slope: bool = player.is_on_floor() and (floor_normal.x * float(player.facing_dir) > 0.12)
	var ceiling_blocked: bool = player.is_ceiling_blocked()

	if on_down_slope:
		var boosted_speed: float = minf(absf(player.velocity.x) + SLOPE_ACCEL * delta, player.params.speed_rush * 1.12)
		player.velocity.x = float(player.facing_dir) * boosted_speed
		if not _slope_boost_awarded:
			_slope_boost_awarded = true
			player.add_momentum(player.params.slide_slope_boost)
	else:
		var floor_target: float = float(player.facing_dir) * VENT_MIN_SPEED if ceiling_blocked else 0.0
		player.velocity.x = move_toward(player.velocity.x, floor_target, FLAT_FRICTION * delta)

	player.velocity.y = minf(player.velocity.y + player.params.gravity_fall * delta, 600.0)
	player.move_and_slide()

	if not player.is_on_floor():
		player.begin_fall_tracking()
		state_machine.transition_to(StateMachine.STATE_FALL)
		return

	if player.jump_buffer_timer > 0.0 and not ceiling_blocked:
		player.consume_jump_buffer()
		if state_machine.transition_to(StateMachine.STATE_JUMP, {"slide_jump": true}):
			return

	if not ceiling_blocked:
		var holding_slide: bool = player.is_action_pressed_safe(&"slide_roll")
		var timed_out: bool = (not on_down_slope) and (elapsed_time + TIME_EPSILON >= MAX_FLAT_SLIDE_DURATION)
		var released_after_min: bool = (not holding_slide) and (elapsed_time + TIME_EPSILON >= MIN_SLIDE_DURATION)
		if timed_out or released_after_min:
			state_machine.transition_to(StateMachine.STATE_RUN)
