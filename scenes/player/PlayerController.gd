class_name PlayerController
extends CharacterBody2D

## Controlador determinista (60 Hz) del corredor 2D de Rush.
## Construye dinámicamente su hitbox, detectores anti-tunneling, modelo visual articulado,
## bufanda física, cámara dinámica y FSM cerrada de 12 estados.

signal hard_landing_triggered(fall_height_px: float)

const STANDING_HITBOX_SIZE: Vector2 = Vector2(28.0, 56.0)
const STANDING_HITBOX_CENTER: Vector2 = Vector2(0.0, -28.0)
const CROUCHING_HITBOX_SIZE: Vector2 = Vector2(28.0, 28.0)
const CROUCHING_HITBOX_CENTER: Vector2 = Vector2(0.0, -14.0)

const DEFAULT_FLOOR_SNAP_LENGTH: float = 10.0
const GROUND_FLOOR_SNAP_LENGTH: float = 24.0
const ZIPLINE_HAND_OFFSET_Y: float = 74.0
const GROUND_PROXIMITY_DISTANCE_PX: float = 96.0
const CONTEXTUAL_TRICK_MIN_AIR_TIME: float = 0.12
const DEFAULT_COLLISION_MASK: int = (
	SignalBus.LAYER_TERRENO | SignalBus.LAYER_PAREDES | SignalBus.LAYER_VAULT_ANDAMIOS
)
const LEDGE_DETECTION_MASK: int = SignalBus.LAYER_TERRENO | SignalBus.LAYER_PAREDES
const WALL_DETECTION_MASK: int = SignalBus.LAYER_TERRENO | SignalBus.LAYER_PAREDES
const WALL_IMPACT_GRACE_SEC: float = 0.12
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
var active_trick_name: String = ""
var active_vault_style: String = ""
var is_mantling_ledge: bool = false
var ledge_mantle_progress: float = 0.0
var air_dash_charges: int = 1
var spawn_position: Vector2 = Vector2.ZERO
var active_checkpoint_position: Vector2 = Vector2.ZERO
var wind_force: Vector2 = Vector2.ZERO
var active_wind_zone_dir: int = 0
var active_wind_headwind_penalty: float = 0.0
var active_wind_tailwind_boost: float = 0.0

# --- Protección de momentum ante micro-colisiones y bajadas ---
var pre_move_speed_x: float = 0.0
var wall_impact_grace_timer: float = 0.0
var _saved_wall_grace_speed_x: float = 0.0
var _saved_wall_grace_momentum: float = 0.0
var air_time_sec: float = 0.0
var was_on_downhill_slope: bool = false
var slope_exit_boost_timer: float = 0.0
var _slope_exit_saved_speed: float = 0.0

# --- Temporizadores y asistencias ocultas ---
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var roll_buffer_timer: float = 0.0
var vault_buffer_timer: float = 0.0
var hard_landing_stun_timer: float = 0.0
var updraft_active_timer: float = 0.0
var ledge_grab_cooldown: float = 0.0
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
var ledge_wall_ray: RayCast2D = null
var ledge_clearance_ray: RayCast2D = null
var ledge_surface_ray: RayCast2D = null
var ground_proximity_ray: RayCast2D = null

var visual: RunnerVisual2D = null
var scarf: ScarfPhysics2D = null
var camera: RushCamera2D = null
var state_machine: StateMachine = null

# --- Respawn y feedback ---
var _is_respawning: bool = false
var _respawn_timer: float = 0.0
var _stumble_visual_timer: float = 0.0
var _footstep_timer: float = 0.0

