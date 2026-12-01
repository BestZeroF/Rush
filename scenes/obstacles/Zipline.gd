class_name Zipline
extends ResettableObstacle

## Tirolesa entre edificios (temas "industrial" y "neon").
## Conecta con PlayerController.enter_zipline() induciendo estado Rush (>= 85 %) y
## respetando el cooldown estricto de 0.25 s por instancia al soltar.

const MIN_GRAB_THICKNESS_PX: float = 40.0
const COLOR_CABLE_WHITE: Color = Color("#F5FCFF")
const COLOR_CABLE_CYAN: Color = Color("#00E5FF")
const COLOR_POST_INDUSTRIAL: Color = Color("#374151")
const COLOR_POST_NEON: Color = Color("#1B2432")
const COLOR_ACCENT_INDUSTRIAL: Color = Color("#FFB300")
const COLOR_ACCENT_NEON: Color = Color("#FF2A85")

@export var end_offset: Vector2 = Vector2(560.0, 150.0)
@export var theme_variant: String = "industrial"

var _grab_area: Area2D = null
var _grab_collider: CollisionShape2D = null
var _pulley_node: Node2D = null
var _pulley_sparks: CPUParticles2D = null
var _active_rider: PlayerController = null


func _ready() -> void:
	super._ready()
	_build_physics()
	_build_visual()
	reset()


func _physics_process(_delta: float) -> void:
	if _active_rider != null and is_instance_valid(_active_rider):
		if _active_rider.state_machine != null and _active_rider.state_machine.current_state_name == StateMachine.STATE_ZIPLINE:
			if _active_rider.state_machine.current_state is ZiplineState:
				var zip_state: ZiplineState = _active_rider.state_machine.current_state as ZiplineState
				sync_pulley_to_world_pos(zip_state.get_current_cable_world_pos())
			else:
				var hand_world: Vector2 = _active_rider.global_position - Vector2(0.0, PlayerController.ZIPLINE_HAND_OFFSET_Y)
				sync_pulley_to_world_pos(hand_world)
			return
		_active_rider = null
		if _pulley_sparks != null:
			_pulley_sparks.emitting = false


func _build_physics() -> void:
	_grab_area = Area2D.new()
	_grab_area.name = "GrabArea"
	_grab_area.collision_layer = SignalBus.LAYER_INTERACTIVOS
	_grab_area.collision_mask = SignalBus.LAYER_JUGADOR
	_grab_area.monitoring = true
	_grab_area.monitorable = false
	add_child(_grab_area)

	var span_len: float = maxf(end_offset.length(), 64.0)
	var grab_len: float = maxf(span_len * 0.65, 64.0)
	var angle: float = end_offset.angle()
	var dir: Vector2 = end_offset / span_len

	var capsule: CapsuleShape2D = CapsuleShape2D.new()
	capsule.radius = MIN_GRAB_THICKNESS_PX * 0.5
	capsule.height = maxf(grab_len, MIN_GRAB_THICKNESS_PX + 8.0)

	_grab_collider = CollisionShape2D.new()
	_grab_collider.name = "GrabCollider"
	_grab_collider.shape = capsule
	_grab_collider.position = dir * (grab_len * 0.45)
	_grab_collider.rotation = angle + PI * 0.5
	_grab_area.add_child(_grab_collider)
	_grab_area.body_entered.connect(_on_grab_body_entered)


