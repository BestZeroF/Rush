class_name PlayerController
extends CharacterBody2D

## Controlador determinista (60 Hz) del corredor 2D de Rush.
## Construye dinámicamente su hitbox, detectores anti-tunneling, modelo visual articulado,
## bufanda física, cámara dinámica y FSM cerrada de 11 estados.

const STANDING_HITBOX_SIZE: Vector2 = Vector2(28.0, 56.0)
const STANDING_HITBOX_CENTER: Vector2 = Vector2(0.0, -28.0)
const CROUCHING_HITBOX_SIZE: Vector2 = Vector2(28.0, 28.0)
const CROUCHING_HITBOX_CENTER: Vector2 = Vector2(0.0, -14.0)

const DEFAULT_FLOOR_SNAP_LENGTH: float = 10.0
const DEFAULT_COLLISION_MASK: int = (
	SignalBus.LAYER_TERRENO | SignalBus.LAYER_PAREDES | SignalBus.LAYER_VAULT_ANDAMIOS
)
const VAULT_CHECK_DISTANCE: float = 22.0
const PASSIVE_DECAY_RUNNING_OVER_CAP: float = 6.0
const PASSIVE_DECAY_IDLE: float = 18.0
const STUMBLE_VISUAL_DURATION: float = 0.35

@export var params: MovementParams = MovementParams.new()

# --- Estado de carrera y momentum ---
var momentum: float = 0.0
var current_tier: int = 0
var is_rush: bool = false
var facing_dir: int = 1
var combo_multiplier: int = 1
var last_trick_name: String = ""
var air_dash_charges: int = 1
var spawn_position: Vector2 = Vector2.ZERO
var active_checkpoint_position: Vector2 = Vector2.ZERO
var wind_force: Vector2 = Vector2.ZERO

# --- Temporizadores y asistencias ocultas ---
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var roll_buffer_timer: float = 0.0
var vault_buffer_timer: float = 0.0
var hard_landing_stun_timer: float = 0.0
var fall_start_y: float = 0.0
var is_tracking_fall: bool = false
var floor_snap_disabled_ticks: int = 0

var bar_cooldowns: Dictionary = {}
var zipline_cooldowns: Dictionary = {}
var _vault_collision_exceptions: Array[PhysicsBody2D] = []

# --- Referencias internas ---
var body_collision: CollisionShape2D = null
var _body_rect_shape: RectangleShape2D = null
var ceiling_check: ShapeCast2D = null
var vault_check: ShapeCast2D = null
var wall_check_left: ShapeCast2D = null
var wall_check_right: ShapeCast2D = null

var visual: RunnerVisual2D = null
var scarf: ScarfPhysics2D = null
var camera: RushCamera2D = null
var state_machine: StateMachine = null

# --- Respawn y feedback ---
var _is_respawning: bool = false
var _respawn_timer: float = 0.0
var _stumble_visual_timer: float = 0.0

# --- Inyección determinista opcional para tests headless ---
var _use_test_input: bool = false
var _test_move_axis: float = 0.0
var _test_pressed_actions: Dictionary = {}
var _test_just_pressed_actions: Dictionary = {}
var _test_just_released_actions: Dictionary = {}
var _ceiling_blocked_override: int = -1


func _ready() -> void:
	if params == null:
		params = MovementParams.new()

	collision_layer = SignalBus.LAYER_JUGADOR
	collision_mask = DEFAULT_COLLISION_MASK
	floor_snap_length = DEFAULT_FLOOR_SNAP_LENGTH
	floor_max_angle = deg_to_rad(50.0)

	add_to_group(SignalBus.GRUPO_PLAYER)
	add_to_group(SignalBus.GRUPO_RESETTABLE)

	spawn_position = global_position
	active_checkpoint_position = global_position
	fall_start_y = global_position.y

	_build_collision_and_detectors()
	_build_visual_and_subsystems()
	_build_state_machine()

	if scarf != null and visual != null:
		scarf.reset_chain(visual.get_neck_global_position(), facing_dir)


