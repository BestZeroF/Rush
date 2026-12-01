class_name CraneBeam
extends ResettableObstacle

## Viga de grúa suspendida (Nivel 3: aguja celeste) con movimiento determinista a 60 Hz.
## Usa AnimatableBody2D (sync_to_physics = true, capa 1) para transportar al jugador sin deslizar.
## Anclada mediante cables de acero al gancho superior (local 0,0) y con reset() exacto.

const MIN_THICKNESS_PX: float = 24.0
const COLOR_RUST_MAIN: Color = Color("#B71C1C")
const COLOR_RUST_LIGHT: Color = Color("#D84315")
const COLOR_RUST_DARK: Color = Color("#7F1D1D")
const COLOR_STEEL_CABLE: Color = Color("#CBD5E1")
const COLOR_HOOK_AMBER: Color = Color("#FFB300")
const COLOR_LANDING_RIM: Color = Color("#E6F7FF")

@export var beam_size: Vector2 = Vector2(240.0, 28.0)
@export var motion_mode: String = "pendulum"
@export var swing_radius: float = 190.0
@export var swing_amplitude_rad: float = 0.52
@export var vertical_amplitude: float = 140.0
@export var cycle_period_sec: float = 3.2
@export var phase_offset_sec: float = 0.0

var _effective_size: Vector2 = Vector2(240.0, 28.0)
var _elapsed_time: float = 0.0
var _beam_body: AnimatableBody2D = null
var _beam_collider: CollisionShape2D = null
var _left_cable: Line2D = null
var _right_cable: Line2D = null


func _ready() -> void:
	super._ready()
	_effective_size = Vector2(
		maxf(beam_size.x, MIN_THICKNESS_PX),
		maxf(beam_size.y, MIN_THICKNESS_PX)
	)
	_build_hook_and_cables()
	_build_beam_body()
	reset()


func _physics_process(delta: float) -> void:
	step_motion(delta)


func step_motion(delta: float) -> void:
	_elapsed_time += maxf(delta, 0.0)
	_apply_beam_pose(_elapsed_time)


func _compute_beam_local_position(time_sec: float) -> Vector2:
	var safe_period: float = maxf(cycle_period_sec, 0.4)
	var phase: float = (TAU / safe_period) * (time_sec + phase_offset_sec)
	if motion_mode == "vertical":
		return Vector2(0.0, swing_radius + sin(phase) * vertical_amplitude)
	var angle: float = sin(phase) * swing_amplitude_rad
	return Vector2(sin(angle) * swing_radius, cos(angle) * swing_radius)


func _apply_beam_pose(time_sec: float) -> void:
	if _beam_body == null:
		return
	var target_pos: Vector2 = _compute_beam_local_position(time_sec)
	# Asignación atómica de Transform2D: en Godot 4 AnimatableBody2D (sync_to_physics=true)
	# una segunda escritura separada (.rotation) tras .position cancelaría el desplazamiento físico.
	_beam_body.transform = Transform2D(0.0, target_pos)
	_update_cables(target_pos)


func _build_hook_and_cables() -> void:
	# Cables de acero gemelos desde el gancho superior (0, 0) a los grilletes de la viga
	_left_cable = Line2D.new()
	_left_cable.name = "LeftSteelCable"
	_left_cable.width = 3.0
	_left_cable.default_color = COLOR_STEEL_CABLE
	add_child(_left_cable)

	_right_cable = Line2D.new()
	_right_cable.name = "RightSteelCable"
	_right_cable.width = 3.0
	_right_cable.default_color = COLOR_STEEL_CABLE
	add_child(_right_cable)

	# Bloque de polea y gancho industrial en (0, 0)
	var hook_block: Polygon2D = Polygon2D.new()
	hook_block.name = "HookPulleyBlock"
	hook_block.color = Color("#1E293B")
	hook_block.polygon = PackedVector2Array([
		Vector2(-16.0, -18.0),
		Vector2(16.0, -18.0),
		Vector2(14.0, 12.0),
		Vector2(-14.0, 12.0),
	])
	add_child(hook_block)

	var caution_band: Line2D = Line2D.new()
	caution_band.name = "HookCautionBand"
	caution_band.width = 5.0
	caution_band.default_color = COLOR_HOOK_AMBER
	caution_band.points = PackedVector2Array([Vector2(-14.0, -2.0), Vector2(14.0, -2.0)])
	add_child(caution_band)