func _build_visual() -> void:
	var post_col: Color = COLOR_POST_NEON if theme_variant == "neon" else COLOR_POST_INDUSTRIAL
	var accent_col: Color = COLOR_ACCENT_NEON if theme_variant == "neon" else COLOR_ACCENT_INDUSTRIAL

	# Poste/anclaje metálico de inicio y de llegada
	_add_anchor_post("StartAnchorPost", Vector2.ZERO, post_col, accent_col)
	_add_anchor_post("EndAnchorPost", end_offset, post_col, accent_col)

	# Halo cian y núcleo blanco del cable tenso
	var cable_glow: Line2D = Line2D.new()
	cable_glow.name = "CableGlow"
	cable_glow.width = 7.5
	cable_glow.default_color = Color(COLOR_CABLE_CYAN.r, COLOR_CABLE_CYAN.g, COLOR_CABLE_CYAN.b, 0.45)
	cable_glow.points = PackedVector2Array([Vector2.ZERO, end_offset])
	add_child(cable_glow)

	var cable_core: Line2D = Line2D.new()
	cable_core.name = "CableCore"
	cable_core.width = 3.0
	cable_core.default_color = COLOR_CABLE_WHITE
	cable_core.points = PackedVector2Array([Vector2.ZERO, end_offset])
	add_child(cable_core)

	# Polea deslizante + chispas
	_pulley_node = Node2D.new()
	_pulley_node.name = "PulleyNode"
	add_child(_pulley_node)

	var pulley_body: Polygon2D = Polygon2D.new()
	pulley_body.color = accent_col
	pulley_body.polygon = PackedVector2Array([
		Vector2(-9.0, -7.0),
		Vector2(9.0, -7.0),
		Vector2(11.0, 9.0),
		Vector2(-11.0, 9.0),
	])
	_pulley_node.add_child(pulley_body)

	var handle_bar: Line2D = Line2D.new()
	handle_bar.width = 3.2
	handle_bar.default_color = COLOR_CABLE_WHITE
	handle_bar.points = PackedVector2Array([Vector2(0.0, 9.0), Vector2(0.0, 17.0)])
	_pulley_node.add_child(handle_bar)

	var handle_grip: Line2D = Line2D.new()
	handle_grip.name = "PulleyHandleGrip"
	handle_grip.width = 4.0
	handle_grip.default_color = accent_col
	handle_grip.points = PackedVector2Array([Vector2(-10.0, 17.0), Vector2(10.0, 17.0)])
	_pulley_node.add_child(handle_grip)

	_pulley_sparks = CPUParticles2D.new()
	_pulley_sparks.name = "PulleySparks"
	_pulley_sparks.amount = 18
	_pulley_sparks.lifetime = 0.25
	_pulley_sparks.emitting = false
	var back_dir: Vector2 = -end_offset.normalized()
	_pulley_sparks.direction = Vector2(back_dir.x, back_dir.y - 0.35).normalized()
	_pulley_sparks.spread = 32.0
	_pulley_sparks.gravity = Vector2(0.0, 480.0)
	_pulley_sparks.initial_velocity_min = 95.0
	_pulley_sparks.initial_velocity_max = 220.0
	_pulley_sparks.scale_amount_min = 2.0
	_pulley_sparks.scale_amount_max = 4.5
	_pulley_sparks.color = COLOR_CABLE_CYAN if theme_variant == "neon" else Color("#FFE600")
	_pulley_node.add_child(_pulley_sparks)


func _add_anchor_post(post_name: String, pos: Vector2, post_col: Color, accent_col: Color) -> void:
	var post_root: Node2D = Node2D.new()
	post_root.name = post_name
	post_root.position = pos
	add_child(post_root)

	var mast: Line2D = Line2D.new()
	mast.width = 7.0
	mast.default_color = post_col
	mast.points = PackedVector2Array([Vector2(0.0, -14.0), Vector2(0.0, 74.0)])
	post_root.add_child(mast)

	var brace: Line2D = Line2D.new()
	brace.width = 3.5
	brace.default_color = post_col.lightened(0.15)
	brace.points = PackedVector2Array([Vector2(-16.0, 74.0), Vector2(0.0, 18.0), Vector2(16.0, 74.0)])
	post_root.add_child(brace)

	var cap: Polygon2D = Polygon2D.new()
	cap.color = accent_col
	cap.polygon = PackedVector2Array([
		Vector2(-10.0, -16.0),
		Vector2(10.0, -16.0),
		Vector2(8.0, -4.0),
		Vector2(-8.0, -4.0),
	])
	post_root.add_child(cap)


func _on_grab_body_entered(body: Node2D) -> void:
	if body is PlayerController:
		try_grab_player(body as PlayerController)


func try_grab_player(player: PlayerController) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	var entered: bool = player.enter_zipline(self, global_position, get_world_end_position())
	if entered:
		_active_rider = player
		AudioManager.play_sfx("zipline_attach", 0.04)
		if _pulley_sparks != null:
			_pulley_sparks.emitting = true
	return entered


func sync_pulley_to_world_pos(cable_world_pos: Vector2) -> void:
	if _pulley_node != null:
		var local_pt: Vector2 = to_local(cable_world_pos)
		var span_len: float = maxf(end_offset.length(), 1.0)
		var dir: Vector2 = end_offset / span_len
		var proj: float = clampf(local_pt.dot(dir), 0.0, span_len)
		_pulley_node.position = dir * proj
	if _pulley_sparks != null:
		_pulley_sparks.emitting = true


func get_pulley_node() -> Node2D:
	return _pulley_node


func get_pulley_world_position() -> Vector2:
	if _pulley_node != null and is_inside_tree():
		return _pulley_node.global_position
	return global_position + (_pulley_node.position if _pulley_node != null else Vector2.ZERO)


func get_world_end_position() -> Vector2:
	return global_position + end_offset


func get_grab_area() -> Area2D:
	return _grab_area


func reset() -> void:
	_active_rider = null
	if _pulley_node != null:
		_pulley_node.position = Vector2.ZERO
	if _pulley_sparks != null:
		_pulley_sparks.emitting = false