# --- Inyección determinista opcional para tests headless ---
var _use_test_input: bool = false
var _test_move_axis: float = 0.0
var _test_pressed_actions: Dictionary = {}
var _test_just_pressed_actions: Dictionary = {}
var _test_just_released_actions: Dictionary = {}
var _test_up_modifier_pressed: bool = false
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
	wall_check_left.collision_mask = WALL_DETECTION_MASK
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
	wall_check_right.collision_mask = WALL_DETECTION_MASK
	wall_check_right.exclude_parent = true
	wall_check_right.enabled = true
	add_child(wall_check_right)

	# Detectores de cornisa (capa 1 terreno_solido | capa 2 paredes_escalables = 3)
	ledge_wall_ray = RayCast2D.new()
	ledge_wall_ray.name = "LedgeWallRay"
	ledge_wall_ray.position = Vector2(0.0, -44.0)
	ledge_wall_ray.target_position = Vector2(22.0, 0.0)
	ledge_wall_ray.collision_mask = LEDGE_DETECTION_MASK
	ledge_wall_ray.exclude_parent = true
	ledge_wall_ray.enabled = true
	ledge_wall_ray.hit_from_inside = false
	add_child(ledge_wall_ray)

	ledge_clearance_ray = RayCast2D.new()
	ledge_clearance_ray.name = "LedgeClearanceRay"
	ledge_clearance_ray.position = Vector2(0.0, -64.0)
	ledge_clearance_ray.target_position = Vector2(26.0, 0.0)
	ledge_clearance_ray.collision_mask = LEDGE_DETECTION_MASK
	ledge_clearance_ray.exclude_parent = true
	ledge_clearance_ray.enabled = true
	ledge_clearance_ray.hit_from_inside = true
	add_child(ledge_clearance_ray)

	ledge_surface_ray = RayCast2D.new()
	ledge_surface_ray.name = "LedgeSurfaceRay"
	ledge_surface_ray.position = Vector2(20.0, -66.0)
	ledge_surface_ray.target_position = Vector2(0.0, 34.0)
	ledge_surface_ray.collision_mask = LEDGE_DETECTION_MASK
	ledge_surface_ray.exclude_parent = true
	ledge_surface_ray.enabled = true
	ledge_surface_ray.hit_from_inside = false
	add_child(ledge_surface_ray)

	# Detector de proximidad al suelo (96 px) para proteger jump buffering frente a trucos contextuales
	ground_proximity_ray = RayCast2D.new()
	ground_proximity_ray.name = "GroundProximityRay"
	ground_proximity_ray.position = Vector2.ZERO
	ground_proximity_ray.target_position = Vector2(0.0, GROUND_PROXIMITY_DISTANCE_PX)
	ground_proximity_ray.collision_mask = DEFAULT_COLLISION_MASK
	ground_proximity_ray.exclude_parent = true
	ground_proximity_ray.enabled = true
	ground_proximity_ray.hit_from_inside = false
	add_child(ground_proximity_ray)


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
	_add_fsm_state(LedgeGrabState.new(), "LedgeGrab")

	state_machine.initialize(self, StateMachine.STATE_RUN)
	if not state_machine.state_changed.is_connected(_on_state_machine_changed):
		state_machine.state_changed.connect(_on_state_machine_changed)


func _on_state_machine_changed(prev_state: StringName, new_state: StringName) -> void:
	if visual != null:
		visual.on_state_transition(prev_state, new_state)
	_play_state_transition_sfx(prev_state, new_state)
	_footstep_timer = 0.0
	if (
		new_state == StateMachine.STATE_RUN
		or new_state == StateMachine.STATE_SLIDE
		or new_state == StateMachine.STATE_ROLL
		or new_state == StateMachine.STATE_WALL_RUN
		or new_state == StateMachine.STATE_BAR_SWING
		or new_state == StateMachine.STATE_ZIPLINE
		or new_state == StateMachine.STATE_LEDGE_GRAB
	):
		air_time_sec = 0.0