func _build_collision_and_detectors() -> void:
	_body_rect_shape = RectangleShape2D.new()
	_body_rect_shape.size = STANDING_HITBOX_SIZE

	body_collision = CollisionShape2D.new()
	body_collision.name = "BodyCollision"
	body_collision.shape = _body_rect_shape
	body_collision.position = STANDING_HITBOX_CENTER
	add_child(body_collision)

	var ceiling_shape: RectangleShape2D = RectangleShape2D.new()
	ceiling_shape.size = Vector2(24.0, 26.0)
	ceiling_check = ShapeCast2D.new()
	ceiling_check.name = "CeilingCheck"
	ceiling_check.shape = ceiling_shape
	ceiling_check.position = Vector2(0.0, -29.0)
	ceiling_check.target_position = Vector2(0.0, -14.0)
	ceiling_check.collision_mask = DEFAULT_COLLISION_MASK
	ceiling_check.exclude_parent = true
	ceiling_check.enabled = true
	add_child(ceiling_check)

	var vault_shape: RectangleShape2D = RectangleShape2D.new()
	vault_shape.size = Vector2(26.0, 24.0)
	vault_check = ShapeCast2D.new()
	vault_check.name = "VaultCheck"
	vault_check.shape = vault_shape
	vault_check.position = Vector2(0.0, -16.0)
	vault_check.target_position = Vector2(VAULT_CHECK_DISTANCE, 0.0)
	vault_check.collision_mask = SignalBus.LAYER_VAULT_ANDAMIOS
	vault_check.exclude_parent = true
	vault_check.enabled = true
	add_child(vault_check)

	var wall_shape_l: RectangleShape2D = RectangleShape2D.new()
	wall_shape_l.size = Vector2(12.0, 40.0)
	wall_check_left = ShapeCast2D.new()
	wall_check_left.name = "WallCheckLeft"
	wall_check_left.shape = wall_shape_l
	wall_check_left.position = Vector2(0.0, -28.0)
	wall_check_left.target_position = Vector2(-14.0, 0.0)
	wall_check_left.collision_mask = SignalBus.LAYER_PAREDES
	wall_check_left.exclude_parent = true
	wall_check_left.enabled = true
	add_child(wall_check_left)

	var wall_shape_r: RectangleShape2D = RectangleShape2D.new()
	wall_shape_r.size = Vector2(12.0, 40.0)
	wall_check_right = ShapeCast2D.new()
	wall_check_right.name = "WallCheckRight"
	wall_check_right.shape = wall_shape_r
	wall_check_right.position = Vector2(0.0, -28.0)
	wall_check_right.target_position = Vector2(14.0, 0.0)
	wall_check_right.collision_mask = SignalBus.LAYER_PAREDES
	wall_check_right.exclude_parent = true
	wall_check_right.enabled = true
	add_child(wall_check_right)


func _build_visual_and_subsystems() -> void:
	scarf = ScarfPhysics2D.new()
	scarf.name = "ScarfPhysics2D"
	add_child(scarf)

	visual = RunnerVisual2D.new()
	visual.name = "RunnerVisual2D"
	add_child(visual)

	camera = RushCamera2D.new()
	camera.name = "RushCamera2D"
	add_child(camera)


func _build_state_machine() -> void:
	state_machine = StateMachine.new()
	state_machine.name = "StateMachine"
	add_child(state_machine)

	_add_fsm_state(RunState.new(), "Run")
	_add_fsm_state(JumpState.new(), "Jump")
	_add_fsm_state(FallState.new(), "Fall")
	_add_fsm_state(VaultState.new(), "Vault")
	_add_fsm_state(SlideState.new(), "Slide")
	_add_fsm_state(RollState.new(), "Roll")
	_add_fsm_state(WallRunState.new(), "WallRun")
	_add_fsm_state(BarSwingState.new(), "BarSwing")
	_add_fsm_state(AirDashState.new(), "AirDash")
	_add_fsm_state(TrickState.new(), "Trick")
	_add_fsm_state(ZiplineState.new(), "Zipline")

	state_machine.initialize(self, StateMachine.STATE_RUN)


func _add_fsm_state(state_node: PlayerState, node_name: String) -> void:
	state_node.name = node_name
	state_machine.add_child(state_node)


