class_name VaultState
extends PlayerState

## Estado de bóveda sobre obstáculos (capa 3): otorga +15 % normal o +20 % en ventana perfecta (50 ms).
## Adapta arco, duración y estilo visual según 4 rangos de altura del VaultObstacle:
## tiny (<= 30 px): hurdle_vault 0.18 s, small (30..40 px): speed_vault 0.20 s,
## medium (40..54 px): kong_vault/lazy_vault 0.24 s, large (> 54 px): dash_vault 0.28 s.
## Usa excepciones de colisión por instancia para no desactivar andamios en capa 3.
## Prohibido cancelar a Slide o Trick; AirDash permitido únicamente desde el 50 % de la duración.

const VAULT_DURATION_SEC: float = 0.24
const VAULT_DURATION_TINY_SEC: float = 0.18
const VAULT_DURATION_SMALL_SEC: float = 0.20
const VAULT_DURATION_MEDIUM_SEC: float = 0.24
const VAULT_DURATION_LARGE_SEC: float = 0.28

const VAULT_VERTICAL_HOP: float = -250.0
const VAULT_HOP_TINY: float = -185.0
const VAULT_HOP_SMALL: float = -220.0
const VAULT_HOP_MEDIUM: float = -260.0
const VAULT_HOP_LARGE: float = -345.0

const STYLE_HURDLE_VAULT: String = "hurdle_vault"
const STYLE_SPEED_VAULT: String = "speed_vault"
const STYLE_KONG_VAULT: String = "kong_vault"
const STYLE_LAZY_VAULT: String = "lazy_vault"
const STYLE_DASH_VAULT: String = "dash_vault"

var duration: float = VAULT_DURATION_SEC
var is_perfect_vault: bool = false
var vault_size_tier: String = "medium"
var vault_style: String = STYLE_LAZY_VAULT


func can_exit_to(to_state: StringName) -> bool:
	if to_state == StateMachine.STATE_AIR_DASH:
		return elapsed_time + TIME_EPSILON >= duration * 0.50
	if to_state == StateMachine.STATE_RUN or to_state == StateMachine.STATE_FALL:
		return true
	return false


func enter(payload: Dictionary = {}) -> void:
	super.enter(payload)
	player.restore_pre_impact_speed_if_in_grace()
	is_perfect_vault = bool(payload.get("perfect", false))

	player.set_standing_hitbox()
	player.consume_vault_buffer()
	var obstacles: Array[VaultObstacle] = _apply_instance_collision_exceptions(payload)

	_resolve_vault_profile(payload, obstacles)
	player.active_vault_style = vault_style

	var boost_pct: float = player.params.vault_perfect_boost if is_perfect_vault else player.params.vault_boost
	if is_perfect_vault:
		player.register_trick("perfect_vault", boost_pct)
		player.trigger_visual_flash(UIKit.COLOR_CYAN)
		SignalBus.camera_shake_requested.emit(2.5, 0.10)
	else:
		player.add_momentum(boost_pct)

	var hop_vy: float = VAULT_HOP_MEDIUM
	if vault_size_tier == "tiny":
		hop_vy = VAULT_HOP_TINY
	elif vault_size_tier == "small":
		hop_vy = VAULT_HOP_SMALL
	elif vault_size_tier == "large":
		hop_vy = VAULT_HOP_LARGE

	var speed_mult: float = 1.08
	if vault_style == STYLE_HURDLE_VAULT:
		speed_mult = 1.14
	elif vault_style == STYLE_SPEED_VAULT or vault_style == STYLE_KONG_VAULT:
		speed_mult = 1.12
	elif vault_style == STYLE_DASH_VAULT:
		speed_mult = 1.10

	var launch_speed: float = maxf(
		player.get_current_max_speed(),
		player.params.speed_flow if is_perfect_vault else player.params.speed_base * speed_mult
	)
	player.velocity = Vector2(float(player.facing_dir) * launch_speed, hop_vy)