func _build_beam_body() -> void:
	var half_w: float = _effective_size.x * 0.5
	var half_h: float = _effective_size.y * 0.5

	_beam_body = AnimatableBody2D.new()
	_beam_body.name = "BeamBody"
	_beam_body.position = _compute_beam_local_position(0.0)
	_beam_body.sync_to_physics = true
	_beam_body.collision_layer = SignalBus.LAYER_TERRENO
	_beam_body.collision_mask = 0
	add_child(_beam_body)

	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = _effective_size
	_beam_collider = CollisionShape2D.new()
	_beam_collider.name = "BeamCollider"
	_beam_collider.shape = shape
	_beam_body.add_child(_beam_collider)

	# Alma central de viga I en rojo óxido profundo
	var web: Polygon2D = Polygon2D.new()
	web.name = "IBeamWeb"
	web.color = COLOR_RUST_DARK
	web.polygon = PackedVector2Array([
		Vector2(-half_w, -half_h),
		Vector2(half_w, -half_h),
		Vector2(half_w, half_h),
		Vector2(-half_w, half_h),
	])
	_beam_body.add_child(web)

	# Alas superior e inferior de la viga I (#B71C1C / #D84315)
	var top_flange: Polygon2D = Polygon2D.new()
	top_flange.name = "TopFlange"
	top_flange.color = COLOR_RUST_LIGHT
	top_flange.polygon = PackedVector2Array([
		Vector2(-half_w - 4.0, -half_h),
		Vector2(half_w + 4.0, -half_h),
		Vector2(half_w + 4.0, -half_h + 7.0),
		Vector2(-half_w - 4.0, -half_h + 7.0),
	])
	_beam_body.add_child(top_flange)

	var bottom_flange: Polygon2D = Polygon2D.new()
	bottom_flange.name = "BottomFlange"
	bottom_flange.color = COLOR_RUST_MAIN
	bottom_flange.polygon = PackedVector2Array([
		Vector2(-half_w - 4.0, half_h - 6.0),
		Vector2(half_w + 4.0, half_h - 6.0),
		Vector2(half_w + 4.0, half_h),
		Vector2(-half_w - 4.0, half_h),
	])
	_beam_body.add_child(bottom_flange)

	# Celosía diagonal de refuerzo estructural
	var bay_w: float = 40.0
	var x_cursor: float = -half_w + 8.0
	var flip: bool = false
	while x_cursor + bay_w <= half_w - 4.0:
		var brace: Line2D = Line2D.new()
		brace.width = 2.4
		brace.default_color = COLOR_RUST_MAIN.lightened(0.14)
		if flip:
			brace.points = PackedVector2Array([
				Vector2(x_cursor, half_h - 6.0),
				Vector2(x_cursor + bay_w, -half_h + 7.0),
			])
		else:
			brace.points = PackedVector2Array([
				Vector2(x_cursor, -half_h + 7.0),
				Vector2(x_cursor + bay_w, half_h - 6.0),
			])
		_beam_body.add_child(brace)
		x_cursor += bay_w
		flip = not flip

	# Grilletes superiores de izado
	for side_s: float in [-1.0, 1.0]:
		var shackle_x: float = side_s * (half_w * 0.56)
		var shackle: Polygon2D = Polygon2D.new()
		shackle.color = COLOR_HOOK_AMBER
		shackle.polygon = PackedVector2Array([
			Vector2(shackle_x - 5.0, -half_h - 7.0),
			Vector2(shackle_x + 5.0, -half_h - 7.0),
			Vector2(shackle_x + 6.0, -half_h),
			Vector2(shackle_x - 6.0, -half_h),
		])
		_beam_body.add_child(shackle)

	# Línea superior clara para contraste inmediato de superficie pisable
	var rim: Line2D = Line2D.new()
	rim.name = "LandingRim"
	rim.width = 2.6
	rim.default_color = COLOR_LANDING_RIM
	rim.points = PackedVector2Array([
		Vector2(-half_w - 4.0, -half_h),
		Vector2(half_w + 4.0, -half_h),
	])
	_beam_body.add_child(rim)


func _update_cables(beam_pos_override: Vector2 = Vector2.INF) -> void:
	if _beam_body == null or _left_cable == null or _right_cable == null:
		return
	var half_w: float = _effective_size.x * 0.5
	var half_h: float = _effective_size.y * 0.5
	var beam_pos: Vector2 = _beam_body.position if beam_pos_override == Vector2.INF else beam_pos_override
	_left_cable.points = PackedVector2Array([
		Vector2(-8.0, 10.0),
		beam_pos + Vector2(-half_w * 0.56, -half_h - 5.0),
	])
	_right_cable.points = PackedVector2Array([
		Vector2(8.0, 10.0),
		beam_pos + Vector2(half_w * 0.56, -half_h - 5.0),
	])


func reset() -> void:
	_elapsed_time = 0.0
	if _beam_body != null:
		var init_pos: Vector2 = _compute_beam_local_position(0.0)
		var was_synced: bool = _beam_body.sync_to_physics
		_beam_body.sync_to_physics = false
		_beam_body.position = init_pos
		_beam_body.rotation = 0.0
		if _beam_body.is_inside_tree():
			PhysicsServer2D.body_set_state(
				_beam_body.get_rid(),
				PhysicsServer2D.BODY_STATE_TRANSFORM,
				_beam_body.global_transform
			)
			PhysicsServer2D.body_set_state(
				_beam_body.get_rid(),
				PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,
				Vector2.ZERO
			)
		_beam_body.reset_physics_interpolation()
		_beam_body.sync_to_physics = was_synced
		_update_cables()
	else:
		_apply_beam_pose(0.0)


func get_beam_body() -> AnimatableBody2D:
	return _beam_body


func get_beam_global_position() -> Vector2:
	if _beam_body == null:
		return global_position
	return _beam_body.global_position


func get_initial_beam_local_position() -> Vector2:
	return _compute_beam_local_position(0.0)


func get_effective_size() -> Vector2:
	return _effective_size