func _physics_process(delta: float) -> void:
	if _is_respawning:
		_step_respawn(delta)
		_clear_test_edge_inputs()
		return

	_update_timers_and_cooldowns(delta)
	_capture_buffered_inputs()
	_sync_directional_detectors()

	var snap_ticks_before_step: int = floor_snap_disabled_ticks
	if state_machine != null:
		state_machine.physics_update(delta)

	if snap_ticks_before_step > 0:
		floor_snap_disabled_ticks = maxi(floor_snap_disabled_ticks - 1, 0)
		if floor_snap_disabled_ticks == 0:
			floor_snap_length = DEFAULT_FLOOR_SNAP_LENGTH

	if camera != null:
		camera.set_facing_dir(facing_dir)

	var active_state_name: StringName = state_machine.current_state_name if state_machine != null else StateMachine.STATE_RUN
	var active_elapsed: float = state_machine.current_state.elapsed_time if (state_machine != null and state_machine.current_state != null) else 0.0

	if visual != null:
		visual.update_animation(
			active_state_name,
			velocity,
			momentum,
			current_tier,
			facing_dir,
			active_elapsed,
			_stumble_visual_timer > 0.0,
			delta
		)

	if scarf != null and visual != null:
		scarf.step_physics(
			visual.get_neck_global_position(),
			velocity,
			wind_force,
			momentum,
			current_tier,
			facing_dir,
			delta
		)

	if GameManager.is_run_active and GhostManager.is_recording:
		GhostManager.record_sample(
			GameManager.elapsed_time_sec,
			global_position,
			velocity,
			String(active_state_name),
			facing_dir
		)

	_clear_test_edge_inputs()


func _step_respawn(delta: float) -> void:
	velocity = Vector2.ZERO
	_respawn_timer -= delta
	if _respawn_timer <= 0.0001:
		_complete_respawn()


func _complete_respawn() -> void:
	_is_respawning = false
	_respawn_timer = 0.0
	global_position = active_checkpoint_position
	velocity = Vector2.ZERO
	set_momentum(0.0)
	combo_multiplier = 1
	last_trick_name = ""
	air_dash_charges = 1
	coyote_timer = 0.0
	jump_buffer_timer = 0.0
	roll_buffer_timer = 0.0
	vault_buffer_timer = 0.0
	hard_landing_stun_timer = 0.0
	_stumble_visual_timer = 0.0
	floor_snap_disabled_ticks = 0
	floor_snap_length = DEFAULT_FLOOR_SNAP_LENGTH
	set_standing_hitbox()
	clear_vault_collision_exceptions()
	restore_default_collision_mask()
	reset_fall_tracking()
	if state_machine != null:
		state_machine.force_transition_to(StateMachine.STATE_RUN)
	if scarf != null and visual != null:
		scarf.reset_chain(visual.get_neck_global_position(), facing_dir)
	if camera != null:
		camera.set_facing_dir(facing_dir)
		camera.set_rush_mode(false)
	SignalBus.player_respawned.emit(active_checkpoint_position)


func _update_timers_and_cooldowns(delta: float) -> void:
	coyote_timer = maxf(coyote_timer - delta, 0.0)
	jump_buffer_timer = maxf(jump_buffer_timer - delta, 0.0)
	roll_buffer_timer = maxf(roll_buffer_timer - delta, 0.0)
	vault_buffer_timer = maxf(vault_buffer_timer - delta, 0.0)
	hard_landing_stun_timer = maxf(hard_landing_stun_timer - delta, 0.0)
	_stumble_visual_timer = maxf(_stumble_visual_timer - delta, 0.0)

	_tick_cooldown_dict(bar_cooldowns, delta)
	_tick_cooldown_dict(zipline_cooldowns, delta)


func _tick_cooldown_dict(dict: Dictionary, delta: float) -> void:
	if dict.is_empty():
		return
	var expired_keys: Array[int] = []
	for key: Variant in dict.keys():
		var id_key: int = int(key)
		var remaining: float = float(dict[key]) - delta
		if remaining <= 0.0001:
			expired_keys.append(id_key)
		else:
			dict[id_key] = remaining
	for expired: int in expired_keys:
		dict.erase(expired)