func _play_state_transition_sfx(prev_state: StringName, new_state: StringName) -> void:
	if new_state == StateMachine.STATE_JUMP:
		if prev_state == StateMachine.STATE_WALL_RUN:
			AudioManager.play_sfx("wall_jump", 0.05)
		else:
			AudioManager.play_sfx("jump", 0.05)
	elif new_state == StateMachine.STATE_VAULT:
		var is_perfect: bool = (
			state_machine != null
			and state_machine.current_state is VaultState
			and (state_machine.current_state as VaultState).is_perfect_vault
		)
		if is_perfect:
			AudioManager.play_sfx("vault_perfect", 0.02)
		else:
			AudioManager.play_sfx("vault_normal", 0.04)
	elif new_state == StateMachine.STATE_ROLL:
		AudioManager.play_sfx("roll_perfect", 0.03)
	elif new_state == StateMachine.STATE_SLIDE:
		AudioManager.play_sfx("slide_start", 0.04)
	elif new_state == StateMachine.STATE_AIR_DASH:
		AudioManager.play_sfx("air_dash", 0.03)
	elif new_state == StateMachine.STATE_LEDGE_GRAB:
		AudioManager.play_sfx("ledge_grab", 0.04)
	elif new_state == StateMachine.STATE_TRICK:
		AudioManager.play_sfx("trick_start", 0.04)
	elif new_state == StateMachine.STATE_RUN:
		if prev_state == StateMachine.STATE_FALL and hard_landing_stun_timer > 0.0:
			AudioManager.play_sfx("hard_landing", 0.03)
		elif prev_state == StateMachine.STATE_TRICK and _stumble_visual_timer > 0.0:
			AudioManager.play_sfx("trick_stumble", 0.03)
		elif prev_state == StateMachine.STATE_FALL or prev_state == StateMachine.STATE_JUMP:
			AudioManager.play_sfx(_resolve_footstep_sfx_id(false), 0.06, -3.0)


func _step_footstep_audio(active_state_name: StringName, delta: float) -> void:
	if active_state_name == StateMachine.STATE_RUN and is_on_floor() and absf(velocity.x) > 85.0 and hard_landing_stun_timer <= 0.0:
		var speed_ratio: float = clampf(absf(velocity.x) / maxf(params.speed_rush, 1.0), 0.0, 1.0)
		var step_interval: float = lerpf(0.30, 0.14, speed_ratio)
		_footstep_timer -= delta
		if _footstep_timer <= 0.0:
			_footstep_timer = step_interval
			AudioManager.play_sfx(_resolve_footstep_sfx_id(false), 0.06, -5.0)
	elif active_state_name == StateMachine.STATE_WALL_RUN:
		_footstep_timer -= delta
		if _footstep_timer <= 0.0:
			_footstep_timer = 0.15
			AudioManager.play_sfx(_resolve_footstep_sfx_id(true), 0.06, -4.0)
	else:
		_footstep_timer = 0.0


func _resolve_footstep_sfx_id(on_wall: bool) -> String:
	var lvl_id: String = GameManager.current_level_id
	if lvl_id == "level_02":
		return "footstep_glass" if on_wall else "footstep_water"
	if lvl_id == "level_03":
		return "footstep_steel"
	if on_wall or _is_touching_metal_surface():
		return "footstep_metal"
	return "footstep_concrete"


