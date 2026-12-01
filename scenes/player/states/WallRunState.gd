class_name WallRunState
extends PlayerState

## Estado de carrera mural: límite estricto de 1.10 s en pared seca o 0.75 s en pared húmeda,
## con salida automática a Fall al agotar el tiempo, wall-jump al lado opuesto o AirDash.

var wall_side: int = 1
var wall_normal_x: float = -1.0
var is_wet: bool = false
var max_duration: float = 1.10
var _require_wall_contact: bool = false
var _entry_speed_x: float = 0.0


func enter(payload: Dictionary = {}) -> void:
	super.enter(payload)
	player.restore_pre_impact_speed_if_in_grace()
	player.set_standing_hitbox()
	wall_side = int(payload.get("wall_side", player.facing_dir))
	if wall_side == 0:
		wall_side = 1
	wall_normal_x = -float(wall_side)
	is_wet = bool(payload.get("is_wet", false))
	max_duration = player.params.wall_run_wet_time if is_wet else player.params.wall_run_dry_time
	_require_wall_contact = bool(payload.get("require_wall_contact", false))
	_entry_speed_x = clampf(
		maxf(absf(player.velocity.x), absf(player.pre_move_speed_x)),
		player.params.speed_base,
		player.params.speed_rush
	)

	player.air_dash_charges = 1
	player.velocity.y = minf(player.velocity.y, -110.0)
	player.reset_fall_tracking()


func physics_update(delta: float) -> void:
	super.physics_update(delta)

	if elapsed_time + TIME_EPSILON >= max_duration:
		player.begin_fall_tracking()
		state_machine.transition_to(StateMachine.STATE_FALL)
		return

	if player.jump_buffer_timer > 0.0:
		player.consume_jump_buffer()
		player.add_momentum(10.0)
		state_machine.transition_to(
			StateMachine.STATE_JUMP,
			{
				"wall_jump": true,
				"wall_normal_x": wall_normal_x,
				"wall_entry_speed": _entry_speed_x,
			}
		)
		return

	if player.is_action_just_pressed_safe(&"air_dash") and player.air_dash_charges > 0:
		player.facing_dir = 1 if wall_normal_x >= 0.0 else -1
		if state_machine.transition_to(StateMachine.STATE_AIR_DASH):
			return

	var target_slide_vy: float = 145.0 if is_wet else 65.0
	player.velocity.x = float(wall_side) * 40.0
	player.velocity.y = move_toward(player.velocity.y, target_slide_vy, 520.0 * delta)
	player.move_and_slide()

	if player.is_on_floor():
		state_machine.transition_to(StateMachine.STATE_RUN)
		return

	if _require_wall_contact and not player.is_wall_detected(wall_side):
		player.begin_fall_tracking()
		state_machine.transition_to(StateMachine.STATE_FALL)