func _capture_buffered_inputs() -> void:
	if is_action_just_pressed_safe(&"jump"):
		jump_buffer_timer = params.jump_buffer_time
		vault_buffer_timer = params.vault_window
	if is_action_just_pressed_safe(&"slide_roll"):
		roll_buffer_timer = params.roll_window


func _sync_directional_detectors() -> void:
	if vault_check != null:
		vault_check.target_position = Vector2(VAULT_CHECK_DISTANCE * float(facing_dir), 0.0)


# --- Hitbox y máscaras físicas ---

func set_standing_hitbox() -> void:
	if _body_rect_shape != null:
		_body_rect_shape.size = STANDING_HITBOX_SIZE
	if body_collision != null:
		body_collision.position = STANDING_HITBOX_CENTER


func set_crouching_hitbox() -> void:
	if _body_rect_shape != null:
		_body_rect_shape.size = CROUCHING_HITBOX_SIZE
	if body_collision != null:
		body_collision.position = CROUCHING_HITBOX_CENTER


func set_vault_layer_collision_enabled(enabled: bool) -> void:
	if enabled:
		collision_mask = DEFAULT_COLLISION_MASK
	else:
		collision_mask = SignalBus.LAYER_TERRENO | SignalBus.LAYER_PAREDES


func restore_default_collision_mask() -> void:
	collision_mask = DEFAULT_COLLISION_MASK


func add_vault_collision_exception(body: PhysicsBody2D) -> void:
	if body == null or not is_instance_valid(body):
		return
	if not _vault_collision_exceptions.has(body):
		add_collision_exception_with(body)
		_vault_collision_exceptions.append(body)


func clear_vault_collision_exceptions() -> void:
	for body: PhysicsBody2D in _vault_collision_exceptions:
		if is_instance_valid(body):
			remove_collision_exception_with(body)
	_vault_collision_exceptions.clear()


func get_vault_collision_exceptions() -> Array[PhysicsBody2D]:
	var active: Array[PhysicsBody2D] = []
	for body: PhysicsBody2D in _vault_collision_exceptions:
		if is_instance_valid(body):
			active.append(body)
	return active


func disable_floor_snap_for_one_tick() -> void:
	floor_snap_length = 0.0
	floor_snap_disabled_ticks = 1


# --- Detectores anti-tunneling y asistencias ocultas ---

func is_ceiling_blocked() -> bool:
	if _ceiling_blocked_override == 1:
		return true
	if _ceiling_blocked_override == 0:
		return false
	if ceiling_check == null:
		return false
	ceiling_check.force_shapecast_update()
	return ceiling_check.is_colliding()


func set_ceiling_blocked_override_for_tests(state: int) -> void:
	_ceiling_blocked_override = state


func _is_vaultable_collider(collider: Object) -> bool:
	if collider == null or not (collider is Node):
		return false
	var node: Node = collider as Node
	if node.is_in_group(SignalBus.GRUPO_VAULTABLES):
		return true
	var parent_node: Node = node.get_parent()
	if parent_node != null and parent_node.is_in_group(SignalBus.GRUPO_VAULTABLES):
		return true
	return false


func get_vault_colliders() -> Array[PhysicsBody2D]:
	var detected: Array[PhysicsBody2D] = []
	if vault_check == null:
		return detected
	vault_check.target_position = Vector2(VAULT_CHECK_DISTANCE * float(facing_dir), 0.0)
	vault_check.force_shapecast_update()
	var count: int = vault_check.get_collision_count()
	for i: int in range(count):
		var col_obj: Object = vault_check.get_collider(i)
		if col_obj is PhysicsBody2D and _is_vaultable_collider(col_obj):
			var body: PhysicsBody2D = col_obj as PhysicsBody2D
			if not detected.has(body):
				detected.append(body)
	return detected


func can_trigger_vault() -> bool:
	if vault_buffer_timer <= 0.0 or vault_check == null:
		return false
	return not get_vault_colliders().is_empty()