func _is_touching_metal_surface() -> bool:
	var col_count: int = get_slide_collision_count()
	for i: int in range(col_count):
		var col: KinematicCollision2D = get_slide_collision(i)
		if col == null:
			continue
		var collider: Object = col.get_collider()
		if collider is Node:
			var n_name: String = (collider as Node).name
			if (
				n_name.contains("Bridge")
				or n_name.contains("Scaffold")
				or n_name.contains("Beam")
				or n_name.contains("Duct")
			):
				return true
	return false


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

	var pre_state: StringName = state_machine.current_state_name if state_machine != null else StateMachine.STATE_RUN
	if (
		is_on_floor()
		or pre_state == StateMachine.STATE_WALL_RUN
		or pre_state == StateMachine.STATE_BAR_SWING
		or pre_state == StateMachine.STATE_ZIPLINE
		or pre_state == StateMachine.STATE_LEDGE_GRAB
	):
		air_time_sec = 0.0
	else:
		air_time_sec += delta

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

	_step_footstep_audio(active_state_name, delta)
	AudioManager.update_wind_speed(velocity.length(), params.speed_rush)

	if visual != null:
		visual.update_animation(
			active_state_name,
			velocity,
			momentum,
			current_tier,
			facing_dir,
			active_elapsed,
			_stumble_visual_timer > 0.0,
			delta,
			active_trick_name,
			active_vault_style,
			is_mantling_ledge,
			ledge_mantle_progress,
			hard_landing_stun_timer > 0.0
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
	active_trick_name = ""
	active_vault_style = ""
	is_mantling_ledge = false
	ledge_mantle_progress = 0.0
	air_dash_charges = 1
	coyote_timer = 0.0
	jump_buffer_timer = 0.0
	roll_buffer_timer = 0.0
	vault_buffer_timer = 0.0
	hard_landing_stun_timer = 0.0
	updraft_active_timer = 0.0
	ledge_grab_cooldown = 0.0
	_stumble_visual_timer = 0.0
	floor_snap_disabled_ticks = 0
	floor_snap_length = GROUND_FLOOR_SNAP_LENGTH
	pre_move_speed_x = 0.0
	air_time_sec = 0.0
	was_on_downhill_slope = false
	slope_exit_boost_timer = 0.0
	_slope_exit_saved_speed = 0.0
	clear_wall_impact_grace()
	clear_wind_zone_effect()
	set_standing_hitbox()
	clear_vault_collision_exceptions()
	restore_default_collision_mask()
	reset_fall_tracking()
	if state_machine != null:
		state_machine.force_transition_to(StateMachine.STATE_RUN)
	if visual != null:
		visual.clear_afterimages()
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
	updraft_active_timer = maxf(updraft_active_timer - delta, 0.0)
	ledge_grab_cooldown = maxf(ledge_grab_cooldown - delta, 0.0)
	_stumble_visual_timer = maxf(_stumble_visual_timer - delta, 0.0)
	slope_exit_boost_timer = maxf(slope_exit_boost_timer - delta, 0.0)
	if slope_exit_boost_timer <= 0.0:
		_slope_exit_saved_speed = 0.0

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
	var dir_f: float = float(facing_dir)
	if vault_check != null:
		vault_check.target_position = Vector2(VAULT_CHECK_DISTANCE * dir_f, 0.0)
	if ledge_wall_ray != null:
		ledge_wall_ray.target_position = Vector2(22.0 * dir_f, 0.0)
	if ledge_clearance_ray != null:
		ledge_clearance_ray.target_position = Vector2(26.0 * dir_f, 0.0)
	if ledge_surface_ray != null:
		ledge_surface_ray.position = Vector2(20.0 * dir_f, -66.0)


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
	if jump_buffer_timer > 0.0 and (is_wall_detected(facing_dir) or is_wall_detected(-facing_dir)):
		return true
	return false


func build_wall_run_payload() -> Dictionary:
	var input_dir: float = get_move_input_axis()
	var side: int = facing_dir
	if absf(input_dir) > 0.01:
		side = 1 if input_dir >= 0.0 else -1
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


func detect_grabbable_ledge() -> Dictionary:
	var invalid: Dictionary = {
		"valid": false,
		"hang_pos": Vector2.ZERO,
		"mantle_pos": Vector2.ZERO,
		"collider": null,
		"wall_dir": facing_dir,
	}
	if ledge_grab_cooldown > 0.0 or is_on_floor() or is_action_pressed_safe(&"slide_roll"):
		return invalid
	if ledge_wall_ray == null or ledge_clearance_ray == null or ledge_surface_ray == null:
		return invalid

	var safe_dir: int = -1 if facing_dir < 0 else 1
	var dir_f: float = float(safe_dir)
	ledge_wall_ray.target_position = Vector2(22.0 * dir_f, 0.0)
	ledge_clearance_ray.target_position = Vector2(26.0 * dir_f, 0.0)
	ledge_surface_ray.position = Vector2(20.0 * dir_f, -66.0)

	ledge_wall_ray.force_raycast_update()
	ledge_clearance_ray.force_raycast_update()
	ledge_surface_ray.force_raycast_update()

	if not ledge_wall_ray.is_colliding():
		return invalid
	if ledge_clearance_ray.is_colliding():
		return invalid
	if not ledge_surface_ray.is_colliding():
		return invalid

	var surface_normal: Vector2 = ledge_surface_ray.get_collision_normal()
	if surface_normal.y > -0.5:
		return invalid

	var wall_point: Vector2 = ledge_wall_ray.get_collision_point()
	var surface_point: Vector2 = ledge_surface_ray.get_collision_point()
	var wall_col: Object = ledge_wall_ray.get_collider()

	var hang_pos: Vector2 = Vector2(wall_point.x - dir_f * 15.0, surface_point.y + 44.0)
	var mantle_pos: Vector2 = Vector2(wall_point.x + dir_f * 18.0, surface_point.y)

	# Verifica que el espacio de pie en mantle_pos no quede incrustado en un techo bajo
	var mantle_probe_tf: Transform2D = Transform2D(0.0, mantle_pos + Vector2(0.0, -4.0))
	if test_move(mantle_probe_tf, Vector2(0.0, -2.0)):
		return invalid

	return {
		"valid": true,
		"hang_pos": hang_pos,
		"mantle_pos": mantle_pos,
		"collider": wall_col,
		"wall_dir": safe_dir,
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

	# Corrección de rozaduras en esquinas de cornisa y micro-escalones en los pies (<= 5 px)
	if absf(velocity.x) > 40.0 and velocity.y >= -80.0:
		var probe_dx: float = signf(velocity.x) * 4.0
		var probe_col: KinematicCollision2D = KinematicCollision2D.new()
		if test_move(global_transform, Vector2(probe_dx, 0.0), probe_col):
			if absf(probe_col.get_normal().x) > 0.85:
				var steps_y: int = int(ceil(max_shift))
				for step_i: int in range(1, steps_y + 1):
					var lift: float = minf(float(step_i), max_shift)
					var lifted_tf: Transform2D = global_transform.translated(Vector2(0.0, -lift))
					if not test_move(lifted_tf, Vector2(probe_dx, 0.0)):
						global_position.y -= lift
						return


func begin_wall_impact_grace(saved_speed_x: float, saved_momentum: float) -> void:
	if wall_impact_grace_timer <= 0.0:
		_saved_wall_grace_speed_x = saved_speed_x
		_saved_wall_grace_momentum = saved_momentum
	wall_impact_grace_timer = maxf(wall_impact_grace_timer, 0.0001)


func restore_pre_impact_speed_if_in_grace() -> void:
	if wall_impact_grace_timer > 0.0 and wall_impact_grace_timer < WALL_IMPACT_GRACE_SEC:
		if absf(_saved_wall_grace_speed_x) > absf(velocity.x):
			velocity.x = float(facing_dir) * absf(_saved_wall_grace_speed_x)
		if _saved_wall_grace_momentum > momentum:
			set_momentum(_saved_wall_grace_momentum)
	clear_wall_impact_grace()


func clear_wall_impact_grace() -> void:
	wall_impact_grace_timer = 0.0
	_saved_wall_grace_speed_x = 0.0
	_saved_wall_grace_momentum = 0.0


func is_touching_wall() -> bool:
	return is_wall_detected(1) or is_wall_detected(-1)


func has_vault_ahead() -> bool:
	return not get_vault_colliders().is_empty()


func is_ground_close_for_jump_buffer() -> bool:
	if ground_proximity_ray == null:
		return false
	ground_proximity_ray.force_raycast_update()
	return ground_proximity_ray.is_colliding()


func can_trigger_contextual_air_trick() -> bool:
	if is_on_floor():
		return false
	if air_time_sec < CONTEXTUAL_TRICK_MIN_AIR_TIME:
		return false
	if coyote_timer > 0.0:
		return false
	if is_touching_wall():
		return false
	if has_vault_ahead():
		return false
	if is_ground_close_for_jump_buffer():
		return false
	return true


func is_on_downhill_slope() -> bool:
	if not is_on_floor():
		return false
	return (get_floor_normal().x * float(facing_dir)) > 0.05


func register_slope_exit_boost(speed_px: float, duration_sec: float = 0.45) -> void:
	_slope_exit_saved_speed = maxf(_slope_exit_saved_speed, minf(absf(speed_px), params.speed_rush))
	slope_exit_boost_timer = maxf(slope_exit_boost_timer, duration_sec)


func get_slope_exit_saved_speed() -> float:
	if slope_exit_boost_timer <= 0.0:
		return 0.0
	return _slope_exit_saved_speed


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


func is_roll_input_active() -> bool:
	return roll_buffer_timer > 0.0 or is_action_pressed_safe(&"slide_roll")


func preserve_landing_horizontal_speed(pre_land_speed_x: float) -> void:
	if absf(pre_land_speed_x) > 40.0 and absf(velocity.x) < absf(pre_land_speed_x) * 0.85:
		velocity.x = pre_land_speed_x


func notify_hard_landing(fall_height_px: float) -> void:
	_stumble_visual_timer = maxf(_stumble_visual_timer, params.hard_landing_stun)
	if visual != null:
		visual.trigger_squash_stretch(Vector2(1.26, 0.72))
	hard_landing_triggered.emit(fall_height_px)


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


func get_active_trick_name() -> String:
	return active_trick_name


func get_active_vault_style() -> String:
	return active_vault_style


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
			"zipline_node": zipline_node,
			"start_pos": start_pos,
			"end_pos": end_pos,
		}
	)


