class_name ZiplineState
extends PlayerState

## Estado de tirolina: induce automáticamente estado Rush (>= 85 %), ancla las manos del corredor
## exactamente en el cable/polea usando ZIPLINE_HAND_OFFSET_Y (74 px), sincroniza la polea en cada tick
## y registra cooldown de 0.25 s por instancia al soltar.

const ZIPLINE_HAND_OFFSET_Y: float = PlayerController.ZIPLINE_HAND_OFFSET_Y

var zipline_instance_id: int = 0
var start_pos: Vector2 = Vector2.ZERO
var end_pos: Vector2 = Vector2.ZERO
var travel_dir: Vector2 = Vector2.RIGHT
var total_length: float = 1.0
var traveled_dist: float = 0.0
var current_cable_world_pos: Vector2 = Vector2.ZERO
var _zipline_node: Node2D = null


func enter(payload: Dictionary = {}) -> void:
	super.enter(payload)
	player.set_standing_hitbox()
	zipline_instance_id = int(payload.get("zipline_instance_id", 0))
	var zip_var: Variant = payload.get("zipline_node", null)
	_zipline_node = zip_var as Node2D if zip_var is Node2D else null

	var start_var: Variant = payload.get("start_pos", player.global_position)
	start_pos = start_var as Vector2 if start_var is Vector2 else player.global_position
	var end_var: Variant = payload.get("end_pos", start_pos + Vector2(320.0, 64.0))
	end_pos = end_var as Vector2 if end_var is Vector2 else start_pos + Vector2(320.0, 64.0)

	var span: Vector2 = end_pos - start_pos
	total_length = maxf(span.length(), 1.0)
	travel_dir = span / total_length

	var hand_anchor_pos: Vector2 = player.global_position - Vector2(0.0, ZIPLINE_HAND_OFFSET_Y)
	traveled_dist = clampf((hand_anchor_pos - start_pos).dot(travel_dir), 0.0, total_length)
	var progress: float = clampf(traveled_dist / total_length, 0.0, 1.0)
	current_cable_world_pos = start_pos.lerp(end_pos, progress)

	player.collision_mask = 0
	player.facing_dir = 1 if travel_dir.x >= 0.0 else -1
	player.global_position = current_cable_world_pos + Vector2(0.0, ZIPLINE_HAND_OFFSET_Y)
	player.velocity = travel_dir * player.params.speed_rush
	player.set_momentum(maxf(player.momentum, player.params.rush_threshold))
	player.air_dash_charges = 1
	player.reset_fall_tracking()
	_sync_zipline_pulley()


func exit() -> void:
	player.restore_default_collision_mask()
	if zipline_instance_id != 0:
		player.register_zipline_cooldown(zipline_instance_id, player.params.zipline_regrab_cooldown)
	_zipline_node = null


func physics_update(delta: float) -> void:
	super.physics_update(delta)

	traveled_dist = minf(traveled_dist + player.params.speed_rush * delta, total_length)
	var progress: float = clampf(traveled_dist / total_length, 0.0, 1.0)
	current_cable_world_pos = start_pos.lerp(end_pos, progress)
	player.velocity = travel_dir * player.params.speed_rush
	player.global_position = current_cable_world_pos + Vector2(0.0, ZIPLINE_HAND_OFFSET_Y)
	_sync_zipline_pulley()

	if player.jump_buffer_timer > 0.0 or player.is_action_just_pressed_safe(&"jump"):
		player.consume_jump_buffer()
		var release_vel: Vector2 = Vector2(
			float(player.facing_dir) * player.params.speed_rush,
			JumpState.BASE_JUMP_VELOCITY * 0.92
		)
		state_machine.transition_to(StateMachine.STATE_JUMP, {"custom_velocity": release_vel})
		return

	if traveled_dist >= total_length:
		player.begin_fall_tracking()
		state_machine.transition_to(StateMachine.STATE_FALL)


func _sync_zipline_pulley() -> void:
	if _zipline_node != null and is_instance_valid(_zipline_node) and _zipline_node.has_method("sync_pulley_to_world_pos"):
		_zipline_node.call("sync_pulley_to_world_pos", current_cable_world_pos)


func get_current_cable_world_pos() -> Vector2:
	return current_cable_world_pos