func build_vault_payload() -> Dictionary:
	var colliders: Array[PhysicsBody2D] = get_vault_colliders()
	var is_perfect: bool = false
	if vault_buffer_timer > 0.0 and vault_buffer_timer <= params.vault_perfect_window:
		is_perfect = true
	elif vault_check != null and vault_check.is_colliding():
		var dist_px: float = vault_check.get_closest_collision_safe_fraction() * VAULT_CHECK_DISTANCE
		var approach_speed: float = maxf(absf(velocity.x), params.speed_base)
		var time_to_contact: float = dist_px / approach_speed
		if time_to_contact <= params.vault_perfect_window:
			is_perfect = true
	return {
		"perfect": is_perfect,
		"colliders": colliders,
	}


func is_wall_detected(side: int) -> bool:
	var checker: ShapeCast2D = wall_check_right if side >= 0 else wall_check_left
	if checker == null:
		return false
	checker.force_shapecast_update()
	return checker.is_colliding()


func _is_collider_wet_wall(collider: Object) -> bool:
	if collider == null:
		return false
	if collider.has_method("is_wet_wall"):
		return bool(collider.call("is_wet_wall"))
	if collider is Node:
		var node: Node = collider as Node
		if node.has_meta("is_wet_wall"):
			return bool(node.get_meta("is_wet_wall"))
	if "is_wet_wall" in collider:
		return bool(collider.get("is_wet_wall"))
	return false


func can_start_wall_run() -> bool:
	if is_on_floor():
		return false
	var input_dir: float = get_move_input_axis()
	if input_dir > 0.01 and is_wall_detected(1):
		return true
	if input_dir < -0.01 and is_wall_detected(-1):
		return true
	return false


func build_wall_run_payload() -> Dictionary:
	var input_dir: float = get_move_input_axis()
	var side: int = 1 if input_dir >= 0.0 else -1
	if not is_wall_detected(side):
		side = -side
	var checker: ShapeCast2D = wall_check_right if side >= 0 else wall_check_left
	var wet: bool = false
	if checker != null and checker.is_colliding():
		var col_obj: Object = checker.get_collider(0)
		wet = _is_collider_wet_wall(col_obj)
	return {
		"wall_side": side,
		"is_wet": wet,
		"require_wall_contact": true,
	}


func apply_corner_correction() -> void:
	var max_shift: float = params.corner_correction_px
	if max_shift <= 0.0:
		return

	# Corrección de rozaduras superiores al saltar
	if velocity.y < 0.0 and test_move(global_transform, Vector2(0.0, -4.0)):
		var steps: int = int(ceil(max_shift))
		for offset_i: int in range(1, steps + 1):
			var shift: float = minf(float(offset_i), max_shift)
			var right_tf: Transform2D = global_transform.translated(Vector2(shift, 0.0))
			if not test_move(right_tf, Vector2(0.0, -4.0)):
				global_position.x += shift
				return
			var left_tf: Transform2D = global_transform.translated(Vector2(-shift, 0.0))
			if not test_move(left_tf, Vector2(0.0, -4.0)):
				global_position.x -= shift
				return

	# Corrección de rozaduras en esquinas de cornisa al avanzar
	if absf(velocity.x) > 40.0 and velocity.y >= -80.0:
		var probe_dx: float = signf(velocity.x) * 4.0
		if test_move(global_transform, Vector2(probe_dx, 0.0)):
			var lifted_tf: Transform2D = global_transform.translated(Vector2(0.0, -max_shift))
			if not test_move(lifted_tf, Vector2(probe_dx, 0.0)):
				global_position.y -= max_shift


func begin_fall_tracking() -> void:
	if not is_tracking_fall:
		is_tracking_fall = true
		fall_start_y = global_position.y
	else:
		fall_start_y = minf(fall_start_y, global_position.y)


func reset_fall_tracking() -> void:
	is_tracking_fall = false
	fall_start_y = global_position.y


func consume_jump_buffer() -> void:
	jump_buffer_timer = 0.0


func consume_roll_buffer() -> void:
	roll_buffer_timer = 0.0