func apply_external_bounce(bounce_velocity: Vector2, momentum_boost: float) -> void:
	if _is_respawning or state_machine == null:
		return
	if absf(momentum_boost) > 0.0001:
		add_momentum(momentum_boost)
	var resolved_vel: Vector2 = bounce_velocity
	if bounce_velocity.x > 0.001:
		var preserved_x: float = maxf(absf(velocity.x), bounce_velocity.x)
		resolved_vel.x = float(facing_dir) * minf(preserved_x, params.speed_rush)
	elif absf(bounce_velocity.x) <= 0.001 and absf(velocity.x) > 0.001:
		resolved_vel.x = velocity.x
	air_dash_charges = 1
	reset_fall_tracking()
	if visual != null:
		visual.trigger_squash_stretch(Vector2(0.80, 1.24))
		visual.trigger_flash(UIKit.COLOR_AMBER)
	SignalBus.camera_shake_requested.emit(2.5, 0.10)
	state_machine.force_transition_to(
		StateMachine.STATE_JUMP,
		{"custom_velocity": resolved_vel}
	)


func apply_glass_rebound(rebound_speed_x: float = 260.0) -> void:
	if _is_respawning or state_machine == null:
		return
	var safe_dir: int = -1 if facing_dir < 0 else 1
	set_momentum(0.0)
	combo_multiplier = 1
	last_trick_name = ""
	active_trick_name = ""
	velocity.x = -float(safe_dir) * absf(rebound_speed_x)
	if not is_on_floor():
		velocity.y = minf(velocity.y, -120.0)
	trigger_stumble_feedback()
	if visual != null:
		visual.trigger_squash_stretch(Vector2(0.76, 1.20))
		visual.clear_afterimages()
	SignalBus.camera_shake_requested.emit(3.0, 0.10)
	if (
		state_machine.current_state_name == StateMachine.STATE_AIR_DASH
		or state_machine.current_state_name == StateMachine.STATE_VAULT
		or state_machine.current_state_name == StateMachine.STATE_SLIDE
	):
		if is_on_floor():
			state_machine.force_transition_to(StateMachine.STATE_RUN)
		else:
			begin_fall_tracking()
			state_machine.force_transition_to(StateMachine.STATE_FALL)