func _resolve_vault_profile(payload: Dictionary, obstacles: Array[VaultObstacle]) -> void:
	var primary_obs: VaultObstacle = obstacles[0] if not obstacles.is_empty() else null

	if primary_obs != null:
		vault_size_tier = primary_obs.get_size_tier()
		vault_style = primary_obs.get_vault_style(player.is_rush, player.momentum)
	else:
		vault_size_tier = str(payload.get("size_tier", "medium"))
		var explicit_style: String = str(payload.get("vault_style", ""))
		if not explicit_style.is_empty():
			vault_style = explicit_style
		elif vault_size_tier == "tiny":
			vault_style = STYLE_HURDLE_VAULT
		elif vault_size_tier == "small":
			vault_style = STYLE_SPEED_VAULT
		elif vault_size_tier == "large":
			vault_style = STYLE_DASH_VAULT
		else:
			vault_style = STYLE_KONG_VAULT if (player.is_rush or player.momentum >= 60.0) else STYLE_LAZY_VAULT

	if payload.has("duration"):
		duration = maxf(float(payload.get("duration", VAULT_DURATION_SEC)), 0.05)
	elif vault_size_tier == "tiny":
		duration = VAULT_DURATION_TINY_SEC
	elif vault_size_tier == "small":
		duration = VAULT_DURATION_SMALL_SEC
	elif vault_size_tier == "large":
		duration = VAULT_DURATION_LARGE_SEC
	else:
		duration = VAULT_DURATION_MEDIUM_SEC


func _apply_instance_collision_exceptions(payload: Dictionary) -> Array[VaultObstacle]:
	player.clear_vault_collision_exceptions()
	var added_any: bool = false
	var found_obstacles: Array[VaultObstacle] = []

	if payload.has("colliders") and payload["colliders"] is Array:
		var raw_list: Array = payload["colliders"] as Array
		for item: Variant in raw_list:
			if item is PhysicsBody2D:
				var body: PhysicsBody2D = item as PhysicsBody2D
				player.add_vault_collision_exception(body)
				_collect_vault_obstacle(body, found_obstacles)
				added_any = true

	if payload.has("collider") and payload["collider"] is PhysicsBody2D:
		var body_single: PhysicsBody2D = payload["collider"] as PhysicsBody2D
		player.add_vault_collision_exception(body_single)
		_collect_vault_obstacle(body_single, found_obstacles)
		added_any = true

	if not added_any:
		var detected: Array[PhysicsBody2D] = player.get_vault_colliders()
		for body: PhysicsBody2D in detected:
			player.add_vault_collision_exception(body)
			_collect_vault_obstacle(body, found_obstacles)

	return found_obstacles


func _collect_vault_obstacle(body: PhysicsBody2D, out_list: Array[VaultObstacle]) -> void:
	if body == null:
		return
	var parent_node: Node = body.get_parent()
	if parent_node is VaultObstacle:
		var obs: VaultObstacle = parent_node as VaultObstacle
		if not out_list.has(obs):
			out_list.append(obs)


func exit() -> void:
	player.clear_vault_collision_exceptions()
	player.active_vault_style = ""


func physics_update(delta: float) -> void:
	super.physics_update(delta)

	if player.is_action_just_pressed_safe(&"air_dash") and player.air_dash_charges > 0:
		if can_exit_to(StateMachine.STATE_AIR_DASH):
			if state_machine.transition_to(StateMachine.STATE_AIR_DASH):
				return

	var gravity_scale: float = 0.65 if vault_size_tier == "large" else 0.72
	player.velocity.y += player.params.gravity_rise * gravity_scale * delta
	player.move_and_slide()

	if elapsed_time + TIME_EPSILON >= duration:
		if player.is_on_floor():
			state_machine.transition_to(StateMachine.STATE_RUN)
		else:
			player.begin_fall_tracking()
			state_machine.transition_to(StateMachine.STATE_FALL)