func consume_vault_buffer() -> void:
	vault_buffer_timer = 0.0


# --- Momentum, velocidad y combos ---

func get_current_max_speed() -> float:
	return params.get_speed_for_momentum(momentum)


func set_momentum(new_pct: float) -> void:
	var clamped: float = clampf(new_pct, 0.0, 100.0)
	var prev_tier: int = current_tier
	var prev_rush: bool = is_rush
	var changed: bool = absf(clamped - momentum) > 0.0001

	momentum = clamped
	current_tier = params.get_momentum_tier(momentum)
	is_rush = momentum >= params.rush_threshold

	if changed or current_tier != prev_tier:
		SignalBus.momentum_changed.emit(momentum, current_tier)

	if is_rush != prev_rush:
		SignalBus.rush_state_changed.emit(is_rush)


func add_momentum(delta_pct: float) -> void:
	set_momentum(momentum + delta_pct)


func apply_passive_momentum_decay(delta: float, is_idle: bool) -> void:
	if momentum <= 0.0:
		return
	var base_rate: float = PASSIVE_DECAY_IDLE if is_idle else PASSIVE_DECAY_RUNNING_OVER_CAP
	var attenuated_rate: float = base_rate / float(maxi(combo_multiplier, 1))
	var target_floor: float = 0.0 if is_idle else params.run_momentum_cap
	var next_val: float = maxf(momentum - attenuated_rate * delta, target_floor)
	set_momentum(next_val)


func register_trick(trick_name: String, boost_pct: float) -> void:
	if trick_name != last_trick_name:
		combo_multiplier = mini(combo_multiplier + 1, params.max_combo_multiplier)
		last_trick_name = trick_name
	SignalBus.combo_changed.emit(combo_multiplier, trick_name)
	add_momentum(boost_pct)


func trigger_visual_flash(flash_color: Color) -> void:
	if visual != null:
		visual.trigger_flash(flash_color)


func trigger_stumble_feedback() -> void:
	_stumble_visual_timer = STUMBLE_VISUAL_DURATION


# --- Cooldowns por instancia ---

func register_bar_cooldown(instance_id: int, duration_sec: float) -> void:
	if instance_id != 0:
		bar_cooldowns[instance_id] = maxf(duration_sec, 0.0)


func is_bar_on_cooldown(instance_id: int) -> bool:
	if instance_id == 0 or not bar_cooldowns.has(instance_id):
		return false
	return float(bar_cooldowns[instance_id]) > 0.0


func register_zipline_cooldown(instance_id: int, duration_sec: float) -> void:
	if instance_id != 0:
		zipline_cooldowns[instance_id] = maxf(duration_sec, 0.0)


func is_zipline_on_cooldown(instance_id: int) -> bool:
	if instance_id == 0 or not zipline_cooldowns.has(instance_id):
		return false
	return float(zipline_cooldowns[instance_id]) > 0.0


# --- Contratos de interacción externos (Fase 3) ---

func enter_bar_swing(bar_node: Node2D, pivot_pos: Vector2, rope_len: float) -> bool:
	if bar_node == null or state_machine == null or _is_respawning:
		return false
	var bar_id: int = bar_node.get_instance_id()
	if is_bar_on_cooldown(bar_id):
		return false
	return state_machine.transition_to(
		StateMachine.STATE_BAR_SWING,
		{
			"bar_instance_id": bar_id,
			"pivot_position": pivot_pos,
			"rope_length": rope_len,
		}
	)


func enter_zipline(zipline_node: Node2D, start_pos: Vector2, end_pos: Vector2) -> bool:
	if zipline_node == null or state_machine == null or _is_respawning:
		return false
	var zip_id: int = zipline_node.get_instance_id()
	if is_zipline_on_cooldown(zip_id):
		return false
	return state_machine.transition_to(
		StateMachine.STATE_ZIPLINE,
		{
			"zipline_instance_id": zip_id,
			"start_pos": start_pos,
			"end_pos": end_pos,
		}
	)


