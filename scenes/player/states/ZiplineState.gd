class_name ZiplineState
extends PlayerState

## Estado de tirolina: induce automáticamente estado Rush (>= 85 %), desplaza al corredor a
## velocidad Rush a lo largo del cable y registra cooldown de 0.25 s por instancia al soltar.

var zipline_instance_id: int = 0
var start_pos: Vector2 = Vector2.ZERO
var end_pos: Vector2 = Vector2.ZERO
var travel_dir: Vector2 = Vector2.RIGHT
var total_length: float = 1.0
var traveled_dist: float = 0.0


func enter(payload: Dictionary = {}) -> void:
	super.enter(payload)
	player.set_standing_hitbox()
	zipline_instance_id = int(payload.get("zipline_instance_id", 0))

	var start_var: Variant = payload.get("start_pos", player.global_position)
	start_pos = start_var as Vector2 if start_var is Vector2 else player.global_position
	var end_var: Variant = payload.get("end_pos", start_pos + Vector2(320.0, 64.0))
	end_pos = end_var as Vector2 if end_var is Vector2 else start_pos + Vector2(320.0, 64.0)

	var span: Vector2 = end_pos - start_pos
	total_length = maxf(span.length(), 1.0)
	travel_dir = span / total_length
	traveled_dist = clampf((player.global_position - start_pos).dot(travel_dir), 0.0, total_length)

	player.facing_dir = 1 if travel_dir.x >= 0.0 else -1
	player.set_momentum(maxf(player.momentum, player.params.rush_threshold))
	player.air_dash_charges = 1
	player.reset_fall_tracking()


func exit() -> void:
	if zipline_instance_id != 0:
		player.register_zipline_cooldown(zipline_instance_id, player.params.zipline_regrab_cooldown)


func physics_update(delta: float) -> void:
	super.physics_update(delta)

	traveled_dist += player.params.speed_rush * delta
	player.velocity = travel_dir * player.params.speed_rush
	player.global_position = start_pos + travel_dir * minf(traveled_dist, total_length)

	if player.jump_buffer_timer > 0.0 or player.is_action_just_pressed_safe(&"jump"):
		player.consume_jump_buffer()
		state_machine.transition_to(StateMachine.STATE_JUMP)
		return

	if traveled_dist >= total_length:
		player.begin_fall_tracking()
		state_machine.transition_to(StateMachine.STATE_FALL)
