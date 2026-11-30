class_name BarSwingState
extends PlayerState

## Estado de balanceo en barra: péndulo dinámico con liberación óptima en cuadrante ascendente
## (`bar_spin` +18 % momentum y altura extra) y cooldown estricto de 0.25 s por instancia al salir.

const MAX_SWING_ANGLE: float = 1.45
const MAX_ANGULAR_VELOCITY: float = 8.5

var bar_instance_id: int = 0
var pivot_position: Vector2 = Vector2.ZERO
var rope_length: float = 56.0
var swing_angle: float = 0.0
var angular_velocity: float = 0.0


func enter(payload: Dictionary = {}) -> void:
	super.enter(payload)
	player.set_standing_hitbox()
	bar_instance_id = int(payload.get("bar_instance_id", 0))
	var pivot_var: Variant = payload.get("pivot_position", player.global_position + Vector2(0.0, -56.0))
	pivot_position = pivot_var as Vector2 if pivot_var is Vector2 else player.global_position + Vector2(0.0, -56.0)
	rope_length = maxf(float(payload.get("rope_length", 56.0)), 24.0)

	var rel: Vector2 = player.global_position - pivot_position
	if rel.length_squared() < 1.0:
		swing_angle = -0.35 * float(player.facing_dir)
	else:
		swing_angle = clampf(atan2(rel.x, maxf(rel.y, 1.0)), -MAX_SWING_ANGLE, MAX_SWING_ANGLE)

	var incoming_omega: float = player.velocity.x / rope_length
	if absf(incoming_omega) < 2.2:
		incoming_omega = float(player.facing_dir) * 4.2
	angular_velocity = clampf(incoming_omega, -MAX_ANGULAR_VELOCITY, MAX_ANGULAR_VELOCITY)

	player.air_dash_charges = 1
	player.reset_fall_tracking()


func exit() -> void:
	if bar_instance_id != 0:
		player.register_bar_cooldown(bar_instance_id, player.params.bar_regrab_cooldown)


func is_in_optimal_release_quadrant() -> bool:
	if player.facing_dir > 0:
		return angular_velocity > 0.0 and swing_angle >= 0.15
	return angular_velocity < 0.0 and swing_angle <= -0.15


func physics_update(delta: float) -> void:
	super.physics_update(delta)

	var input_dir: float = player.get_move_input_axis()
	if absf(input_dir) > 0.01:
		player.facing_dir = 1 if input_dir > 0.0 else -1

	var gravity_term: float = -(player.params.gravity_rise / rope_length) * sin(swing_angle)
	var pump_term: float = input_dir * 4.8
	angular_velocity = clampf(angular_velocity + (gravity_term + pump_term) * delta, -MAX_ANGULAR_VELOCITY, MAX_ANGULAR_VELOCITY)
	swing_angle = clampf(swing_angle + angular_velocity * delta, -MAX_SWING_ANGLE, MAX_SWING_ANGLE)

	player.global_position = pivot_position + Vector2(sin(swing_angle), cos(swing_angle)) * rope_length
	var tangent_vel: Vector2 = Vector2(cos(swing_angle), -sin(swing_angle)) * (angular_velocity * rope_length)
	player.velocity = tangent_vel

	if player.jump_buffer_timer > 0.0 or player.is_action_just_pressed_safe(&"jump"):
		player.consume_jump_buffer()
		if is_in_optimal_release_quadrant():
			player.register_trick("bar_spin", player.params.bar_swing_boost)
			player.trigger_visual_flash(UIKit.COLOR_CYAN)
			SignalBus.camera_shake_requested.emit(2.5, 0.10)
			state_machine.transition_to(StateMachine.STATE_JUMP, {"bar_spin": true})
		else:
			state_machine.transition_to(StateMachine.STATE_JUMP)
		return

	if player.is_action_just_pressed_safe(&"slide_roll"):
		player.begin_fall_tracking()
		state_machine.transition_to(StateMachine.STATE_FALL)