func apply_external_bounce(bounce_velocity: Vector2, momentum_boost: float) -> void:
	if _is_respawning or state_machine == null:
		return
	if absf(momentum_boost) > 0.0001:
		add_momentum(momentum_boost)
	air_dash_charges = 1
	reset_fall_tracking()
	state_machine.force_transition_to(
		StateMachine.STATE_JUMP,
		{"custom_velocity": bounce_velocity}
	)


func set_wind_force(force: Vector2) -> void:
	wind_force = force


func set_checkpoint(index: int, pos: Vector2) -> void:
	active_checkpoint_position = pos
	SignalBus.checkpoint_reached.emit(index, pos)


# --- Derrota, respawn y Quick Restart ---

func die(reason: String) -> void:
	if _is_respawning:
		return
	_is_respawning = true
	_respawn_timer = params.checkpoint_respawn_time
	velocity = Vector2.ZERO
	SignalBus.player_died.emit(reason)
	SignalBus.camera_shake_requested.emit(4.0, 0.10)


func is_respawning() -> bool:
	return _is_respawning


func reset() -> void:
	_is_respawning = false
	_respawn_timer = 0.0
	global_position = spawn_position
	active_checkpoint_position = spawn_position
	velocity = Vector2.ZERO
	wind_force = Vector2.ZERO
	facing_dir = 1
	set_momentum(0.0)
	combo_multiplier = 1
	last_trick_name = ""
	air_dash_charges = 1
	coyote_timer = 0.0
	jump_buffer_timer = 0.0
	roll_buffer_timer = 0.0
	vault_buffer_timer = 0.0
	hard_landing_stun_timer = 0.0
	_stumble_visual_timer = 0.0
	floor_snap_disabled_ticks = 0
	floor_snap_length = DEFAULT_FLOOR_SNAP_LENGTH
	bar_cooldowns.clear()
	zipline_cooldowns.clear()
	reset_fall_tracking()
	set_standing_hitbox()
	clear_vault_collision_exceptions()
	restore_default_collision_mask()
	if state_machine != null:
		state_machine.force_transition_to(StateMachine.STATE_RUN)
	if scarf != null and visual != null:
		scarf.reset_chain(visual.get_neck_global_position(), facing_dir)
	if camera != null:
		camera.set_facing_dir(facing_dir)
		camera.set_rush_mode(false)
		camera.snap_to_targets()


# --- Abstracción de entrada (real + determinista para pruebas headless) ---

func get_move_input_axis() -> float:
	if _use_test_input:
		return clampf(_test_move_axis, -1.0, 1.0)
	return Input.get_axis(&"move_left", &"move_right")


func is_action_pressed_safe(action_name: StringName) -> bool:
	if _use_test_input:
		return bool(_test_pressed_actions.get(action_name, false))
	return InputMap.has_action(action_name) and Input.is_action_pressed(action_name)


func is_action_just_pressed_safe(action_name: StringName) -> bool:
	if _use_test_input:
		return bool(_test_just_pressed_actions.get(action_name, false))
	return InputMap.has_action(action_name) and Input.is_action_just_pressed(action_name)


func is_action_just_released_safe(action_name: StringName) -> bool:
	if _use_test_input:
		return bool(_test_just_released_actions.get(action_name, false))
	return InputMap.has_action(action_name) and Input.is_action_just_released(action_name)


func enable_test_input(enabled: bool) -> void:
	_use_test_input = enabled
	_test_move_axis = 0.0
	_test_pressed_actions.clear()
	_test_just_pressed_actions.clear()
	_test_just_released_actions.clear()


func set_test_move_axis(axis_val: float) -> void:
	_use_test_input = true
	_test_move_axis = clampf(axis_val, -1.0, 1.0)


func press_test_action(action_name: StringName) -> void:
	_use_test_input = true
	_test_pressed_actions[action_name] = true
	_test_just_pressed_actions[action_name] = true


func release_test_action(action_name: StringName) -> void:
	_use_test_input = true
	_test_pressed_actions[action_name] = false
	_test_just_released_actions[action_name] = true


func _clear_test_edge_inputs() -> void:
	if _use_test_input:
		_test_just_pressed_actions.clear()
		_test_just_released_actions.clear()
