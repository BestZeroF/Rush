class_name VaultState
extends PlayerState

## Estado de bóveda sobre obstáculos (capa 3): otorga +15 % normal o +20 % en ventana perfecta (50 ms).
## Usa excepciones de colisión por instancia sobre el obstáculo bóveda para no desactivar andamios en capa 3.
## Prohibido cancelar a Slide o Trick; AirDash permitido únicamente desde el 50 % de la duración.

const VAULT_DURATION_SEC: float = 0.24
const VAULT_VERTICAL_HOP: float = -250.0

var duration: float = VAULT_DURATION_SEC
var is_perfect_vault: bool = false


func can_exit_to(to_state: StringName) -> bool:
	if to_state == StateMachine.STATE_AIR_DASH:
		return elapsed_time + TIME_EPSILON >= duration * 0.50
	if to_state == StateMachine.STATE_RUN or to_state == StateMachine.STATE_FALL:
		return true
	return false


func enter(payload: Dictionary = {}) -> void:
	super.enter(payload)
	duration = maxf(float(payload.get("duration", VAULT_DURATION_SEC)), 0.05)
	is_perfect_vault = bool(payload.get("perfect", false))

	player.set_standing_hitbox()
	player.consume_vault_buffer()
	_apply_instance_collision_exceptions(payload)

	var boost_pct: float = player.params.vault_perfect_boost if is_perfect_vault else player.params.vault_boost
	if is_perfect_vault:
		player.register_trick("perfect_vault", boost_pct)
		player.trigger_visual_flash(UIKit.COLOR_CYAN)
		SignalBus.camera_shake_requested.emit(2.5, 0.10)
	else:
		player.add_momentum(boost_pct)

	var launch_speed: float = maxf(
		player.get_current_max_speed(),
		player.params.speed_flow if is_perfect_vault else player.params.speed_base * 1.08
	)
	player.velocity = Vector2(float(player.facing_dir) * launch_speed, VAULT_VERTICAL_HOP)


func _apply_instance_collision_exceptions(payload: Dictionary) -> void:
	player.clear_vault_collision_exceptions()
	var added_any: bool = false

	if payload.has("colliders") and payload["colliders"] is Array:
		var raw_list: Array = payload["colliders"] as Array
		for item: Variant in raw_list:
			if item is PhysicsBody2D:
				player.add_vault_collision_exception(item as PhysicsBody2D)
				added_any = true

	if payload.has("collider") and payload["collider"] is PhysicsBody2D:
		player.add_vault_collision_exception(payload["collider"] as PhysicsBody2D)
		added_any = true

	if not added_any:
		var detected: Array[PhysicsBody2D] = player.get_vault_colliders()
		for body: PhysicsBody2D in detected:
			player.add_vault_collision_exception(body)


func exit() -> void:
	player.clear_vault_collision_exceptions()


func physics_update(delta: float) -> void:
	super.physics_update(delta)

	if player.is_action_just_pressed_safe(&"air_dash") and player.air_dash_charges > 0:
		if can_exit_to(StateMachine.STATE_AIR_DASH):
			if state_machine.transition_to(StateMachine.STATE_AIR_DASH):
				return

	player.velocity.y += player.params.gravity_rise * 0.72 * delta
	player.move_and_slide()

	if elapsed_time + TIME_EPSILON >= duration:
		if player.is_on_floor():
			state_machine.transition_to(StateMachine.STATE_RUN)
		else:
			player.begin_fall_tracking()
			state_machine.transition_to(StateMachine.STATE_FALL)