func set_wind_force(force: Vector2) -> void:
	wind_force = force


func set_wind_zone_effect(wind_dir: int, headwind_penalty: float, tailwind_boost: float) -> void:
	var clamped_dir: int = 0
	if wind_dir > 0:
		clamped_dir = 1
	elif wind_dir < 0:
		clamped_dir = -1
	active_wind_zone_dir = clamped_dir
	active_wind_headwind_penalty = clampf(headwind_penalty, 0.0, 0.60)
	active_wind_tailwind_boost = clampf(tailwind_boost, 0.0, 0.60)
	wind_force = Vector2(float(clamped_dir) * 280.0, 0.0)


func clear_wind_zone_effect() -> void:
	active_wind_zone_dir = 0
	active_wind_headwind_penalty = 0.0
	active_wind_tailwind_boost = 0.0
	wind_force = Vector2.ZERO


func get_air_speed_multiplier() -> float:
	if active_wind_zone_dir == 0:
		return 1.0
	if active_wind_zone_dir == facing_dir:
		return 1.0 + active_wind_tailwind_boost
	return maxf(1.0 - active_wind_headwind_penalty, 0.40)


func apply_updraft(lift_acceleration: float, max_upward_speed: float, delta: float) -> void:
	if _is_respawning or state_machine == null:
		return
	var safe_dt: float = clampf(delta, 0.0, 0.05)
	var active_state: StringName = state_machine.current_state_name
	if (
		active_state == StateMachine.STATE_ZIPLINE
		or active_state == StateMachine.STATE_BAR_SWING
		or active_state == StateMachine.STATE_AIR_DASH
	):
		return

	updraft_active_timer = 0.06
	air_dash_charges = 1
	reset_fall_tracking()
	if (
		active_state == StateMachine.STATE_RUN
		or active_state == StateMachine.STATE_SLIDE
		or active_state == StateMachine.STATE_ROLL
		or is_on_floor()
	):
		disable_floor_snap_for_one_tick()
		var initial_vy: float = maxf(minf(velocity.y - lift_acceleration * safe_dt, -340.0), max_upward_speed)
		state_machine.force_transition_to(
			StateMachine.STATE_JUMP,
			{"custom_velocity": Vector2(velocity.x, initial_vy)}
		)
		return

	if velocity.y > 0.0:
		velocity.y = move_toward(velocity.y, 0.0, lift_acceleration * 2.2 * safe_dt)
		velocity.y = maxf(velocity.y - lift_acceleration * 0.45 * safe_dt, max_upward_speed)
	else:
		velocity.y = maxf(velocity.y - lift_acceleration * safe_dt, max_upward_speed)


