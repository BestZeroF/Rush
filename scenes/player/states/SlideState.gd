class_name SlideState
extends PlayerState

## Estado de deslizamiento bajo (hitbox 28x28):
## - Al entrar con velocidad >= 85 % speed_base otorga burst inicial (+8 % hasta speed_rush).
## - En plano preserva >= 96 % de la velocidad de entrada durante los primeros 0.65 s (sin frenado punitivo).
## - Bajo techo bajo (is_ceiling_blocked() == true) fija suelo mínimo max(entry_speed * 0.92, speed_base)
##   y suspende la pérdida pasiva de momentum.
## - En pendiente descendente acelera agresivamente hacia speed_rush (864 px/s) y suma +10 % momentum.
## - Regla anti-bloqueo: prohíbe salir a Run o Jump mientras CeilingCheck detecte techo bajo.

const MIN_SLIDE_DURATION: float = 0.22
const FLAT_INERTIA_WINDOW_SEC: float = 0.65
const MAX_FLAT_SLIDE_DURATION: float = 0.90
const EARLY_FLAT_FRICTION: float = 40.0
const LATE_FLAT_FRICTION: float = 380.0
const SLOPE_ACCEL: float = 640.0
const SLOPE_MOMENTUM_GAIN_PER_SEC: float = 12.0
const SLOPE_MOMENTUM_CAP: float = 95.0
const SLOPE_EXIT_BOOST_SEC: float = 0.45

var entry_speed: float = 480.0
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
	if player.floor_snap_disabled_ticks == 0:
		player.floor_snap_length = PlayerController.GROUND_FLOOR_SNAP_LENGTH

	var current_vx: float = absf(player.velocity.x)
	var start_speed: float = maxf(current_vx, player.get_current_max_speed())
	if current_vx >= player.params.speed_base * 0.85:
		start_speed = minf(maxf(current_vx * 1.08, player.get_current_max_speed()), player.params.speed_rush)
	else:
		start_speed = minf(maxf(start_speed, player.params.speed_base), player.params.speed_rush)

	entry_speed = start_speed
	player.velocity.x = float(player.facing_dir) * start_speed


func physics_update(delta: float) -> void:
	super.physics_update(delta)

	if player.floor_snap_disabled_ticks == 0:
		player.floor_snap_length = PlayerController.GROUND_FLOOR_SNAP_LENGTH

	var on_down_slope: bool = player.is_on_downhill_slope()
	var prev_down_slope: bool = player.was_on_downhill_slope
	var ceiling_blocked: bool = player.is_ceiling_blocked()

	if on_down_slope:
		var boosted_speed: float = minf(absf(player.velocity.x) + SLOPE_ACCEL * delta, player.params.speed_rush)
		entry_speed = maxf(entry_speed, boosted_speed)
		player.velocity.x = float(player.facing_dir) * boosted_speed
		player.register_slope_exit_boost(boosted_speed, SLOPE_EXIT_BOOST_SEC)
		if not _slope_boost_awarded:
			_slope_boost_awarded = true
			player.add_momentum(player.params.slide_slope_boost)
		if player.momentum < SLOPE_MOMENTUM_CAP:
			player.set_momentum(minf(player.momentum + SLOPE_MOMENTUM_GAIN_PER_SEC * delta, SLOPE_MOMENTUM_CAP))
	elif ceiling_blocked:
		# Suelo de velocidad garantizado bajo conductos/túneles sin drenaje de momentum
		var tunnel_floor: float = maxf(entry_speed * 0.92, player.params.speed_base)
		var next_speed: float = maxf(
			move_toward(absf(player.velocity.x), tunnel_floor, EARLY_FLAT_FRICTION * delta),
			tunnel_floor
		)
		player.velocity.x = float(player.facing_dir) * next_speed
	elif player.slope_exit_boost_timer > 0.0:
		# Impulso de salida de rampa: conserva >= 98 % de la velocidad acumulada durante 0.45 s
		var exit_floor: float = maxf(entry_speed, player.get_slope_exit_saved_speed()) * 0.98
		var next_speed: float = maxf(absf(player.velocity.x), exit_floor)
		player.velocity.x = float(player.facing_dir) * minf(next_speed, player.params.speed_rush)
	else:
		if elapsed_time <= FLAT_INERTIA_WINDOW_SEC:
			var inertia_floor: float = entry_speed * 0.96
			var next_speed: float = maxf(
				move_toward(absf(player.velocity.x), inertia_floor, EARLY_FLAT_FRICTION * delta),
				inertia_floor
			)
			player.velocity.x = float(player.facing_dir) * next_speed
		else:
			var target_late: float = player.params.speed_base * 0.85
			var next_speed: float = move_toward(absf(player.velocity.x), target_late, LATE_FLAT_FRICTION * delta)
			player.velocity.x = float(player.facing_dir) * next_speed

	var pre_vx: float = player.velocity.x
	player.velocity.y = minf(player.velocity.y + player.params.gravity_fall * delta, 600.0)
	player.move_and_slide()

	var now_down_slope: bool = player.is_on_downhill_slope()
	if (prev_down_slope or on_down_slope) and player.is_on_floor() and not now_down_slope:
		var restored_vx: float = minf(maxf(absf(player.velocity.x), absf(pre_vx)), player.params.speed_rush)
		player.velocity.x = float(player.facing_dir) * restored_vx
		entry_speed = maxf(entry_speed, restored_vx)
		player.register_slope_exit_boost(restored_vx, SLOPE_EXIT_BOOST_SEC)
	player.was_on_downhill_slope = now_down_slope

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
