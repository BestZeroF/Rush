class_name LedgeGrabState
extends PlayerState

## Estado de agarre de cornisas (LedgeGrab): rescate fluido sin romper el flujo de speedrun.
## - Cooldown anti-reagarre de 0.25 s al salir o coronar.
## - Tiempo máximo colgado: 0.90 s (suelta automáticamente a Fall).
## - Bloqueado si el jugador mantiene slide_roll (abajo) intencionadamente.
## - Fast-mantle (0.16 s) al pulsar jump o mantener dirección frontal >= 0.08 s,
##   ledge-vault si pulsa jump + dirección frontal y kick-off si pulsa jump + dirección opuesta.

const MAX_HANG_TIME_SEC: float = 0.90
const LEDGE_REGRAB_COOLDOWN_SEC: float = 0.25
const MANTLE_DURATION_SEC: float = 0.16
const AUTO_MANTLE_HOLD_DELAY_SEC: float = 0.08

var wall_dir: int = 1
var hang_position: Vector2 = Vector2.ZERO
var mantle_position: Vector2 = Vector2.ZERO
var is_mantling: bool = false
var mantle_elapsed: float = 0.0

var _mantle_start_pos: Vector2 = Vector2.ZERO
var _mantle_finish_into_jump: bool = false
var _hold_toward_timer: float = 0.0


func can_enter_from(from_state: StringName) -> bool:
	if player.ledge_grab_cooldown > 0.0:
		return false
	if player.is_action_pressed_safe(&"slide_roll"):
		return false
	if from_state == StateMachine.STATE_JUMP and player.velocity.y < 0.0:
		return false
	return true


func enter(payload: Dictionary = {}) -> void:
	super.enter(payload)
	player.set_standing_hitbox()
	is_mantling = false
	mantle_elapsed = 0.0
	_mantle_finish_into_jump = false
	_hold_toward_timer = 0.0

	wall_dir = int(payload.get("wall_dir", player.facing_dir))
	if wall_dir == 0:
		wall_dir = 1
	player.facing_dir = wall_dir

	var hang_var: Variant = payload.get("hang_pos", player.global_position)
	hang_position = hang_var as Vector2 if hang_var is Vector2 else player.global_position

	var default_mantle: Vector2 = hang_position + Vector2(float(wall_dir) * 32.0, -45.0)
	var mantle_var: Variant = payload.get("mantle_pos", default_mantle)
	mantle_position = mantle_var as Vector2 if mantle_var is Vector2 else default_mantle

	player.global_position = hang_position
	player.velocity = Vector2.ZERO
	player.air_dash_charges = 1
	player.reset_fall_tracking()
	player.is_mantling_ledge = false
	player.ledge_mantle_progress = 0.0

	# Conserva fracción razonable del momentum previo (aterrizar limpio sigue siendo óptimo en Platino)
	player.set_momentum(maxf(player.momentum * 0.65, 25.0))


func exit() -> void:
	player.ledge_grab_cooldown = LEDGE_REGRAB_COOLDOWN_SEC
	player.is_mantling_ledge = false
	player.ledge_mantle_progress = 0.0
	is_mantling = false


func _begin_mantle(finish_into_jump: bool) -> void:
	is_mantling = true
	mantle_elapsed = 0.0
	_mantle_start_pos = player.global_position
	_mantle_finish_into_jump = finish_into_jump
	player.is_mantling_ledge = true
	player.ledge_mantle_progress = 0.0
	player.trigger_visual_flash(UIKit.COLOR_CYAN)


func physics_update(delta: float) -> void:
	super.physics_update(delta)

	if is_mantling:
		mantle_elapsed += delta
		var t: float = clampf(mantle_elapsed / MANTLE_DURATION_SEC, 0.0, 1.0)
		var eased: float = 1.0 - pow(1.0 - t, 2.0)
		var next_x: float = lerpf(_mantle_start_pos.x, mantle_position.x, eased)
		var next_y: float = lerpf(_mantle_start_pos.y, mantle_position.y, clampf(t * 1.25, 0.0, 1.0))
		player.global_position = Vector2(next_x, next_y)
		player.velocity = Vector2.ZERO
		player.ledge_mantle_progress = t

		if mantle_elapsed + TIME_EPSILON >= MANTLE_DURATION_SEC:
			player.global_position = mantle_position
			var launch_vx: float = maxf(player.get_current_max_speed(), player.params.speed_base * 1.05)
			if _mantle_finish_into_jump:
				var vault_vel: Vector2 = Vector2(float(wall_dir) * launch_vx, JumpState.BASE_JUMP_VELOCITY * 0.86)
				state_machine.transition_to(StateMachine.STATE_JUMP, {"custom_velocity": vault_vel})
			else:
				player.velocity = Vector2(float(wall_dir) * launch_vx, 120.0)
				player.move_and_slide()
				state_machine.transition_to(StateMachine.STATE_RUN)
		return

	# Colgado en cornisa
	player.global_position = hang_position
	player.velocity = Vector2.ZERO

	if player.is_action_just_pressed_safe(&"air_dash") and player.air_dash_charges > 0:
		if state_machine.transition_to(StateMachine.STATE_AIR_DASH):
			return

	if player.is_action_just_pressed_safe(&"slide_roll") or (elapsed_time + TIME_EPSILON >= MAX_HANG_TIME_SEC):
		player.begin_fall_tracking()
		state_machine.transition_to(StateMachine.STATE_FALL)
		return

	var input_dir: float = player.get_move_input_axis()
	var pressing_toward: bool = (input_dir * float(wall_dir)) > 0.15
	var pressing_away: bool = (input_dir * float(wall_dir)) < -0.15
	if pressing_toward:
		_hold_toward_timer += delta
	else:
		_hold_toward_timer = 0.0

	var wants_jump: bool = player.jump_buffer_timer > 0.0 or player.is_action_just_pressed_safe(&"jump")

	# Ledge kick-off hacia atrás/arriba
	if wants_jump and pressing_away:
		player.consume_jump_buffer()
		player.facing_dir = -wall_dir
		state_machine.transition_to(
			StateMachine.STATE_JUMP,
			{"wall_jump": true, "wall_normal_x": -float(wall_dir)}
		)
		return

	# Fast-mantle / Ledge-vault
	if wants_jump:
		player.consume_jump_buffer()
		_begin_mantle(pressing_toward)
		return

	if _hold_toward_timer + TIME_EPSILON >= AUTO_MANTLE_HOLD_DELAY_SEC:
		_begin_mantle(false)