func apply_steam_vent_push(push_velocity: Vector2, momentum_penalty: float) -> void:
	if _is_respawning or state_machine == null:
		return
	if absf(momentum_penalty) > 0.0001:
		add_momentum(-absf(momentum_penalty))

	velocity.x = clampf(velocity.x + push_velocity.x, -params.speed_rush, params.speed_rush)
	velocity.y = clampf(velocity.y + push_velocity.y, -920.0, 920.0)
	trigger_stumble_feedback()
	if visual != null:
		visual.trigger_squash_stretch(Vector2(0.84, 1.18))
	SignalBus.camera_shake_requested.emit(3.0, 0.10)

	if push_velocity.y < -120.0 and is_on_floor():
		disable_floor_snap_for_one_tick()
		state_machine.force_transition_to(
			StateMachine.STATE_JUMP,
			{"custom_velocity": velocity}
		)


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
	active_trick_name = ""
	active_vault_style = ""
	is_mantling_ledge = false
	ledge_mantle_progress = 0.0
	air_dash_charges = 1
	coyote_timer = 0.0
	jump_buffer_timer = 0.0
	roll_buffer_timer = 0.0
	vault_buffer_timer = 0.0
	hard_landing_stun_timer = 0.0
	updraft_active_timer = 0.0
	ledge_grab_cooldown = 0.0
	_stumble_visual_timer = 0.0
	floor_snap_disabled_ticks = 0
	floor_snap_length = GROUND_FLOOR_SNAP_LENGTH
	pre_move_speed_x = 0.0
	air_time_sec = 0.0
	was_on_downhill_slope = false
	slope_exit_boost_timer = 0.0
	_slope_exit_saved_speed = 0.0
	clear_wall_impact_grace()
	clear_wind_zone_effect()
	bar_cooldowns.clear()
	zipline_cooldowns.clear()
	reset_fall_tracking()
	set_standing_hitbox()
	clear_vault_collision_exceptions()
	restore_default_collision_mask()
	if state_machine != null:
		state_machine.force_transition_to(StateMachine.STATE_RUN)
	if visual != null:
		visual.clear_afterimages()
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
	_test_up_modifier_pressed = false
	_test_pressed_actions.clear()
	_test_just_pressed_actions.clear()
	_test_just_released_actions.clear()


func is_up_modifier_pressed_safe() -> bool:
	if _use_test_input:
		return _test_up_modifier_pressed
	return Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)


func is_opposite_move_pressed_safe() -> bool:
	var opp_action: StringName = &"move_left" if facing_dir >= 0 else &"move_right"
	if _use_test_input:
		if bool(_test_pressed_actions.get(opp_action, false)):
			return true
		return (_test_move_axis * float(facing_dir)) < -0.15
	return is_action_pressed_safe(opp_action)


func is_forward_move_pressed_safe() -> bool:
	var fwd_action: StringName = &"move_right" if facing_dir >= 0 else &"move_left"
	if _use_test_input:
		if bool(_test_pressed_actions.get(fwd_action, false)):
			return true
		return (_test_move_axis * float(facing_dir)) > 0.15
	return is_action_pressed_safe(fwd_action)


func set_test_up_modifier(pressed: bool) -> void:
	_use_test_input = true
	_test_up_modifier_pressed = pressed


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
